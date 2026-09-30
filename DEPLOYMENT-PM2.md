# Robusta CRM → VPS (pm2)

Everything as `root`, on **Ubuntu 20.04 (focal)**. Domain: **crm.example.com**. Server IP: **SERVER_IP**. Replace both below.

Result: Nginx serves the React build (staff at `/`, owner at `/owner`) and proxies `/api` and `/uploads` to the Express server (pm2, port 4100), which talks to a local MongoDB.

> Run **one** pm2 instance only. The live orders stream, rate limits and order-expiry sweep live in memory, so never use cluster mode.

## 0. DNS

| Type | Name | Value |
| --- | --- | --- |
| A | `@` | `SERVER_IP` |
| A | `www` | `SERVER_IP` |

Check it with `dig +short crm.example.com`. HTTPS (step 7) fails until it resolves.

## 1. Basics

```bash
ssh root@SERVER_IP
apt update && apt upgrade -y
apt install -y git curl nginx ufw build-essential gnupg xz-utils

# Node 22 from the official tarball (works on 20.04's glibc 2.31; use linux-arm64 on ARM)
cd /tmp
NODE_TAR=$(curl -fsSL https://nodejs.org/dist/latest-v22.x/SHASUMS256.txt | grep -o 'node-v22[^ ]*-linux-x64.tar.xz' | head -1)
curl -fsSLO "https://nodejs.org/dist/latest-v22.x/$NODE_TAR"
tar -xJf "$NODE_TAR" -C /usr/local --strip-components=1
node -v && npm -v
cd ~

npm install -g pm2

ufw allow OpenSSH && ufw allow 80,443/tcp && ufw --force enable

# 2 GB swap so the build doesn't run out of memory
fallocate -l 2G /swapfile && chmod 600 /swapfile && mkswap /swapfile && swapon /swapfile
echo '/swapfile none swap sw 0 0' >> /etc/fstab
```

## 2. MongoDB 4.4

This version needs no AVX CPU. The app uses nothing newer than 4.4, and its driver (mongodb 6.20) supports it.

```bash
curl -fsSL https://www.mongodb.org/static/pgp/server-4.4.asc | gpg -o /usr/share/keyrings/mongodb-server-4.4.gpg --dearmor
echo "deb [ arch=amd64,arm64 signed-by=/usr/share/keyrings/mongodb-server-4.4.gpg ] https://repo.mongodb.org/apt/ubuntu focal/mongodb-org/4.4 multiverse" > /etc/apt/sources.list.d/mongodb-org-4.4.list
apt update && apt install -y mongodb-org
systemctl enable --now mongod
mongo --eval 'db.version()'      # 4.4.x
```

MongoDB listens on `127.0.0.1` only, and the firewall blocks port 27017.

## 3. Code & build

Private repo? Save a GitHub fine-grained token (Contents: Read-only) first:

```bash
read -rsp 'GitHub token: ' GH_TOKEN; echo
git config --global credential.helper store
printf 'https://ulugbek1060:%s@github.com\n' "$GH_TOKEN" > ~/.git-credentials
chmod 600 ~/.git-credentials
unset GH_TOKEN
```

```bash
mkdir -p /var/www/robusta && cd /var/www/robusta
git clone https://github.com/ulugbek1060/robusta.git .
git checkout main
npm ci
npm run build
```

## 4. `.env`

```bash
OWNER_PASSWORD='PUT-A-STRONG-OWNER-PASSWORD-HERE'

cat > server/.env <<EOF
PORT=4100
NODE_ENV=production
MONGODB_URI=mongodb://127.0.0.1:27017/robusta-crm
OWNER_PASSWORD=$OWNER_PASSWORD
JWT_SECRET=$(openssl rand -hex 48)
CLIENT_ORIGIN=https://crm.example.com
SMS_PROVIDER=console
PUSH_PROVIDER=console
EOF
chmod 600 server/.env
```

- **Push (FCM):** set `PUSH_PROVIDER=fcm` and add `GOOGLE_APPLICATION_CREDENTIALS=/root/firebase-sa.json`. The key file stays outside the repo, with `chmod 600`.
- **SMS:** in production `SMS_PROVIDER=console` is refused, so mobile-app OTP login answers 503 until a real SMS gateway is added.
- **Seed:** never run `npm run seed` here. It wipes branches, staff, menu, customers and orders. Create them in the owner panel instead.

## 5. pm2

```bash
cd /var/www/robusta/server
pm2 start dist/index.js --name robusta --cwd /var/www/robusta/server
pm2 save
curl http://127.0.0.1:4100/api/health      # → {"ok":true}

pm2 startup systemd
# ↑ run the exact command it prints, then:
pm2 save
```

## 6. Nginx

```bash
cat > /etc/nginx/sites-available/robusta <<'EOF'
server {
    listen 80;
    listen [::]:80;
    server_name crm.example.com www.crm.example.com;

    root /var/www/robusta/client/dist;
    index index.html;

    client_max_body_size 3m;           # menu photos are up to 2 MB
    gzip on;
    gzip_types text/css application/javascript application/json image/svg+xml;

    # Live orders board (server-sent events): no buffering, long timeout
    location = /api/admin/orders/stream {
        proxy_pass http://127.0.0.1:4100;
        proxy_http_version 1.1;
        proxy_set_header Connection '';
        proxy_set_header Host $host;
        proxy_buffering off;
        proxy_cache off;
        proxy_read_timeout 1h;
    }

    location /api/ {
        proxy_pass http://127.0.0.1:4100;
        proxy_http_version 1.1;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
    }

    location /uploads/ {
        proxy_pass http://127.0.0.1:4100;
        proxy_set_header Host $host;
        expires 30d;
    }

    location /assets/ {
        expires 1y;
        add_header Cache-Control "public, immutable";
        try_files $uri =404;
    }

    location /owner {
        try_files /owner.html =404;    # owner panel
    }

    location / {
        try_files $uri /index.html;    # staff app
    }
}
EOF

ln -sf /etc/nginx/sites-available/robusta /etc/nginx/sites-enabled/robusta
rm -f /etc/nginx/sites-enabled/default
nginx -t && systemctl reload nginx
```

## 7. HTTPS

```bash
snap install --classic certbot
ln -sf /snap/bin/certbot /usr/bin/certbot
certbot --nginx -d crm.example.com -d www.crm.example.com --redirect
```

## 8. Check

- `https://crm.example.com/api/health` → `{"ok":true}`
- `https://crm.example.com/owner` → sign in with `OWNER_PASSWORD`, then create a branch, staff and menu
- `https://crm.example.com` → staff sign-in
- Upload a menu photo and confirm it shows
- Change an order's status and confirm the Live orders board updates without a reload

## Updating

`/var/www/robusta/deploy.sh` (run `chmod +x` on it):

```bash
#!/usr/bin/env bash
set -euo pipefail
cd /var/www/robusta
git pull --ff-only
npm ci
npm run build
pm2 restart robusta
```

## Quick fixes

| Problem | Fix |
| --- | --- |
| 502 Bad Gateway | `pm2 status`, `pm2 logs robusta --lines 100` |
| `Missing required env var` | `server/.env` is missing, or pm2 wasn't started with `--cwd /var/www/robusta/server` |
| Not running after reboot | `pm2 startup systemd` + `pm2 save` |
| 413 on photo upload | `client_max_body_size 3m;` is missing |
| Live orders don't update | the SSE `location` block is missing from nginx |
| 403 on the site | `chmod o+x /var/www /var/www/robusta && chmod -R o+rX /var/www/robusta/client/dist` |
| `mongod` won't start | `journalctl -u mongod -n 50`. After a crash: `rm -f /tmp/mongodb-27017.sock && systemctl restart mongod` |

## Back up

```bash
mongodump --db robusta-crm --archive=/root/robusta-db-$(date +%F).gz --gzip
tar -czf /root/robusta-uploads-$(date +%F).tar.gz -C /var/www/robusta/server uploads
```

Copy these off the server regularly.
