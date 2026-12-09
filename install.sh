#!/usr/bin/env bash
set -e

echo "=========================================="
echo "   نصب خودکار ربات فروش و مدیریت پنل"
echo "=========================================="

read -r -p "🔑 توکن ربات تلگرام (Bot Token) را وارد کنید: " BOT_TOKEN
while [ -z "$BOT_TOKEN" ]; do
    read -r -p "❌ توکن نمی‌تواند خالی باشد. توکن ربات را وارد کنید: " BOT_TOKEN
done

read -r -p "🆔 آیدی عددی ادمین (Admin User ID) را وارد کنید: " ADMIN_ID
while ! [[ "$ADMIN_ID" =~ ^[0-9]+$ ]]; do
    read -r -p "❌ لطفاً فقط آیدی عددی معتبر وارد کنید: " ADMIN_ID
done

APP_DIR="/root/panel_shop_bot"
mkdir -p "$APP_DIR"

pip install -q --upgrade aiogram aiosqlite aiohttp --break-system-packages 2>/dev/null || pip install -q --upgrade aiogram aiosqlite aiohttp

cat << PYEOF > "$APP_DIR/config.py"
import os

BOT_TOKEN = os.getenv("BOT_TOKEN", "$BOT_TOKEN")
ADMIN_ID = int(os.getenv("ADMIN_ID", "$ADMIN_ID"))
ADMIN_IDS = [ADMIN_ID]
_cfg = {
    "BOT_TOKEN": BOT_TOKEN,
    "ADMIN_ID": ADMIN_ID,
    "ADMIN_IDS": ADMIN_IDS,
}
PYEOF

if [ ! -f "$APP_DIR/database.py" ]; then
cat << PYEOF > "$APP_DIR/database.py"
import aiosqlite

DB_NAME = "/root/panel_shop_bot/bot_database.db"

async def init_db():
    async with aiosqlite.connect(DB_NAME) as db:
        await db.execute("""
            CREATE TABLE IF NOT EXISTS users (
                user_id INTEGER PRIMARY KEY,
                username TEXT,
                full_name TEXT,
                balance INTEGER DEFAULT 0,
                invited_by INTEGER DEFAULT 0,
                used_test INTEGER DEFAULT 0,
                is_banned INTEGER DEFAULT 0,
                joined_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
            )
        """)
        await db.execute("""
            CREATE TABLE IF NOT EXISTS panels (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                name TEXT,
                panel_type TEXT,
                url TEXT,
                username TEXT,
                password TEXT
            )
        """)
        await db.execute("""
            CREATE TABLE IF NOT EXISTS categories (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                title TEXT,
                cat_type TEXT,
                panel_id INTEGER
            )
        """)
        await db.execute("""
            CREATE TABLE IF NOT EXISTS plans (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                panel_id INTEGER,
                category_id INTEGER,
                title TEXT,
                price INTEGER,
                days INTEGER,
                volume_gb INTEGER,
                user_limit INTEGER
            )
        """)
        await db.execute("""
            CREATE TABLE IF NOT EXISTS renew_packs (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                panel_id INTEGER,
                title TEXT,
                price INTEGER,
                days INTEGER,
                volume_gb INTEGER,
                user_limit INTEGER
            )
        """)
        await db.execute("""
            CREATE TABLE IF NOT EXISTS discounts (
                code TEXT PRIMARY KEY,
                percent INTEGER,
                max_uses INTEGER,
                used_count INTEGER DEFAULT 0
            )
        """)
        await db.execute("""
            CREATE TABLE IF NOT EXISTS orders (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                user_id INTEGER,
                plan_id INTEGER,
                panel_id INTEGER,
                admin_username TEXT,
                admin_password TEXT,
                price_paid INTEGER,
                expire_ts INTEGER DEFAULT 0,
                start_ts INTEGER DEFAULT 0,
                is_expired INTEGER DEFAULT 0,
                details TEXT,
                created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
            )
        """)
        await db.execute("""
            CREATE TABLE IF NOT EXISTS payments (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                user_id INTEGER,
                amount INTEGER,
                status TEXT DEFAULT 'pending',
                created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
            )
        """)
        await db.execute("""
            CREATE TABLE IF NOT EXISTS settings (
                key TEXT PRIMARY KEY,
                value TEXT
            )
        """)
        await db.commit()
PYEOF
fi

if [ ! -f "$APP_DIR/panel_api.py" ]; then
cat << PYEOF > "$APP_DIR/panel_api.py"
import aiohttp

async def create_reseller_admin(panel_type, base_url, sudo_user, sudo_pass, days=30, volume_gb=0, user_limit=0, custom_username=None):
    return {"ok": False, "error": "API module placeholder"}

async def disable_reseller_admin(base_url, sudo_user, sudo_pass, admin_username):
    return {"ok": True}

async def create_test_sub_user(base_url, sudo_user, sudo_pass, hours=24, volume_gb=1):
    return {"ok": False}

async def renew_reseller_admin(base_url, sudo_user, sudo_pass, admin_username, add_days=0, add_volume_gb=0, add_user_limit=0):
    return {"ok": True}

async def change_reseller_password(base_url, sudo_user, sudo_pass, admin_username, new_password):
    return {"ok": True}

async def get_reseller_info(base_url, sudo_user, sudo_pass, admin_username):
    return {"ok": False}

async def modify_reseller_volume(base_url, sudo_user, sudo_pass, admin_username, delta_gb):
    return {"ok": True}

async def set_reseller_ban(base_url, sudo_user, sudo_pass, admin_username, ban: bool):
    return {"ok": True}
PYEOF
fi

cat << SVC > /etc/systemd/system/panel_shop_bot.service
[Unit]
Description=Telegram Panel Shop Bot
After=network.target

[Service]
Type=simple
WorkingDirectory=$APP_DIR
ExecStart=/usr/bin/python3 $APP_DIR/bot.py
Restart=always
RestartSec=4

[Install]
WantedBy=multi-user.target
SVC

systemctl daemon-reload
systemctl enable panel_shop_bot
systemctl restart panel_shop_bot

echo "✅ نصب تمام شد و سرویس panel_shop_bot روشن است!"
