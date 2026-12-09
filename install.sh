python3 - << 'EOF'
import os, re

src = "/root/panel_shop_bot"
os.makedirs("/root/gh_sync", exist_ok=True)
out_file = "/root/gh_sync/install.sh"

config_py = open(os.path.join(src, "config.py"), encoding="utf-8").read()
config_py = re.sub(r'(BOT_TOKEN\s*=\s*["\'])[^"\']+(["\'])', r'\1\2', config_py)
config_py = re.sub(r'("BOT_TOKEN"\s*:\s*["\'])[^"\']+(["\'])', r'\1\2', config_py)
config_py = re.sub(r'(ADMINS\s*=\s*\[)[^\]]*(\])', r'\g<1>\g<2>', config_py)
config_py = re.sub(r'("ADMINS"\s*:\s*\[)[^\]]*(\])', r'\g<1>\g<2>', config_py)

database_py = open(os.path.join(src, "database.py"), encoding="utf-8").read()
panel_api_py = open(os.path.join(src, "panel_api.py"), encoding="utf-8").read()
bot_py = open(os.path.join(src, "bot.py"), encoding="utf-8").read()

script = f'''#!/bin/bash
systemctl stop panel_shop_bot 2>/dev/null
apt update && apt install python3 python3-pip -y
pip3 install -U aiogram aiosqlite aiohttp requests --break-system-packages 2>/dev/null || pip3 install -U aiogram aiosqlite aiohttp requests

mkdir -p /root/panel_shop_bot && cd /root/panel_shop_bot

cat << "EOF_CONFIG" > config.py
{config_py.strip()}
EOF_CONFIG

cat << "EOF_DATABASE" > database.py
{database_py.strip()}
EOF_DATABASE

cat << "EOF_PANEL_API" > panel_api.py
{panel_api_py.strip()}
EOF_PANEL_API

cat << "EOF_BOT" > bot.py
{bot_py.strip()}
EOF_BOT

python3 config.py < /dev/tty

cat << "EOF_SERVICE" > /etc/systemd/system/panel_shop_bot.service
[Unit]
Description=Telegram Panel Shop Bot
After=network.target

[Service]
Type=simple
WorkingDirectory=/root/panel_shop_bot
ExecStart=/usr/bin/python3 /root/panel_shop_bot/bot.py
Restart=always
RestartSec=5

[Install]
WantedBy=multi-user.target
EOF_SERVICE

systemctl daemon-reload
systemctl enable panel_shop_bot
systemctl restart panel_shop_bot
echo "🎉 ربات با تمام امکانات پیشرفته آپدیت و اجرا شد!"
'''

with open(out_file, "w", encoding="utf-8") as f:
    f.write(script)
os.chmod(out_file, 0o755)
print("✅ فایل install.sh با تمام تغییرات جدید ساخته شد.")
EOF
cd /root/gh_sync && git init && git branch -M main && git add install.sh && git commit -m "Update install.sh with full new bot source" && git remote add origin https://github.com/mehdi12211390/-.git && git push -u origin main --force
