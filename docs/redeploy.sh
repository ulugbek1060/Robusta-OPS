#!/usr/bin/env bash
# Wipe and redeploy Robusta on the VPS (code, uploads and the robusta database).
# Run on the server as root: bash /root/redeploy.sh
# Backs up to /root/backup-<date> first. See docs/DEPLOYMENT-PM2.md.
set -euo pipefail

BRANCH='main'                                   # branch to deploy (live-orders-stream for the current one)
OWNER_PHONE='+998977665853'
OWNER_PASSWORD='PUT-A-STRONG-OWNER-PASSWORD-HERE'

APP=/var/www/robusta
STAMP=$(date +%F-%H%M)

# 1. Back up (kept in /root, outside the folder being deleted)
mkdir -p /root/backup-$STAMP
mongodump --db robusta --archive=/root/backup-$STAMP/db.gz --gzip || true
[ -d $APP/server/uploads ] && tar -czf /root/backup-$STAMP/uploads.tar.gz -C $APP/server uploads
[ -f $APP/server/.env ] && cp $APP/server/.env /root/backup-$STAMP/env.bak
[ -f $APP/server/firebase-key.json ] && cp $APP/server/firebase-key.json /root/firebase-key.json
echo "Backup in /root/backup-$STAMP"

# 2. Stop and delete
pm2 delete robusta || true
rm -rf $APP
mongo robusta --quiet --eval 'db.dropDatabase()'

# 3. Fresh code and build
mkdir -p $APP && cd $APP
git clone https://github.com/ulugbek1060/robusta.git .
git checkout "$BRANCH"
npm ci
npm run build

# 4. .env (same as step 4 of docs/DEPLOYMENT-PM2.md)
cat > server/.env <<EOF
PORT=4000
NODE_ENV=production
MONGODB_URI=mongodb://127.0.0.1:27017/robusta
OWNER_PHONE="$OWNER_PHONE"
OWNER_PASSWORD='PUT-A-STRONG-OWNER-PASSWORD-HERE'
JWT_SECRET=$(openssl rand -hex 48)
CLIENT_ORIGIN=https://robusta.uz
SMS_PROVIDER=console
PUSH_PROVIDER=fcm
GOOGLE_APPLICATION_CREDENTIALS=$APP/server/firebase-key.json
EOF
chmod 600 server/.env
if [ -f /root/firebase-key.json ]; then
  mv /root/firebase-key.json server/firebase-key.json && chmod 600 server/firebase-key.json
else
  echo "WARNING: no Firebase key found. scp it to $APP/server/firebase-key.json, then pm2 restart robusta"
fi

# 5. Start
cd $APP/server
pm2 start dist/index.js --name robusta --cwd $APP/server --env production
pm2 save
sleep 2
curl -fsS http://127.0.0.1:4000/api/health && echo
