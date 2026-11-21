# LYNKK → VPS (pm2 version)

Same as `DEPLOYMENT-SHORT.md`, but the API is kept alive with **pm2** instead of a systemd unit. Everything as `root`, on **Ubuntu 20.04 (focal)**. Domain: **robusta.uz**. Server IP: **189.74.99.23**.

> Ubuntu 20.04 reached end of standard support in 2025 and no longer gets regular security updates. If the Eskiz panel lets you reinstall the OS, 22.04 is a better base (see `DEPLOYMENT.md`). Otherwise enable free ESM updates with `pro attach` (Ubuntu Pro, free for personal use).

Result: Nginx serves the React build and proxies `/api` and `/uploads` to the Express server (pm2, port 4000), which talks to a local MongoDB.

## 0. DNS (do this first, at your domain registrar)

| Type | Name | Value |
| --- | --- | --- |
| A | `@` | `189.74.99.23` |
| A | `www` | `189.74.99.23` |

Check it from your own computer: `dig +short robusta.uz` should print `189.74.99.23`. (On the server, `dig` needs `apt install -y dnsutils`.) It can take a few minutes to hours to propagate. HTTPS (step 7) fails until it does.

## 1. Connect and install the basics

```bash
ssh root@189.74.99.23
cat /etc/os-release          # expect Ubuntu 20.04 (focal)

apt update && apt upgrade -y
apt install -y git curl nginx ufw build-essential gnupg xz-utils

# Node 22 from the official tarball (works on 20.04's glibc 2.31)
# On an ARM server, replace linux-x64 with linux-arm64 (check with: uname -m)
cd /tmp
NODE_TAR=$(curl -fsSL https://nodejs.org/dist/latest-v22.x/SHASUMS256.txt | grep -o 'node-v22[^ ]*-linux-x64.tar.xz' | head -1)
curl -fsSLO "https://nodejs.org/dist/latest-v22.x/$NODE_TAR"
tar -xJf "$NODE_TAR" -C /usr/local --strip-components=1
node -v && npm -v            # v22.x
cd ~

# pm2, globally, via npm (now that Node is installed)
npm install -g pm2
pm2 -v

# Firewall: SSH + web only
ufw allow OpenSSH && ufw allow 80,443/tcp && ufw --force enable

# Small VPS? Add 2 GB swap so the build doesn't run out of memory
fallocate -l 2G /swapfile && chmod 600 /swapfile && mkswap /swapfile && swapon /swapfile
echo '/swapfile none swap sw 0 0' >> /etc/fstab
```

## 2. MongoDB

MongoDB 4.4, which supports Ubuntu 20.04 and doesn't need a CPU with AVX (MongoDB 5.0+ does, and many small VPS CPUs lack it). The app doesn't use any feature newer than 4.4.

```bash
curl -fsSL https://www.mongodb.org/static/pgp/server-4.4.asc | gpg -o /usr/share/keyrings/mongodb-server-4.4.gpg --dearmor
echo "deb [ arch=amd64,arm64 signed-by=/usr/share/keyrings/mongodb-server-4.4.gpg ] https://repo.mongodb.org/apt/ubuntu focal/mongodb-org/4.4 multiverse" > /etc/apt/sources.list.d/mongodb-org-4.4.list
apt update && apt install -y mongodb-org
systemctl enable --now mongod
systemctl status mongod --no-pager
mongo --eval 'db.version()'      # 4.4.x  (the 4.4 shell is `mongo`, not `mongosh`)
```

MongoDB 4.4 is end-of-life (Feb 2024), so never expose it. It listens on `127.0.0.1` only by default and the firewall blocks port 27017, so it isn't reachable from outside. This short version runs it without a DB password. Add one later if you need it (see `DEPLOYMENT.md`).

## 3. Get the code and build

**Private repo? Log in with a GitHub token first** (skip this if the repo is public).

1. On GitHub: **Settings → Developer settings → Personal access tokens → Fine-grained tokens → Generate new token**. Select only the `robusta` repo, set **Contents: Read-only**, and copy the token.
2. On the server (GitHub no longer accepts your account password for git, only a token):

```bash
read -rsp 'GitHub token: ' GH_TOKEN; echo        # paste the token, nothing is shown
git config --global credential.helper store
printf 'https://ulugbek1060:%s@github.com\n' "$GH_TOKEN" > ~/.git-credentials
chmod 600 ~/.git-credentials
unset GH_TOKEN
```

The token is saved in `~/.git-credentials` (plain text, readable by root only), so `git clone` and the later `git pull` in `deploy.sh` won't prompt. Revoke it on GitHub if the server is ever compromised.

Then clone and build:

```bash
mkdir -p /var/www/robusta && cd /var/www/robusta
git clone https://github.com/ulugbek1060/robusta.git .
git checkout main            # or the branch you're deploying

npm ci
npm run build
```

## 4. Configure `.env`

Same variables as the local `server/.env`, with production values. Set your own owner phone and password on the first two lines (avoid a single quote in either; `#` and `!` are fine because the values are quoted in the file), then run the block:

```bash
OWNER_PHONE='+998977665853'
OWNER_PASSWORD='PUT-A-STRONG-OWNER-PASSWORD-HERE'

cat > server/.env <<EOF
PORT=4000
NODE_ENV=production
MONGODB_URI=mongodb://127.0.0.1:27017/robusta
OWNER_PHONE="$OWNER_PHONE"
OWNER_PASSWORD="$OWNER_PASSWORD"
JWT_SECRET=$(openssl rand -hex 48)
CLIENT_ORIGIN=https://robusta.uz
SMS_PROVIDER=eskiz
ESKIZ_EMAIL="$ESKIZ_EMAIL"
ESKIZ_PASSWORD="$ESKIZ_PASSWORD"
ESKIZ_FROM=4546
REVIEW_PHONE=+998000000000
REVIEW_CODE=$(shuf -i 100000-999999 -n 1)
PUSH_PROVIDER=fcm
GOOGLE_APPLICATION_CREDENTIALS=/var/www/robusta/server/firebase-key.json
EOF
chmod 600 server/.env
```

| Variable | Notes |
| --- | --- |
| `OWNER_PHONE`, `OWNER_PASSWORD` | The owner app's sign-in (`/owner`). Both are required: the server won't start without them. Staff sign in with their own worker records. |
| `JWT_SECRET` | Generated above. Changing it signs everyone out. |
| `CLIENT_ORIGIN` | The public site URL. |
| `NODE_ENV=production` | Makes the server refuse the `console` SMS provider (see below). |
| `SMS_PROVIDER` | `eskiz` sends OTP codes through Eskiz (`server/src/lib/sms.ts`). `console` only logs them and is refused in production. |
| `ESKIZ_EMAIL`, `ESKIZ_PASSWORD`, `ESKIZ_FROM` | The Eskiz API login from my.eskiz.uz → СМС → СМС шлюз, and the sender: `4546` until a nickname is approved. Eskiz delivers only texts approved under Мои тексты, so the three OTP texts in `otpSmsText` (`server/src/lib/i18n.ts`) must be approved first. A test-status account sends only Eskiz's own test texts. |
| `REVIEW_PHONE`, `REVIEW_CODE` | The App Store / Google Play test account: this phone signs in with this fixed 6-digit code and no SMS is sent. `+998 00 000 00 00` cannot be anyone's real number. Give both to the reviewers in App Store Connect (App Review Information → Sign-in) and Play Console (App content → App access). Remove both lines to switch the account off. |
| `PUSH_PROVIDER` | `fcm` sends order-ready push notifications through Firebase. Use `console` to just log them. |
| `GOOGLE_APPLICATION_CREDENTIALS` | Path to the Firebase service-account key file. Alternatively set `FIREBASE_SERVICE_ACCOUNT` to the key as one-line JSON, but a file avoids quoting problems. |

Upload the Firebase key from your own computer (never commit it):

```bash
scp firebase-key.json root@189.74.99.23:/var/www/robusta/server/firebase-key.json
ssh root@189.74.99.23 chmod 600 /var/www/robusta/server/firebase-key.json
```

Optional, **first deploy on an empty database only**: `npm run seed` loads demo products and fake orders. It **wipes** products, orders, dealers, cash and stock, so never run it again once you have real data. You can skip it and add products in the owner panel instead.

## 5. Run the API with pm2

pm2 reads `.env` itself as long as it's launched from `server/` (same rule as the systemd version: the working directory matters).

```bash
cd /var/www/robusta/server
pm2 start dist/index.js --name robusta --cwd /var/www/robusta/server --env production
pm2 save
curl http://127.0.0.1:4000/api/health      # → {"ok":true}
```

Make pm2 itself survive a reboot (run once, and run the exact command it prints):

```bash
pm2 startup systemd
# ↑ copy the "sudo env PATH=... pm2 startup systemd -u root --hp /root" line it prints and run it
pm2 save
```

Useful commands:

```bash
pm2 status                # is it running?
pm2 logs robusta          # tail logs (Ctrl-C to stop watching)
pm2 restart robusta       # after a deploy
pm2 describe robusta      # restart count, memory, uptime
```

## 6. Nginx

```bash
cat > /etc/nginx/sites-available/robusta <<'EOF'
server {
    listen 80;
    listen [::]:80;
    server_name robusta.uz www.robusta.uz;

    root /var/www/robusta/client/dist;
    index index.html;

    client_max_body_size 10m;          # image uploads are up to 8 MB (default limit is 1 MB)
    gzip on;
    gzip_types text/css application/javascript application/json image/svg+xml;

    location /api/ {
        proxy_pass http://127.0.0.1:4000;
        proxy_http_version 1.1;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
    }

    location /uploads/ {
        proxy_pass http://127.0.0.1:4000;
        proxy_set_header Host $host;
        expires 30d;
    }

    location /assets/ {
        expires 1y;
        add_header Cache-Control "public, immutable";
        try_files $uri =404;
    }

    location / {
        try_files $uri /index.html;    # React Router (/catalog, /owner, /privacy-policy, /terms-of-use…)
    }
}
EOF

ln -sf /etc/nginx/sites-available/robusta /etc/nginx/sites-enabled/robusta
rm -f /etc/nginx/sites-enabled/default
nginx -t && systemctl reload nginx
```

## 7. HTTPS

Once `dig +short robusta.uz` returns `189.74.99.23`:

```bash
snap install --classic certbot
ln -sf /snap/bin/certbot /usr/bin/certbot
certbot --nginx -d robusta.uz -d www.robusta.uz --redirect
```

(The apt `certbot` on 20.04 is very old, so the snap version is used.)

If you didn't create the `www` record, drop `-d www.robusta.uz` and remove `www.robusta.uz` from `server_name`. Certificates renew automatically.

## 8. Check

- `https://robusta.uz` → storefront
- `https://robusta.uz/api/health` → `{"ok":true}`
- `https://robusta.uz/owner` → log in with the `OWNER_PHONE` and `OWNER_PASSWORD` you set
- Upload a product image in the owner panel → it displays

## Updating later

Save as `/var/www/robusta/deploy.sh` and `chmod +x` it:

```bash
#!/usr/bin/env bash
set -euo pipefail
cd /var/www/robusta
git pull --ff-only
npm ci
npm run build
pm2 restart robusta
```

Then run `/var/www/robusta/deploy.sh` on the server. Don't run `npm run seed` again.

## Stop and clear an old deployment

Use this to start over from step 3. Back up first (see "Back up" below): the wipe deletes products, orders, customers and uploaded images.

```bash
pm2 stop robusta
pm2 delete robusta
pm2 save --force

rm -rf /var/www/robusta                       # also removes server/.env and server/uploads
mongo robusta --eval 'db.dropDatabase()'      # optional: truly empty database
```

`pm2 delete all` removes every pm2 app, so use it only if robusta is the only one on the server. Nginx, HTTPS, MongoDB and Node stay installed, so continue from step 3.

## Quick fixes

| Problem | Fix |
| --- | --- |
| 502 Bad Gateway | `pm2 status` and `pm2 logs robusta --lines 100` |
| `Missing required env var` | `server/.env` missing, or pm2 wasn't started with `--cwd /var/www/robusta/server` |
| App not there after a reboot | `pm2 startup systemd` was never run, or `pm2 save` wasn't run after starting it |
| 413 on image upload | `client_max_body_size 10m;` missing in Nginx |
| 403 on the site | `chmod o+x /var/www /var/www/robusta && chmod -R o+rX /var/www/robusta/client/dist` |
| 404 on refresh of `/catalog` | `try_files $uri /index.html;` missing |
| certbot fails | DNS for `robusta.uz` doesn't point at the server yet |
| `mongod` won't start | `journalctl -u mongod -n 50`. A stale lock after a crash: `rm -f /tmp/mongodb-27017.sock` then `systemctl restart mongod` |
| pm2 keeps restarting the app | `pm2 logs robusta` for the crash, `pm2 describe robusta` for the restart count |

## Back up

The state is in MongoDB and `server/uploads/`. `server/uploads/` is git-ignored, so `git pull` leaves it alone, but never delete the project folder.

```bash
mongodump --db robusta --archive=/root/robusta-db-$(date +%F).gz --gzip
tar -czf /root/robusta-uploads-$(date +%F).tar.gz -C /var/www/robusta/server uploads
```

Copy those files off the server regularly.

## Security

You're running as root with a password that was pasted in chat. Change it with `passwd` after your first login. Better still, add your SSH key (`ssh-copy-id root@189.74.99.23`) and set `PermitRootLogin prohibit-password` and `PasswordAuthentication no` in `/etc/ssh/sshd_config`, then run `systemctl restart ssh`.
