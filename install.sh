#!/bin/bash
systemctl stop panel_shop_bot 2>/dev/null
apt update && apt install python3 python3-pip -y
pip3 install -U aiogram aiosqlite aiohttp requests --break-system-packages 2>/dev/null || pip3 install -U aiogram aiosqlite aiohttp requests

mkdir -p /root/panel_shop_bot && cd /root/panel_shop_bot

cat << "EOF_CONFIG" > config.py
import os, json

SETTINGS_FILE = "settings.json"

DEFAULT_CFG = {
    "BOT_TOKEN": "",
    "ADMINS": [],
    "CARD_NUMBER": "تنظیم نشده",
    "CARD_HOLDER": "تنظیم نشده",
    "CARD_ACTIVE": True,
    "SUPPORT_ID": "@Support",
    "SUPPORT_MODE": "ticket",
    "SUPPORT_ACTIVE": True,
    "SUPPORT_WELCOME_TEXT": "☎️ <b>پشتیبانی</b>\n\nپاسخ بیشتر پرسش‌ها را می‌توانید در بخش «سوالات متداول» پیدا کنید.\nاگر پاسخ سوال خود را نیافتید، از دکمه‌ی «ثبت تیکت» برای من پیام بگذارید.",
    "TICKET_PROMPT_TEXT": "🎫 <b>ثبت تیکت</b>\n\n📝 پیام خود را بنویسید تا مستقیماً برای مدیریت ارسال شود.\nمی‌توانید پیام متنی، عکس، ویدیو، فایل یا ویس ارسال کنید.",
    "START_TEXT": "سلام و درود {name} عزیز 👋\nشما می‌توانید با خرید پنل خود یک نمایندگی فروش اختصاصی داشته باشید 🎭🎉\n\nهمین الان اشتراکتون رو با کف قیمت خریداری کنید",
    "HELP_TEXT": "🧩 <b>راهنمای استفاده از ربات:</b>\n\n1. ابتدا از بخش «💸 شارژ حساب» کیف پول خود را شارژ کنید.\n2. وارد بخش «🛍 خرید پنل نمایندگی» شوید و پلن دلخواه را انتخاب کنید.\n3. نام کاربری دلخواه خود را وارد کرده و آنی پنل اختصاصی را تحویل بگیرید.",
    "BUY_TEXT": "🛍 <b>لیست پلن‌های نمایندگی:</b>\nجهت مشاهده جزئیات و خرید روی پلن کلیک کنید:",
    "TARIFF_TEXT": "💰 <b>لیست تعرفه‌ها و مشخصات پنل‌های نمایندگی:</b>",
    "CHANNEL_ID": "",
    "LOG_CHANNEL_ID": "",
    "REF_BONUS": 5000,
    "TEST_ENABLED": True,
    "TEST_PANEL_ID": 0,
    "TEST_HOURS": 24,
    "TEST_VOLUME_GB": 1,
    "EXTRA_GB_PRICE": 1500,
    "EXTRA_GB_MIN": 50,
    "CAT_VOL_NAME": "📊 پنل‌های حجمی",
    "CAT_UNL_NAME": "♾ پنل‌های نامحدود یوزری",
    "AUTH_PHONE_REQUIRED": False,
    "BTN_BUY": "🛍 خرید پنل نمایندگی",
    "BTN_MANAGE": "📊 مدیریت پنل",
    "BTN_CHARGE": "💸 شارژ حساب",
    "BTN_TARIFF": "💰 تعرفه ها",
    "BTN_SUPPORT": "☎️ پشتیبانی",
    "BTN_PROFILE": "👤 حساب کاربری",
    "BTN_HELP": "🧩 راهنما",
    "BTN_REF": "👥 زیرمجموعه‌گیری",
    "BTN_TEST": "🧪 دریافت تست"
}

def load_or_setup_config():
    if os.path.exists(SETTINGS_FILE):
        with open(SETTINGS_FILE, "r", encoding="utf-8") as f:
            cur = json.load(f)
        updated = False
        for k, v in DEFAULT_CFG.items():
            if k not in cur:
                cur[k] = v
                updated = True
        if updated:
            save_cfg(cur)
        return cur

    print("\n=========================================")
    print("⚙️  راه‌اندازی ربات فروش پنل")
    print("=========================================")

    while True:
        bot_token = input("1. توکن ربات (Bot Token) را وارد کنید: ").strip()
        if ":" in bot_token and len(bot_token) > 20:
            break
        print("❌ توکن نامعتبر است! دوباره وارد کنید.")

    while True:
        admin_input = input("2. آیدی عددی ادمین (یا چند آیدی با کاما ،) را وارد کنید: ").strip()
        try:
            admins = [int(x.strip()) for x in admin_input.split(",") if x.strip()]
            if admins:
                break
        except ValueError:
            pass
        print("❌ لطفاً فقط عدد وارد کنید (مثال: 123456789).")

    data = dict(DEFAULT_CFG)
    data["BOT_TOKEN"] = bot_token
    data["ADMINS"] = admins
    save_cfg(data)
    print("\n✅ تنظیمات ذخیره شد! در حال اجرای ربات...\n")
    return data

def get_cfg():
    with open(SETTINGS_FILE, "r", encoding="utf-8") as f:
        return json.load(f)

def save_cfg(new_data):
    with open(SETTINGS_FILE, "w", encoding="utf-8") as f:
        json.dump(new_data, f, ensure_ascii=False, indent=4)

_cfg = load_or_setup_config()
BOT_TOKEN = _cfg["BOT_TOKEN"]
EOF_CONFIG

cat << "EOF_DATABASE" > database.py
import aiosqlite

DB_NAME = "panel_shop.db"

async def init_db():
    async with aiosqlite.connect(DB_NAME) as db:
        await db.execute("CREATE TABLE IF NOT EXISTS users (user_id INTEGER PRIMARY KEY, username TEXT, full_name TEXT, phone TEXT DEFAULT '', balance INTEGER DEFAULT 0, is_banned INTEGER DEFAULT 0, invited_by INTEGER DEFAULT 0, used_test INTEGER DEFAULT 0, joined_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP)")
        await db.execute("CREATE TABLE IF NOT EXISTS panels (id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT, panel_type TEXT, url TEXT, username TEXT, password TEXT, test_enabled INTEGER DEFAULT 0, test_hours INTEGER DEFAULT 24, test_volume_gb INTEGER DEFAULT 1)")
        await db.execute("CREATE TABLE IF NOT EXISTS categories (id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT, cat_type TEXT DEFAULT 'custom')")
        await db.execute("CREATE TABLE IF NOT EXISTS plans (id INTEGER PRIMARY KEY AUTOINCREMENT, panel_id INTEGER, category_id INTEGER DEFAULT 0, title TEXT, price INTEGER, days INTEGER DEFAULT 0, volume_gb INTEGER DEFAULT 0, user_limit INTEGER DEFAULT 0)")
        await db.execute("CREATE TABLE IF NOT EXISTS renew_packs (id INTEGER PRIMARY KEY AUTOINCREMENT, panel_id INTEGER, title TEXT, price INTEGER, days INTEGER DEFAULT 0, volume_gb INTEGER DEFAULT 0, user_limit INTEGER DEFAULT 0)")
        await db.execute("CREATE TABLE IF NOT EXISTS discounts (code TEXT PRIMARY KEY, percent INTEGER, max_uses INTEGER DEFAULT 100, used_count INTEGER DEFAULT 0)")
        await db.execute("CREATE TABLE IF NOT EXISTS payments (id INTEGER PRIMARY KEY AUTOINCREMENT, user_id INTEGER, amount INTEGER, status TEXT DEFAULT 'pending', created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP)")
        await db.execute("CREATE TABLE IF NOT EXISTS pinned_msgs (id INTEGER PRIMARY KEY AUTOINCREMENT, chat_id INTEGER, message_id INTEGER)")
        await db.execute("CREATE TABLE IF NOT EXISTS orders (id INTEGER PRIMARY KEY AUTOINCREMENT, user_id INTEGER, plan_id INTEGER, panel_id INTEGER DEFAULT 0, admin_username TEXT DEFAULT '', admin_password TEXT DEFAULT '', price_paid INTEGER DEFAULT 0, expire_ts INTEGER DEFAULT 0, is_expired INTEGER DEFAULT 0, expired_at INTEGER DEFAULT 0, details TEXT, created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP)")
        
        for col_sql in [
            "ALTER TABLE panels ADD COLUMN test_enabled INTEGER DEFAULT 0",
            "ALTER TABLE panels ADD COLUMN test_hours INTEGER DEFAULT 24",
            "ALTER TABLE panels ADD COLUMN test_volume_gb INTEGER DEFAULT 1",
            "ALTER TABLE plans ADD COLUMN category_id INTEGER DEFAULT 0",
            "ALTER TABLE plans ADD COLUMN volume_gb INTEGER DEFAULT 0",
            "ALTER TABLE plans ADD COLUMN user_limit INTEGER DEFAULT 0",
            "ALTER TABLE users ADD COLUMN phone TEXT DEFAULT ''",
            "ALTER TABLE users ADD COLUMN is_banned INTEGER DEFAULT 0",
            "ALTER TABLE users ADD COLUMN invited_by INTEGER DEFAULT 0",
            "ALTER TABLE users ADD COLUMN used_test INTEGER DEFAULT 0",
            "ALTER TABLE orders ADD COLUMN panel_id INTEGER DEFAULT 0",
            "ALTER TABLE orders ADD COLUMN admin_username TEXT DEFAULT ''",
            "ALTER TABLE orders ADD COLUMN admin_password TEXT DEFAULT ''",
            "ALTER TABLE orders ADD COLUMN price_paid INTEGER DEFAULT 0",
            "ALTER TABLE orders ADD COLUMN expire_ts INTEGER DEFAULT 0",
            "ALTER TABLE orders ADD COLUMN is_expired INTEGER DEFAULT 0",
            "ALTER TABLE orders ADD COLUMN expired_at INTEGER DEFAULT 0",
            "ALTER TABLE payments ADD COLUMN created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP"
        ]:
            try:
                await db.execute(col_sql)
            except Exception:
                pass
        
        try:
            await db.execute("ALTER TABLE categories ADD COLUMN name TEXT")
            await db.execute("UPDATE categories SET name = title WHERE name IS NULL")
        except Exception:
            pass

        
        for _sql in [
            "ALTER TABLE discounts ADD COLUMN expires_at TEXT DEFAULT ''",
            "ALTER TABLE discounts ADD COLUMN target_type TEXT DEFAULT 'all'"
        ]:
            try:
                await db.execute(_sql)
            except Exception:
                pass

        await db.commit()
EOF_DATABASE

cat << "EOF_PANEL_API" > panel_api.py
import aiohttp, random, string, time, re
from urllib.parse import urlparse

def gen_creds(custom_user=None, prefix="panel"):
    if custom_user:
        clean_u = re.sub(r'[^a-zA-Z0-9_]', '', custom_user)
        username = clean_u if len(clean_u) >= 3 else f"{prefix}_{''.join(random.choices(string.digits, k=5))}"
    else:
        username = f"{prefix}_{''.join(random.choices(string.digits, k=5))}"
    
    letters = ''.join(random.choices(string.ascii_letters, k=9))
    digits = ''.join(random.choices(string.digits, k=3))
    specials = ''.join(random.choices("@#$!", k=2))
    raw_pass = list(letters + digits + specials)
    random.shuffle(raw_pass)
    password = ''.join(raw_pass)
    return username, password

def clean_root_url(raw_url):
    parsed = urlparse(raw_url.strip())
    if parsed.scheme and parsed.netloc:
        return f"{parsed.scheme}://{parsed.netloc}"
    return raw_url.rstrip("/").replace("/dashboard", "")

async def get_panel_token(session, root_url, sudo_user, sudo_pass):
    last_err = ""
    for url in (f"{root_url}/api/admins/token", f"{root_url}/api/admin/token"):
        try:
            resp = await session.post(url, data={"username": sudo_user, "password": sudo_pass})
            if resp.status == 200:
                tdata = await resp.json()
                tok = tdata.get("access_token")
                if tok:
                    return tok, ""
            else:
                last_err = f"{resp.status}: {await resp.text()}"
        except Exception as e:
            last_err = str(e)
    return None, last_err

async def ping_panel_connection(base_url, sudo_user, sudo_pass):
    root_url = clean_root_url(base_url)
    t0 = time.monotonic()
    connector = aiohttp.TCPConnector(ssl=False)
    timeout = aiohttp.ClientTimeout(total=8)
    try:
        async with aiohttp.ClientSession(connector=connector, timeout=timeout) as session:
            tok, err = await get_panel_token(session, root_url, sudo_user, sudo_pass)
            ms = int((time.monotonic() - t0) * 1000)
            if tok:
                return True, f"✅ اتصال موفق به پنل!\n⏱ پینگ API: {ms} ms"
            return False, f"❌ سرور در دسترس است ({ms} ms) اما ورود ناموفق بود:\n{err[:100]}"
    except Exception as e:
        return False, f"❌ عدم ارتباط با سرور پنل:\n{str(e)[:100]}"

async def create_reseller_admin(panel_type, base_url, sudo_user, sudo_pass, days=0, hours=0, volume_gb=0, user_limit=0, custom_username=None):
    root_url = clean_root_url(base_url)
    new_user, new_pass = gen_creds(custom_username, "panel")
    
    data_limit_bytes = int(volume_gb) * (1024 ** 3) if int(volume_gb) > 0 else None
    max_users = int(user_limit) if int(user_limit) > 0 else None
    total_sec = (int(days) * 86400) + (int(hours) * 3600)
    expire_ts = int(time.time()) + total_sec if total_sec > 0 else None

    connector = aiohttp.TCPConnector(ssl=False)
    async with aiohttp.ClientSession(connector=connector) as session:
        access_token, last_err = await get_panel_token(session, root_url, sudo_user, sudo_pass)
        if not access_token:
            return False, f"خطا در ورود به API پنل:\n{last_err}"

        headers = {"Authorization": f"Bearer {access_token}", "Content-Type": "application/json"}

        operator_roles = []
        for r_url in (f"{root_url}/api/roles", f"{root_url}/api/admin/roles", f"{root_url}/api/role"):
            try:
                r_resp = await session.get(r_url, headers=headers)
                if r_resp.status == 200:
                    rdata = await r_resp.json()
                    rlist = rdata if isinstance(rdata, list) else rdata.get("roles", rdata.get("items", []))
                    for item in rlist:
                        if isinstance(item, dict) and "id" in item:
                            rname = str(item.get("name", "")).lower()
                            if "operator" in rname or "اپراتور" in rname or "reseller" in rname:
                                operator_roles.insert(0, item["id"])
                            elif rname not in ("sudo", "owner", "superadmin", "administrator", "admin"):
                                operator_roles.append(item["id"])
                    if operator_roles:
                        break
            except Exception:
                pass

        candidate_roles = list(dict.fromkeys(operator_roles + [3, 4, 2, 1]))
        create_url = f"{root_url}/api/admin"

        for rid in candidate_roles:
            payload = {
                "username": new_user,
                "password": new_pass,
                "role_id": rid,
                "is_sudo": False,
                "telegram_id": None,
                "discord_webhook": None
            }
            if data_limit_bytes is not None:
                payload["data_limit"] = data_limit_bytes
            if max_users is not None:
                payload["users_limit"] = max_users
                payload["max_users"] = max_users
            if expire_ts is not None:
                payload["expire"] = expire_ts

            resp = await session.post(create_url, json=payload, headers=headers)
            if resp.status in (200, 201):
                return True, {"username": new_user, "password": new_pass}
            if resp.status == 409:
                return False, "این نام کاربری قبلاً در پنل ثبت شده است! نام دیگری انتخاب کنید."
            
            err_body = await resp.text()
            last_err = f"role_id={rid} -> {resp.status}: {err_body}"
            if "role" not in err_body.lower():
                break

        return False, f"خطا در ساخت اوپراتور:\n{last_err}"

async def get_reseller_info(base_url, sudo_user, sudo_pass, target_username):
    root_url = clean_root_url(base_url)
    connector = aiohttp.TCPConnector(ssl=False)
    async with aiohttp.ClientSession(connector=connector) as session:
        access_token, err = await get_panel_token(session, root_url, sudo_user, sudo_pass)
        if not access_token:
            return False, f"AUTH_ERR: {err}"
        headers = {"Authorization": f"Bearer {access_token}"}

        def _parse_admin(d):
            d_limit = d.get("data_limit") or 0
            d_used = d.get("used_traffic") or d.get("data_used") or 0
            st_val = str(d.get("status", "")).lower()
            is_dis = bool(
                d.get("is_disabled") is True
                or d.get("disabled") is True
                or d.get("is_active") is False
                or d.get("active") is False
                or st_val in ("disabled", "inactive", "off", "banned")
            )
            return {
                "total_gb": round(d_limit / (1024 ** 3), 2) if d_limit else 0,
                "used_gb": round(d_used / (1024 ** 3), 2),
                "is_disabled": is_dis
            }

        for ep in (f"{root_url}/api/admin/{target_username}", f"{root_url}/api/admins/{target_username}"):
            resp = await session.get(ep, headers=headers)
            if resp.status == 200:
                return True, _parse_admin(await resp.json())

        list_resp = await session.get(f"{root_url}/api/admins", headers=headers)
        if list_resp.status == 200:
            ldata = await list_resp.json()
            items = ldata if isinstance(ldata, list) else ldata.get("admins", ldata.get("items", []))
            for item in items:
                if isinstance(item, dict) and item.get("username") == target_username:
                    return True, _parse_admin(item)
            return False, "NOT_FOUND_IN_PANEL"

        return False, f"API_ERR ({list_resp.status})"

async def modify_reseller_volume(base_url, sudo_user, sudo_pass, target_username, delta_gb):
    root_url = clean_root_url(base_url)
    connector = aiohttp.TCPConnector(ssl=False)
    async with aiohttp.ClientSession(connector=connector) as session:
        access_token, err = await get_panel_token(session, root_url, sudo_user, sudo_pass)
        if not access_token:
            return False, err
        headers = {"Authorization": f"Bearer {access_token}", "Content-Type": "application/json"}
        g_resp = await session.get(f"{root_url}/api/admin/{target_username}", headers=headers)
        if g_resp.status != 200:
            return False, "اوپراتور در پنل یافت نشد."
        adata = await g_resp.json()
        cur_bytes = adata.get("data_limit") or 0
        new_bytes = max(0, cur_bytes + int(delta_gb * (1024 ** 3)))
        resp = await session.put(f"{root_url}/api/admin/{target_username}", json={"data_limit": new_bytes, "is_disabled": False, "password": None}, headers=headers)
        if resp.status in (200, 201):
            return True, round(new_bytes / (1024 ** 3), 2)
        return False, f"خطا ({resp.status}): {await resp.text()}"

async def set_reseller_ban(base_url, sudo_user, sudo_pass, target_username, ban_state: bool):
    root_url = clean_root_url(base_url)
    connector = aiohttp.TCPConnector(ssl=False)
    async with aiohttp.ClientSession(connector=connector) as session:
        access_token, err = await get_panel_token(session, root_url, sudo_user, sudo_pass)
        if not access_token:
            return False, err
        headers = {"Authorization": f"Bearer {access_token}", "Content-Type": "application/json"}
        payload = {
            "is_disabled": ban_state,
            "is_active": not ban_state,
            "status": "disabled" if ban_state else "active",
            "password": None
        }
        for ep in (f"{root_url}/api/admin/{target_username}", f"{root_url}/api/admins/{target_username}"):
            resp = await session.put(ep, json=payload, headers=headers)
            if resp.status in (200, 201):
                return True, ""
        return False, "FAILED"

async def disable_reseller_admin(base_url, sudo_user, sudo_pass, target_username):
    if not target_username:
        return False
    root_url = clean_root_url(base_url)
    connector = aiohttp.TCPConnector(ssl=False)
    async with aiohttp.ClientSession(connector=connector) as session:
        access_token, _ = await get_panel_token(session, root_url, sudo_user, sudo_pass)
        if not access_token:
            return False
        headers = {"Authorization": f"Bearer {access_token}", "Content-Type": "application/json"}
        r1 = await session.put(f"{root_url}/api/admin/{target_username}", json={"is_disabled": True, "password": None}, headers=headers)
        if r1.status in (200, 204):
            return True
        r2 = await session.delete(f"{root_url}/api/admin/{target_username}", headers=headers)
        return r2.status in (200, 204)

async def delete_reseller_admin_hard(base_url, sudo_user, sudo_pass, target_username):
    if not target_username:
        return False
    root_url = clean_root_url(base_url)
    connector = aiohttp.TCPConnector(ssl=False)
    async with aiohttp.ClientSession(connector=connector) as session:
        access_token, _ = await get_panel_token(session, root_url, sudo_user, sudo_pass)
        if not access_token:
            return False
        headers = {"Authorization": f"Bearer {access_token}"}
        r = await session.delete(f"{root_url}/api/admin/{target_username}", headers=headers)
        return r.status in (200, 204, 404)

async def create_test_sub_user(base_url, sudo_user, sudo_pass, hours=24, volume_gb=1, custom_username=None):
    root_url = clean_root_url(base_url)
    new_user, _ = gen_creds(custom_username, "test")
    data_limit_bytes = int(volume_gb) * (1024 ** 3) if int(volume_gb) > 0 else 0
    total_sec = int(hours) * 3600
    expire_ts = int(time.time()) + total_sec if total_sec > 0 else 0

    connector = aiohttp.TCPConnector(ssl=False)
    async with aiohttp.ClientSession(connector=connector) as session:
        access_token, last_err = await get_panel_token(session, root_url, sudo_user, sudo_pass)
        if not access_token:
            return False, f"خطا در ورود به API پنل:\n{last_err}"

        headers = {"Authorization": f"Bearer {access_token}", "Content-Type": "application/json"}

        inbounds_map = {}
        group_ids = []
        try:
            g_resp = await session.get(f"{root_url}/api/groups", headers=headers)
            if g_resp.status == 200:
                gdata = await g_resp.json()
                glist = gdata if isinstance(gdata, list) else gdata.get("groups", gdata.get("items", []))
                group_ids = [g["id"] for g in glist if isinstance(g, dict) and "id" in g]
        except Exception:
            pass

        try:
            i_resp = await session.get(f"{root_url}/api/inbounds", headers=headers)
            if i_resp.status == 200:
                idata = await i_resp.json()
                if isinstance(idata, dict):
                    for proto, items in idata.items():
                        if isinstance(items, list):
                            inbounds_map[proto] = [x.get("tag") for x in items if isinstance(x, dict) and x.get("tag")]
        except Exception:
            pass

        payload_pg = {
            "username": new_user,
            "data_limit": data_limit_bytes,
            "expire": expire_ts,
            "status": "active",
            "note": "Test Bot"
        }
        if group_ids:
            payload_pg["group_ids"] = group_ids
        if inbounds_map:
            payload_pg["inbounds"] = inbounds_map
            payload_pg["proxies"] = {k: {} for k in inbounds_map.keys()}

        payload_min = {
            "username": new_user,
            "data_limit": data_limit_bytes,
            "expire": expire_ts
        }

        for pld in (payload_pg, payload_min):
            resp = await session.post(f"{root_url}/api/user", json=pld, headers=headers)
            if resp.status in (200, 201):
                udata = await resp.json()
                sub_url = udata.get("subscription_url") or udata.get("sub_url") or ""
                if sub_url and sub_url.startswith("/"):
                    sub_url = f"{root_url}{sub_url}"
                if not sub_url and udata.get("token"):
                    sub_url = f"{root_url}/sub/{udata['token']}"
                if not sub_url:
                    sub_url = f"{root_url}/sub/{new_user}"
                return True, {"username": new_user, "sub_url": sub_url}
            if resp.status == 409:
                return False, "این نام کاربری قبلاً وجود دارد! نام دیگری وارد کنید."
            last_err = f"{resp.status}: {await resp.text()}"

        return False, f"خطا در ساخت اکانت تست:\n{last_err}"

async def renew_reseller_admin(base_url, sudo_user, sudo_pass, target_username, add_days=0, add_volume_gb=0, add_user_limit=0):
    if not target_username:
        return False, "نام کاربری اوپراتور ثبت نشده است."
    root_url = clean_root_url(base_url)
    connector = aiohttp.TCPConnector(ssl=False)
    async with aiohttp.ClientSession(connector=connector) as session:
        access_token, last_err = await get_panel_token(session, root_url, sudo_user, sudo_pass)
        if not access_token:
            return False, f"خطا در ورود به API پنل:\n{last_err}"

        headers = {"Authorization": f"Bearer {access_token}", "Content-Type": "application/json"}

        cur_data_limit = 0
        cur_users_limit = 0
        cur_expire = 0
        try:
            g_resp = await session.get(f"{root_url}/api/admin/{target_username}", headers=headers)
            if g_resp.status == 200:
                adata = await g_resp.json()
                cur_data_limit = adata.get("data_limit") or 0
                cur_users_limit = adata.get("users_limit") or adata.get("max_users") or 0
                cur_expire = adata.get("expire") or 0
        except Exception:
            pass

        now_ts = int(time.time())
        base_exp = cur_expire if cur_expire > now_ts else now_ts
        new_expire = base_exp + (int(add_days) * 86400) if int(add_days) > 0 else None

        if int(add_volume_gb) == 0 and int(add_user_limit) > 0:
            new_data_limit = None
            new_users_limit = int(add_user_limit)
        elif int(add_volume_gb) > 0 and int(add_user_limit) == 0:
            new_data_limit = cur_data_limit + (int(add_volume_gb) * (1024 ** 3))
            new_users_limit = None
        else:
            new_data_limit = (cur_data_limit + (int(add_volume_gb) * (1024 ** 3))) if int(add_volume_gb) > 0 else None
            new_users_limit = (cur_users_limit + int(add_user_limit)) if int(add_user_limit) > 0 else None

        payload = {
            "is_disabled": False,
            "password": None,
            "data_limit": new_data_limit,
            "users_limit": new_users_limit,
            "max_users": new_users_limit
        }
        if new_expire is not None:
            payload["expire"] = new_expire

        resp = await session.put(f"{root_url}/api/admin/{target_username}", json=payload, headers=headers)
        if resp.status in (200, 201):
            return True, {"new_expire": new_expire or 0}
        return False, f"خطا در تمدید/تبدیل اوپراتور ({resp.status}): {await resp.text()}"

async def change_reseller_password(base_url, sudo_user, sudo_pass, target_username, new_password):
    root_url = clean_root_url(base_url)
    connector = aiohttp.TCPConnector(ssl=False)
    async with aiohttp.ClientSession(connector=connector) as session:
        access_token, _ = await get_panel_token(session, root_url, sudo_user, sudo_pass)
        if not access_token:
            return False, "خطا در اتصال به پنل"
        headers = {"Authorization": f"Bearer {access_token}", "Content-Type": "application/json"}
        resp = await session.put(f"{root_url}/api/admin/{target_username}", json={"password": new_password}, headers=headers)
        if resp.status in (200, 201):
            return True, "رمز عبور با موفقیت تغییر کرد."
        return False, f"خطا ({resp.status}): {await resp.text()}"
EOF_PANEL_API

cat << "EOF_BOT" > bot.py
import asyncio, logging, time, random, string, aiosqlite
from datetime import datetime
from aiogram import Bot, Dispatcher, F
from aiogram.enums import ParseMode
try:
    from aiogram.enums import ButtonStyle
except Exception:
    ButtonStyle = None
from aiogram.client.default import DefaultBotProperties
from aiogram.filters import CommandStart, CommandObject
from aiogram.fsm.context import FSMContext
from aiogram.fsm.state import State, StatesGroup
from aiogram.types import (
    Message,
    CallbackQuery,
    ReplyKeyboardMarkup,
    KeyboardButton,
    InlineKeyboardMarkup,
    InlineKeyboardButton,
    CopyTextButton,
)
import config
from database import init_db, DB_NAME
from panel_api import (
    create_reseller_admin, disable_reseller_admin, create_test_sub_user,
    renew_reseller_admin, change_reseller_password, get_reseller_info,
    modify_reseller_volume, set_reseller_ban, delete_reseller_admin_hard,
    ping_panel_connection
)

logging.basicConfig(level=logging.INFO)

# --- AUTO_DELETE_PREV_MSG ---
from aiogram.client.session.middlewares.base import BaseRequestMiddleware
from aiogram.methods import SendMessage, SendPhoto, SendDocument, SendVideo, SendAnimation

_LAST_BOT_MSG_ID = {}

class _AutoDeletePrevMiddleware(BaseRequestMiddleware):
    async def __call__(self, make_request, bot, method):
        res = await make_request(bot, method)
        try:
            if isinstance(method, (SendMessage, SendPhoto, SendDocument, SendVideo, SendAnimation)):
                chat_id = getattr(method, "chat_id", None)
                new_mid = getattr(res, "message_id", None)
                if chat_id and new_mid:
                    prev_mid = _LAST_BOT_MSG_ID.get(chat_id)
                    _LAST_BOT_MSG_ID[chat_id] = new_mid
                    if prev_mid and prev_mid != new_mid:
                        try:
                            await bot.delete_message(chat_id=chat_id, message_id=prev_mid)
                        except Exception:
                            pass
        except Exception:
            pass
        return res
# --- END_AUTO_DELETE_PREV_MSG ---

bot = Bot(token=config.BOT_TOKEN, default=DefaultBotProperties(parse_mode=ParseMode.HTML))
bot.session.middleware(_AutoDeletePrevMiddleware())
dp = Dispatcher()

@dp.callback_query.outer_middleware()
async def _fx_btn_direct_mw(handler, event, data):
    if isinstance(event, CallbackQuery) and event.data:
        d = event.data
        if d.startswith("fx_"):
            try:
                return await handler(event, data)
            except Exception as e:
                try:
                    await event.answer(f"خطا: {str(e)[:120]}", show_alert=True)
                except Exception:
                    pass
                return
    return await handler(event, data)


NAV_STACK: dict[int, list[str]] = {}



def _styled_btn(text, callback_data=None, url=None, copy_text=None, color=None):
    kwargs = {"text": text}
    if callback_data is not None:
        kwargs["callback_data"] = callback_data
    if url is not None:
        kwargs["url"] = url
    if copy_text is not None:
        kwargs["copy_text"] = copy_text
    eff_color = color
    if eff_color is None:
        try:
            gcol = get_global_btn_color()
            if gcol in ("red", "blue", "green"):
                eff_color = gcol
        except Exception:
            pass
    try:
        if ButtonStyle is not None and eff_color in ("red", "blue", "green"):
            st_map = {
                "red": getattr(ButtonStyle, "DANGER", None),
                "blue": getattr(ButtonStyle, "PRIMARY", None),
                "green": getattr(ButtonStyle, "SUCCESS", None),
            }
            st_val = st_map.get(eff_color)
            if st_val is not None:
                kwargs["style"] = st_val
    except Exception:
        pass
    try:
        return InlineKeyboardButton(**kwargs)
    except TypeError:
        kwargs.pop("style", None)
        return InlineKeyboardButton(**kwargs)

def nav_reply_menu():
    return ReplyKeyboardMarkup(
        keyboard=[
            [KeyboardButton(text="🔙 بازگشت به منوی قبل"), KeyboardButton(text="🏠 بازگشت به منوی اصلی")]
        ],
        resize_keyboard=True
    )

def push_nav(uid: int, screen: str):
    st = NAV_STACK.setdefault(uid, ["main"])
    if not st or st[-1] != screen:
        st.append(screen)


class BtnColorState(StatesGroup):
    btn_key = State()
    custom_badge = State()

class AddPanelState(StatesGroup):
    name = State()
    panel_type = State()
    url = State()
    username = State()
    password = State()

class EditPanelState(StatesGroup):
    panel_id = State()
    field = State()
    value = State()

class DynCategoryState(StatesGroup):
    new_cat_name = State()
    rename_cat_id = State()
    add_prod_panel = State()
    add_prod_title = State()
    add_prod_price = State()
    add_prod_days = State()
    add_prod_vol = State()
    add_prod_ulimit = State()
    edit_prod_val = State()

class AddDiscountState(StatesGroup):
    code = State()
    percent = State()
    max_uses = State()
    days = State()
    edit_uses = State()
    edit_days = State()

class ChangePassState(StatesGroup):
    new_pass = State()

class TransferPanelState(StatesGroup):
    target_uid = State()

class ExtraVolBuyState(StatesGroup):
    gb_amount = State()

class ExtraVolCfgState(StatesGroup):
    gb_price = State()
    gb_min = State()

class BuyUserState(StatesGroup):
    discount_code = State()
    custom_username = State()

class TestUserState(StatesGroup):
    custom_username = State()

class DepositState(StatesGroup):
    amount = State()
    receipt = State()

class ProBroadcastState(StatesGroup):
    target_mode = State()
    target_uid = State()
    wait_content = State()
    ask_btn = State()
    btn_text = State()
    btn_url = State()
    ask_pin = State()

class AdminSearchState(StatesGroup):
    search_panel = State()
    panel_vol_delta = State()
    panel_new_pass = State()
    search_user = State()
    user_bal_delta = State()
    card_num = State()
    card_holder = State()
    support_id = State()
    ref_bonus = State()
    join_channel = State()
    log_channel = State()
    edit_txt_val = State()
    edit_btn_val = State()
    add_admin = State()
    del_admin = State()
    broadcast_msg = State()
    direct_uid = State()
    direct_msg = State()
    test_hours = State()
    test_vol = State()

def fmt_val(val, unit=""):
    return "نامحدود ♾" if int(val) == 0 else f"{val} {unit}".strip()

async def _ensure_categories_migrated():
    cfg = config.get_cfg()
    c_vol = cfg.get("CAT_VOL_NAME", "📊 پنل‌های حجمی")
    c_unl = cfg.get("CAT_UNL_NAME", "♾ پنل‌های نامحدود یوزری")
    async with aiosqlite.connect(DB_NAME) as db:
        await db.execute("CREATE TABLE IF NOT EXISTS categories (id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT, cat_type TEXT DEFAULT 'custom')")
        for col_sql in [
            "ALTER TABLE panels ADD COLUMN test_enabled INTEGER DEFAULT 0",
            "ALTER TABLE panels ADD COLUMN test_hours INTEGER DEFAULT 24",
            "ALTER TABLE panels ADD COLUMN test_volume_gb INTEGER DEFAULT 1",
            "ALTER TABLE plans ADD COLUMN category_id INTEGER DEFAULT 0",
        ]:
            try:
                await db.execute(col_sql)
            except Exception:
                pass
        cnt = (await (await db.execute("SELECT COUNT(*) FROM categories")).fetchone())[0]
        if cnt == 0:
            cur1 = await db.execute("INSERT INTO categories (name, cat_type) VALUES (?, 'vol')", (c_vol,))
            vol_id = cur1.lastrowid
            cur2 = await db.execute("INSERT INTO categories (name, cat_type) VALUES (?, 'unl')", (c_unl,))
            unl_id = cur2.lastrowid
            await db.execute("UPDATE plans SET category_id = ? WHERE volume_gb > 0 AND COALESCE(category_id, 0) = 0", (vol_id,))
            await db.execute("UPDATE plans SET category_id = ? WHERE volume_gb = 0 AND COALESCE(category_id, 0) = 0", (unl_id,))
        await db.commit()

async def send_log(text):
    cfg = config.get_cfg()
    log_ch = str(cfg.get("LOG_CHANNEL_ID", "")).strip()
    if log_ch:
        try:
            await bot.send_message(log_ch, text)
        except Exception:
            pass

async def check_sub(user_id):
    cfg = config.get_cfg()
    ch = str(cfg.get("CHANNEL_ID", "")).strip()
    if not ch or user_id in cfg["ADMINS"]:
        return True
    try:
        member = await bot.get_chat_member(ch, user_id)
        return member.status in ("member", "administrator", "creator")
    except Exception:
        return True

async def is_user_banned(user_id):
    if user_id in config.get_cfg()["ADMINS"]:
        return False
    async with aiosqlite.connect(DB_NAME) as db:
        row = await (await db.execute("SELECT is_banned FROM users WHERE user_id = ?", (user_id,))).fetchone()
    return bool(row and row[0] == 1)


ALL_MENU_BTNS = [
    ("BTN_BUY", "🛍 خرید پنل نمایندگی"),
    ("BTN_MANAGE", "📊 مدیریت پنل"),
    ("BTN_CHARGE", "💸 شارژ حساب"),
    ("BTN_TARIFF", "💰 تعرفه ها"),
    ("BTN_SUPPORT", "☎️ پشتیبانی"),
    ("BTN_PROFILE", "👤 حساب کاربری"),
    ("BTN_HELP", "🧩 راهنما"),
    ("BTN_REF", "👥 زیرمجموعه‌گیری"),
    ("BTN_TEST", "🧪 دریافت پنل تست"),
]

def get_btn_modes():
    cfg = config.get_cfg()
    modes = dict(cfg.get("BTN_DISPLAY_MODES", {}))
    for k, _ in ALL_MENU_BTNS:
        if k not in modes:
            modes[k] = "reply"
    return modes

def set_single_btn_mode(bkey, mode_val):
    cfg = config.get_cfg()
    modes = dict(cfg.get("BTN_DISPLAY_MODES", {}))
    modes[bkey] = "inline" if mode_val == "inline" else "reply"
    cfg["BTN_DISPLAY_MODES"] = modes
    config.save_cfg(cfg)

def get_active_btn_label(bkey):
    cfg = config.get_cfg()
    defaults = dict(ALL_MENU_BTNS)
    return cfg.get(bkey, defaults.get(bkey, bkey))

def main_menu(user_id):
    cfg = config.get_cfg()
    modes = get_btn_modes()
    pairs = [
        ("BTN_BUY", "خرید پنل نمایندگی 🛍", "BTN_MANAGE", "مدیریت پنل 🖥️"),
        ("BTN_CHARGE", "شارژ حساب 💳", "BTN_TARIFF", "تعرفه ها 📊"),
        ("BTN_SUPPORT", "پشتیبانی 💬", "BTN_PROFILE", "حساب کاربری 👤"),
        ("BTN_HELP", "راهنما ❓", "BTN_REF", "زیرمجموعه‌گیری 👥")
    ]
    kb = []
    for k1, d1, k2, d2 in pairs:
        row = []
        if modes.get(k1, "reply") == "reply":
            row.append(_mk_rbtn(cfg, k1, cfg.get(k1, d1)))
        if modes.get(k2, "reply") == "reply":
            row.append(_mk_rbtn(cfg, k2, cfg.get(k2, d2)))
        if row:
            kb.append(row)
    if modes.get("BTN_TEST", "reply") == "reply":
        kb.append([_mk_rbtn(cfg, "BTN_TEST", cfg.get("BTN_TEST", "دریافت پنل تست 🎁"))])
    if user_id in cfg["ADMINS"]:
        kb.append([KeyboardButton(text="⚙️ مدیریت ربات")])
    return ReplyKeyboardMarkup(keyboard=kb, resize_keyboard=True, is_persistent=True)

def main_inline_menu():
    cfg = config.get_cfg()
    modes = get_btn_modes()
    rows = []
    cur_row = []
    for bkey, default_lbl in ALL_MENU_BTNS:
        if modes.get(bkey, "reply") == "inline":
            cur_row.append(_mk_ibtn(cfg, bkey, cfg.get(bkey, default_lbl), f"m_inl_{bkey}"))
            if len(cur_row) == 2:
                rows.append(cur_row)
                cur_row = []
    if cur_row:
        rows.append(cur_row)
    return InlineKeyboardMarkup(inline_keyboard=rows) if rows else None
def admin_reply_menu():
    kb = [
        [KeyboardButton(text="🛡 تنظیمات سیستم"), KeyboardButton(text="🔎 جستجو کاربر")],
        [KeyboardButton(text="🔍 جستجو پنل"), KeyboardButton(text="🛒 بخش فروشگاه"), KeyboardButton(text="📊 آمار")],
        [KeyboardButton(text="👥 تنظیمات زیرمجموعه‌گیری")],
        [KeyboardButton(text="🧪 تنظیمات تست"), KeyboardButton(text="💳 تنظیمات مالی")],
        [KeyboardButton(text="⚙️ تنظیمات دکمه‌ها")],
        [KeyboardButton(text="📢 تنظیمات کانال"), KeyboardButton(text="📜 تنظیمات متن")],
        [KeyboardButton(text="📚 بخش راهنما"), KeyboardButton(text="📨 ارسال پیام")],
        [KeyboardButton(text="👮‍♂️ بخش ادمین‌ها")],
        [KeyboardButton(text="🔄 آپدیت ربات")],
        [KeyboardButton(text="🏠 بازگشت به منوی اصلی")]
    ]
    return ReplyKeyboardMarkup(keyboard=kb, resize_keyboard=True)

def get_admin_shop_kb():
    return InlineKeyboardMarkup(inline_keyboard=[
        [InlineKeyboardButton(text="🖥 پنل‌ها", callback_data="shop_panels")],
        [InlineKeyboardButton(text="🗂 دسته‌ها", callback_data="adm_categories_list"),
         InlineKeyboardButton(text="➕ افزودن دسته", callback_data="adm_category_add")],
        [InlineKeyboardButton(text="🔋 تنظیمات خرید حجم اضافه (گیگی)", callback_data="shop_extra_gb_cfg")],
        [InlineKeyboardButton(text="🎁 کدهای تخفیف من", callback_data="shop_discounts")]
    ])

async def get_synced_user_orders(user_id: int):
    async with aiosqlite.connect(DB_NAME) as db:
        orders = await (await db.execute(
            "SELECT id, panel_id, admin_username FROM orders WHERE user_id = ? AND admin_username != '' AND is_expired = 0",
            (user_id,)
        )).fetchall()
        panels = {
            r[0]: r for r in await (await db.execute("SELECT id, url, username, password FROM panels")).fetchall()
        }
        valid_orders = []
        deleted_ids = []
        for oid, pid, uname in orders:
            p_info = panels.get(pid)
            if not p_info:
                continue
            ok, info = await get_reseller_info(p_info[1], p_info[2], p_info[3], uname)
            if not ok:
                if "NOT_FOUND_IN_PANEL" in str(info):
                    deleted_ids.append(oid)
                else:
                    valid_orders.append((oid, uname))
                continue
            valid_orders.append((oid, uname))
        for did in deleted_ids:
            await db.execute("DELETE FROM orders WHERE id = ?", (did,))
        if deleted_ids:
            await db.commit()
    return valid_orders

async def build_smart_panel_card(oid: int, user_id: int):
    async with aiosqlite.connect(DB_NAME) as db:
        o = await (await db.execute(
            "SELECT id, panel_id, admin_username, admin_password, created_at FROM orders WHERE id = ? AND user_id = ?",
            (oid, user_id),
        )).fetchone()
        if not o:
            return None, None
        panel = await (await db.execute("SELECT url, username, password FROM panels WHERE id = ?", (o[1],))).fetchone()

    uname = o[2] or "-"
    upass = o[3] or "-"
    cdate = str(o[4] or "-")
    if " " in cdate:
        cdate = cdate.split(" ")[0]
    p_url = str(panel[0] or "").strip() if panel else ""

    tot_gb, used_gb, pct, is_dis = 0.0, 0.0, 0, False
    if panel and uname != "-":
        ok, info = await get_reseller_info(panel[0], panel[1], panel[2], uname)
        if ok and isinstance(info, dict):
            tot_gb = float(info.get("total_gb", 0) or 0)
            used_gb = float(info.get("used_gb", 0) or 0)
            pct = min(100, int((used_gb / tot_gb) * 100)) if tot_gb > 0 else 0
            is_dis = bool(info.get("is_disabled", False))

    rem_gb = max(0.0, tot_gb - used_gb)
    filled = max(0, min(10, round(pct / 10)))
    bar = "█" * filled + "░" * (10 - filled)
    now_time = datetime.now().strftime("%H:%M:%S")
    st_txt = "🔴 خاموش" if is_dis else "🟢 فعال"

    txt = (
        f"📊 <b>مشخصات پنل شما:</b>\n\n"
        f"👤 نام کاربری: <code>{uname}</code>\n"
        f"🔑 رمز عبور: <code>{upass}</code>\n"
        f"📅 تاریخ ساخت: <code>{cdate}</code>\n\n"
        f"📦 حجم کل: <b>{tot_gb:.2f} GB</b>\n"
        f"⏳ مصرف شده: <b>{used_gb:.2f} GB</b>\n"
        f"📉 باقیمانده: <b>{rem_gb:.2f} GB</b>\n\n"
        f"📊 نمودار مصرفی: <code>{bar}</code> <b>%{pct}</b>\n\n"
        f"📡 وضعیت: <b>{st_txt}</b>\n"
        f"🕒 آخرین بروزرسانی: <code>{now_time}</code>"
    )
    kb_rows = []
    if p_url.startswith("http"):
        kb_rows.append([InlineKeyboardButton(text="🖥 ورود به پنل", url=p_url)])
    kb_rows.extend([
        [InlineKeyboardButton(text="🔴 خاموش", callback_data=f"tog_ord_{oid}_1"),
         InlineKeyboardButton(text="🟢 روشن", callback_data=f"tog_ord_{oid}_0")],
        [InlineKeyboardButton(text="🔄 بروزرسانی", callback_data=f"view_ord_{oid}")],
        [InlineKeyboardButton(text="➕ خرید حجم", callback_data=f"buy_xvol_{oid}"),
         InlineKeyboardButton(text="⚙️ تغییر پسورد", callback_data=f"chpass_ord_{oid}")],
        [InlineKeyboardButton(text="📥 انتقال مالکیت", callback_data=f"tr_ord_{oid}"),
         InlineKeyboardButton(text="🗑 حذف پنل", callback_data=f"del_ord_ask_{oid}")],
        [InlineKeyboardButton(text="🔙 بازگشت به لیست", callback_data="back_orders_list")]
    ])
    return txt, InlineKeyboardMarkup(inline_keyboard=kb_rows)

# ================= START & NAVIGATION =================



# --- GITHUB_AUTO_UPDATE ---
import os, re, hashlib, asyncio, subprocess

BOT_VERSION = "1.0.0"
_GH_URL_FILE = "/root/panel_shop_bot/.gh_url"
_VER_FILE = "/root/panel_shop_bot/.gh_ver_hash"
_NOTIFIED_HASH = set()

def _get_gh_url():
    if os.path.exists(_GH_URL_FILE):
        u = open(_GH_URL_FILE, "r", encoding="utf-8").read().strip()
        if u:
            return u
    return "https://raw.githubusercontent.com/mamad-panel/panel-shop-bot/main/install.sh"

def _get_local_gh_hash():
    if os.path.exists(_VER_FILE):
        h = open(_VER_FILE, "r", encoding="utf-8").read().strip()
        if h:
            return h
    if os.path.exists("/root/gh_sync/install.sh"):
        raw = open("/root/gh_sync/install.sh", "rb").read()
        h = hashlib.sha256(raw).hexdigest()[:12]
        with open(_VER_FILE, "w", encoding="utf-8") as f:
            f.write(h)
        return h
    return "local"

def _extract_remote_ver(txt: str, fallback_hash: str):
    m = re.search(r'BOT_VERSION\s*=\s*["\']([^"\']+)["\']', txt)
    if m:
        return f"v{m.group(1)} ({fallback_hash})"
    return f"v{BOT_VERSION} ({fallback_hash})"

async def _fetch_remote_install_sh():
    import aiohttp
    url = _get_gh_url()
    timeout = aiohttp.ClientTimeout(total=3)
    try:
        async with aiohttp.ClientSession(timeout=timeout) as sess:
            async with sess.get(url) as resp:
                if resp.status == 200:
                    txt = await resp.text()
                    h = hashlib.sha256(txt.encode("utf-8")).hexdigest()[:12]
                    ver_lbl = _extract_remote_ver(txt, h)
                    return txt, h, ver_lbl, None
                return None, None, None, f"خطای HTTP {resp.status} از سرور مرکزی"
    except Exception as e:
        return None, None, None, f"عدم اتصال به گیتهاب ({type(e).__name__})"

async def _perform_github_update():
    txt, h, ver_lbl, err = await _fetch_remote_install_sh()
    if not txt or "EOF_BOT" not in txt:
        return False, f"❌ دریافت فایل آپدیت ناموفق بود: {err or 'فرمت فایل install.sh معتبر نیست'}"
    os.makedirs("/root/gh_sync", exist_ok=True)
    with open("/root/gh_sync/install.sh", "w", encoding="utf-8") as f:
        f.write(txt)
    os.chmod("/root/gh_sync/install.sh", 0o755)

    for marker, fname in [("EOF_DATABASE", "database.py"), ("EOF_PANEL_API", "panel_api.py"), ("EOF_BOT", "bot.py")]:
        m = re.search(rf'cat << "{marker}" > {re.escape(fname)}\n(.*?)\n{marker}', txt, flags=re.DOTALL)
        if m:
            with open(f"/root/panel_shop_bot/{fname}", "w", encoding="utf-8") as f:
                f.write(m.group(1).strip() + "\n")

    with open(_VER_FILE, "w", encoding="utf-8") as f:
        f.write(h)
    return True, ver_lbl

async def _get_admin_version_banner():
    local_h = _get_local_gh_hash()
    local_ver = f"v{BOT_VERSION} ({local_h})"
    txt, remote_h, remote_ver, err = await _fetch_remote_install_sh()
    if err or not remote_h:
        return (
            f"📌 <b>نسخه فعلی ربات:</b> <code>{local_ver}</code>\n"
            f"🌐 <b>وضعیت سرور آپدیت:</b> ⚠️ در حال حاضر در دسترس نیست",
            False,
            local_ver,
            None
        )
    if local_h == remote_h:
        return (
            f"📌 <b>نسخه فعلی ربات:</b> <code>{local_ver}</code>\n"
            f"✅ <b>وضعیت:</b> ربات روی آخرین نسخه است.",
            False,
            local_ver,
            remote_ver
        )
    return (
        f"📌 <b>نسخه فعلی ربات:</b> <code>{local_ver}</code>\n"
        f"🆕 <b>نسخه جدید منتشر شده:</b> <code>{remote_ver}</code>\n"
        f"🚨 <b>هشدار: آپدیت جدید موجود است! لطفاً ربات را آپدیت کنید.</b>",
        True,
        local_ver,
        remote_ver
    )

@dp.message(F.text.contains("مدیریت ربات"))
async def admin_panel_with_ver(message: Message):
    cfg = config.get_cfg()
    if message.from_user.id not in cfg["ADMINS"]:
        return
    local_h = _get_local_gh_hash()
    local_ver = f"v{BOT_VERSION} ({local_h})"
    rem_cache = globals().get("_CACHED_REMOTE_VER")
    if rem_cache and rem_cache != local_ver:
        status_line = f"🆕 <b>نسخه جدید منتشر شده:</b> <code>{rem_cache}</code>\n🚨 <b>هشدار: آپدیت جدید موجود است!</b>"
    else:
        status_line = "✅ <b>وضعیت:</b> ربات روی آخرین نسخه ثبت‌شده است."

    txt = (
        f"🏛 <b>پنل مدیریت ربات فروش نمایندگی شما</b>\n"
        f"━━━━━━━━━━━━━━━━━━━━\n"
        f"📌 <b>نسخه فعلی ربات:</b> <code>{local_ver}</code>\n"
        f"{status_line}\n"
        f"━━━━━━━━━━━━━━━━━━━━\n"
        f"👇 از دکمه‌های زیر بخش مورد نظر را انتخاب کنید:"
    )
    await message.answer(txt, reply_markup=admin_reply_menu(), parse_mode="HTML")

@dp.message(F.text == "🔄 آپدیت ربات")
async def check_bot_update_btn(message: Message):
    cfg = config.get_cfg()
    if message.from_user.id not in cfg["ADMINS"]:
        return
    banner, has_update, local_ver, remote_ver = await _get_admin_version_banner()
    if has_update:
        rows = [[InlineKeyboardButton(text="⬇️ نصب و آپدیت به نسخه جدید", callback_data="do_gh_update_now")]]
    else:
        rows = [[InlineKeyboardButton(text="🔄 بررسی مجدد و همگام‌سازی", callback_data="do_gh_update_now")]]

    txt = (
        f"🛠 <b>وضعیت نسخه و به‌روزرسانی ربات</b>\n"
        f"━━━━━━━━━━━━━━━━━━━━\n"
        f"{banner}"
    )
    await message.answer(txt, reply_markup=InlineKeyboardMarkup(inline_keyboard=rows), parse_mode="HTML")

@dp.callback_query(F.data == "do_gh_update_now")
async def execute_gh_update_cb(call: CallbackQuery):
    cfg = config.get_cfg()
    if call.from_user.id not in cfg["ADMINS"]:
        await call.answer("دسترسی ندارید", show_alert=True)
        return
    await call.answer("در حال دریافت آپدیت...")
    await call.message.edit_text("⏳ در حال دریافت فایل‌ها از سرور مرکزی و به‌روزرسانی ربات...")
    ok, info = await _perform_github_update()
    if not ok:
        await call.message.edit_text(info)
        return
    await call.message.edit_text(
        f"✅ <b>آپدیت با موفقیت انجام شد!</b>\n🆔 نسخه جدید: <code>{info}</code>\n🔄 ربات تا ۳ ثانیه دیگر مجدداً راه‌اندازی می‌شود...",
        parse_mode="HTML"
    )
    subprocess.Popen(["bash", "-c", "sleep 2 && systemctl restart panel_shop_bot"])

async def _github_update_watcher(bot_inst):
    await asyncio.sleep(10)
    while True:
        try:
            txt, remote_h, remote_ver, err = await _fetch_remote_install_sh()
            local_h = _get_local_gh_hash()
            if not err and remote_ver:
                globals()['_CACHED_REMOTE_VER'] = remote_ver
            if not err and remote_h and local_h and remote_h != local_h and remote_h not in _NOTIFIED_HASH:
                _NOTIFIED_HASH.add(remote_h)
                cfg = config.get_cfg()
                kb = InlineKeyboardMarkup(inline_keyboard=[
                    [InlineKeyboardButton(text="⬇️ آپدیت کن", callback_data="do_gh_update_now")]
                ])
                msg_txt = (
                    f"🚨 <b>هشدار آپدیت جدید ربات!</b>\n\n"
                    f"📌 نسخه فعلی ربات: <code>v{BOT_VERSION} ({local_h})</code>\n"
                    f"🆕 نسخه جدید گیتهاب: <code>{remote_ver}</code>\n\n"
                    f"👇 برای به‌روزرسانی سریع روی دکمه زیر بزنید:"
                )
                for adm in cfg.get("ADMINS", []):
                    try:
                        await bot_inst.send_message(adm, msg_txt, reply_markup=kb, parse_mode="HTML")
                    except Exception:
                        pass
        except Exception:
            pass
        await asyncio.sleep(600)
# --- END_GITHUB_AUTO_UPDATE ---

@dp.message(CommandStart())
async def cmd_start(message: Message, command: CommandObject, state: FSMContext):
    await state.clear()
    NAV_STACK[message.from_user.id] = ["main"]
    user = message.from_user
    if await is_user_banned(user.id):
        await message.answer("⛔ حساب کاربری شما توسط مدیریت مسدود شده است.")
        return
    cfg = config.get_cfg()
    is_new = False
    inviter_id = 0

    if command.args and command.args.isdigit():
        pot_inv = int(command.args)
        if pot_inv != user.id:
            inviter_id = pot_inv

    async with aiosqlite.connect(DB_NAME) as db:
        exists = await (await db.execute("SELECT user_id FROM users WHERE user_id = ?", (user.id,))).fetchone()
        if not exists:
            is_new = True
            await db.execute("INSERT INTO users (user_id, username, full_name, invited_by) VALUES (?, ?, ?, ?)", (user.id, user.username or "", user.full_name, inviter_id))
            if inviter_id > 0 and cfg.get("REF_BONUS", 0) > 0:
                await db.execute("UPDATE users SET balance = balance + ? WHERE user_id = ?", (cfg["REF_BONUS"], inviter_id))
                try:
                    await bot.send_message(inviter_id, f"🎉 یک کاربر جدید با لینک دعوت شما وارد ربات شد و مبلغ <b>{cfg['REF_BONUS']:,} تومان</b> به کیف پول شما اضافه شد!")
                except Exception:
                    pass
            await db.commit()

    if is_new:
        uname_str = f"@{user.username}" if user.username else "@ندارد"
        notif = (
            f"🎉 یک مشتری جدید وارد ربات شما شد\n\n"
            f"👀 نام: {user.full_name}\n"
            f"🆔 نام کاربری: {uname_str}\n"
            f"🔑 آیدی عددی: <code>{user.id}</code>"
        )
        for adm in cfg["ADMINS"]:
            try:
                await bot.send_message(adm, notif)
            except Exception:
                pass
        await send_log(notif)

    if not await check_sub(user.id):
        ch = cfg["CHANNEL_ID"]
        kb = InlineKeyboardMarkup(inline_keyboard=[
            [InlineKeyboardButton(text="📢 عضویت در کانال", url=f"https://t.me/{ch.lstrip('@')}")],
            [InlineKeyboardButton(text="✅ عضو شدم", callback_data="check_join")]
        ])
        await message.answer("⚠️ برای استفاده از ربات ابتدا در کانال ما عضو شوید:", reply_markup=kb)
        return

    if cfg.get("AUTH_PHONE_REQUIRED") and user.id not in cfg["ADMINS"]:
        async with aiosqlite.connect(DB_NAME) as db:
            ph = (await (await db.execute("SELECT phone FROM users WHERE user_id = ?", (user.id,))).fetchone())[0]
        if not ph:
            kb_ph = ReplyKeyboardMarkup(keyboard=[[KeyboardButton(text="📱 ارسال شماره تماس و احراز هویت", request_contact=True)]], resize_keyboard=True)
            await message.answer("🔐 برای استفاده از امکانات ربات، لطفاً روی دکمه زیر بزنید و شماره تماس خود را تایید کنید:", reply_markup=kb_ph)
            return

    welcome = cfg.get("START_TEXT", "سلام {name} عزیز 👋").replace("{name}", user.first_name)
    await message.answer(welcome, reply_markup=main_menu(user.id))
    inl_kb = main_inline_menu()
    if inl_kb:
        await message.answer("✨ <b>دسترسی سریع (دکمه‌های شیشه‌ای):</b>", reply_markup=inl_kb)

@dp.message(F.contact)
async def handle_contact_auth(message: Message):
    if message.contact.user_id != message.from_user.id:
        await message.answer("❌ لطفاً شماره تماس خودتان را ارسال کنید.")
        return
    async with aiosqlite.connect(DB_NAME) as db:
        await db.execute("UPDATE users SET phone = ? WHERE user_id = ?", (message.contact.phone_number, message.from_user.id))
        await db.commit()
    NAV_STACK[message.from_user.id] = ["main"]
    await message.answer("✅ احراز هویت شما با موفقیت انجام شد!", reply_markup=main_menu(message.from_user.id))

@dp.callback_query(F.data == "check_join")
async def recheck_join(call: CallbackQuery):
    if await check_sub(call.from_user.id):
        await call.message.delete()
        cfg = config.get_cfg()
        NAV_STACK[call.from_user.id] = ["main"]
        welcome = cfg.get("START_TEXT", "سلام {name} عزیز 👋").replace("{name}", call.from_user.first_name)
        await call.message.answer(welcome, reply_markup=main_menu(call.from_user.id))
    else:
        await call.answer("❌ هنوز در کانال عضو نشده‌اید!", show_alert=True)

@dp.message(F.text.in_({"🔙 بازگشت به منوی قبل", "🏠 بازگشت به منوی اصلی", "🔙 بازگشت به منوی اصلی", "🔙 بازگشت به مدیریت ربات"}))
async def back_menus(message: Message, state: FSMContext):
    await state.clear()
    uid = message.from_user.id
    cfg = config.get_cfg()
    txt = message.text

    if txt in ("🏠 بازگشت به منوی اصلی", "🔙 بازگشت به منوی اصلی"):
        NAV_STACK[uid] = ["main"]
        welcome = cfg.get("START_TEXT", "سلام {name} عزیز 👋").replace("{name}", message.from_user.first_name)
        await message.answer(welcome, reply_markup=main_menu(uid))
        return

    if txt == "🔙 بازگشت به مدیریت ربات" and uid in cfg["ADMINS"]:
        NAV_STACK[uid] = ["main", "admin_home"]
        await message.answer("🏛 <b>پنل مدیریت ربات فروش نمایندگی شما</b>\n\nاز دکمه‌های زیر بخش موردنظر را انتخاب کنید 👇", reply_markup=admin_reply_menu())
        return

    if txt == "🔙 بازگشت به مدیریت ربات" and uid in cfg["ADMINS"]:
        NAV_STACK[uid] = ["main", "admin_home"]
        await message.answer("🏛 <b>پنل مدیریت ربات فروش نمایندگی شما</b>\n\nاز دکمه‌های زیر بخش موردنظر را انتخاب کنید 👇", reply_markup=admin_reply_menu())
        return

    st = NAV_STACK.get(uid, ["main"])
    if len(st) > 1:
        st.pop()
    prev = st[-1] if st else "main"

    if prev == "admin_home" and uid in cfg["ADMINS"]:
        await message.answer("🏛 <b>پنل مدیریت ربات فروش نمایندگی شما</b>\n\nاز دکمه‌های زیر بخش موردنظر را انتخاب کنید 👇", reply_markup=admin_reply_menu())
    else:
        NAV_STACK[uid] = ["main"]
        welcome = cfg.get("START_TEXT", "سلام {name} عزیز 👋").replace("{name}", message.from_user.first_name)
        await message.answer(welcome, reply_markup=main_menu(uid))

# ================= ADMIN PANEL & PRO SHOP =================
@dp.message(F.text == "⚙️ مدیریت ربات")
async def open_admin_panel(message: Message, state: FSMContext):
    if message.from_user.id not in config.get_cfg()["ADMINS"]: return
    await state.clear()
    push_nav(message.from_user.id, "admin_home")
    await message.answer("🏛 <b>پنل مدیریت ربات فروش نمایندگی شما</b>\n\nاز دکمه‌های زیر بخش موردنظر را انتخاب کنید 👇", reply_markup=admin_reply_menu())

@dp.message(F.text == "🛒 بخش فروشگاه")
async def shop_section_menu(message: Message, state: FSMContext):
    if message.from_user.id not in config.get_cfg()["ADMINS"]: return
    await state.clear()
    await _ensure_categories_migrated()
    push_nav(message.from_user.id, "admin_sub")
    await message.answer("🛒 <b>بخش فروشگاه</b>", reply_markup=nav_reply_menu())
    await message.answer("دسته‌بندی محصولات یا تنظیمات مورد نظر را انتخاب کنید:", reply_markup=get_admin_shop_kb())

@dp.callback_query(F.data == "back_shop_hub")
async def back_to_shop_hub(call: CallbackQuery, state: FSMContext):
    await state.clear()
    await call.answer()
    await call.message.edit_text("🛒 <b>بخش فروشگاه</b>\nدسته‌بندی محصولات یا تنظیمات مورد نظر را انتخاب کنید:", reply_markup=get_admin_shop_kb())

# --- PRO PANELS MANAGEMENT ---
@dp.callback_query(F.data == "shop_panels")
async def shop_panels_hub(call: CallbackQuery, state: FSMContext):
    await state.clear()
    await call.answer()
    async with aiosqlite.connect(DB_NAME) as db:
        rows = await (await db.execute("SELECT id, name, panel_type, COALESCE(test_enabled, 0) FROM panels ORDER BY id ASC")).fetchall()
    kb_rows = []
    for r in rows:
        t_icon = "🧪" if r[3] == 1 else ""
        kb_rows.append([InlineKeyboardButton(text=f"🖥 {r[1]} ({r[2]}) {t_icon}".strip(), callback_data=f"pnl_card_{r[0]}")])
    kb_rows.append([InlineKeyboardButton(text="➕ افزودن پنل جدید", callback_data="admin_add_panel")])
    if rows:
        kb_rows.append([InlineKeyboardButton(text="📡 تست پینگ همه پنل‌ها", callback_data="pnl_ping_all")])
    kb_rows.append([InlineKeyboardButton(text="🔙 بازگشت به فروشگاه", callback_data="back_shop_hub")])
    txt = (
        f"🖥 <b>مدیریت پنل‌ها ({len(rows)} سرور)</b>\n\n"
        f"روی هر پنل کلیک کنید تا وارد صفحه مدیریت اختصاصی آن (پینگ API، ویرایش مشخصات، روشن/خاموش کردن تست یا حذف) شوید:"
        if rows else
        "🖥 <b>مدیریت پنل‌ها</b>\n\nهنوز هیچ پنلی ثبت نشده است! برای اتصال اولین سرور روی «➕ افزودن پنل جدید» بزنید:"
    )
    await call.message.edit_text(txt, reply_markup=InlineKeyboardMarkup(inline_keyboard=kb_rows))

@dp.callback_query(F.data == "pnl_ping_all")
async def ping_all_panels_cb(call: CallbackQuery):
    async with aiosqlite.connect(DB_NAME) as db:
        rows = await (await db.execute("SELECT name, url, username, password FROM panels")).fetchall()
    if not rows:
        await call.answer("❌ پنلی وجود ندارد.", show_alert=True)
        return
    await call.answer("⏳ در حال بررسی پینگ همه پنل‌ها...")
    lines = ["📡 <b>گزارش وضعیت و پینگ پنل‌ها:</b>\n"]
    for name, url, u, p in rows:
        ok, msg = await ping_panel_connection(url, u, p)
        first_line = msg.splitlines()[0]
        second_line = msg.splitlines()[1] if len(msg.splitlines()) > 1 else ""
        lines.append(f"🖥 <b>{name}</b>: {first_line} {second_line}")
    kb = InlineKeyboardMarkup(inline_keyboard=[[InlineKeyboardButton(text="🔙 بازگشت به پنل‌ها", callback_data="shop_panels")]])
    await call.message.edit_text("\n".join(lines), reply_markup=kb)

@dp.callback_query(F.data.startswith("pnl_card_"))
async def open_single_panel_card(call: CallbackQuery, state: FSMContext = None):
    if state:
        await state.clear()
    pid = int(call.data.split("_")[2])
    cfg = config.get_cfg()
    def_h = int(cfg.get("TEST_HOURS", 24))
    def_v = int(cfg.get("TEST_VOLUME_GB", 1))
    async with aiosqlite.connect(DB_NAME) as db:
        pnl = await (await db.execute(
            "SELECT id, name, panel_type, url, username, password, COALESCE(test_enabled, 0), COALESCE(test_hours, ?), COALESCE(test_volume_gb, ?) FROM panels WHERE id = ?",
            (def_h, def_v, pid)
        )).fetchone()
        p_cnt = (await (await db.execute("SELECT COUNT(*) FROM plans WHERE panel_id = ?", (pid,))).fetchone())[0]
        o_cnt = (await (await db.execute("SELECT COUNT(*) FROM orders WHERE panel_id = ? AND is_expired = 0", (pid,))).fetchone())[0]
    if not pnl:
        await call.answer("❌ این پنل یافت نشد.", show_alert=True)
        return
    await call.answer()
    t_st = "✅ روشن" if pnl[6] == 1 else "🔴 خاموش"
    txt = (
        f"🖥 <b>مدیریت پنل: {pnl[1]}</b>\n"
        f"〰️〰️〰️〰️〰️〰️\n"
        f"⚙️ هسته پنل: <b>{pnl[2]}</b>\n"
        f"🌐 آدرس ورود: <code>{pnl[3]}</code>\n"
        f"👤 ادمین Sudo: <code>{pnl[4]}</code>\n"
        f"🔑 رمز Sudo: <code>{pnl[5]}</code>\n"
        f"〰️〰️〰️〰️〰️〰️\n"
        f"🧪 وضعیت تست این پنل: <b>{t_st}</b>\n"
        f"⏳ تایم تست این پنل: <b>{fmt_val(pnl[7], 'ساعت')}</b>\n"
        f"📊 حجم تست این پنل: <b>{fmt_val(pnl[8], 'گیگابایت')}</b>\n"
        f"📦 پلن‌های متصل: <b>{p_cnt}</b> | 👥 نمایندگان فعال: <b>{o_cnt}</b>"
    )
    kb = InlineKeyboardMarkup(inline_keyboard=[
        [InlineKeyboardButton(text="📡 تست پینگ و اتصال API", callback_data=f"pingpnl_{pid}")],
        [InlineKeyboardButton(text=f"🧪 تست این پنل: {t_st}", callback_data=f"togpaneltest_{pid}")],
        [InlineKeyboardButton(text=f"⏳ تایم تست ({pnl[7]} ساعت)", callback_data=f"pnledit_{pid}_test_hours"),
         InlineKeyboardButton(text=f"📊 حجم تست ({pnl[8]} گیگ)", callback_data=f"pnledit_{pid}_test_volume_gb")],
        [InlineKeyboardButton(text="✏️ تغییر نام", callback_data=f"pnledit_{pid}_name"),
         InlineKeyboardButton(text="🌐 تغییر آدرس", callback_data=f"pnledit_{pid}_url")],
        [InlineKeyboardButton(text="👤 تغییر یوزرنیم", callback_data=f"pnledit_{pid}_username"),
         InlineKeyboardButton(text="🔑 تغییر پسورد", callback_data=f"pnledit_{pid}_password")],
        [InlineKeyboardButton(text="🗑 حذف پنل", callback_data=f"delpanel_ask_{pid}")],
        [InlineKeyboardButton(text="🔙 بازگشت به لیست پنل‌ها", callback_data="shop_panels")]
    ])
    await call.message.edit_text(txt, reply_markup=kb)

@dp.callback_query(F.data.startswith("pingpnl_"))
async def ping_single_panel_cb(call: CallbackQuery):
    pid = int(call.data.split("_")[1])
    async with aiosqlite.connect(DB_NAME) as db:
        pnl = await (await db.execute("SELECT name, url, username, password FROM panels WHERE id = ?", (pid,))).fetchone()
    if not pnl:
        await call.answer("❌ پنل یافت نشد.", show_alert=True)
        return
    ok, msg = await ping_panel_connection(pnl[1], pnl[2], pnl[3])
    await call.answer(f"🖥 {pnl[0]}\n{msg}", show_alert=True)

@dp.callback_query(F.data.startswith("togpaneltest_"))
async def toggle_single_panel_test(call: CallbackQuery):
    pid = int(call.data.split("_")[1])
    async with aiosqlite.connect(DB_NAME) as db:
        row = await (await db.execute("SELECT COALESCE(test_enabled, 0) FROM panels WHERE id = ?", (pid,))).fetchone()
        if not row:
            await call.answer("❌ پنل یافت نشد.", show_alert=True)
            return
        new_val = 0 if row[0] == 1 else 1
        await db.execute("UPDATE panels SET test_enabled = ? WHERE id = ?", (new_val, pid))
        await db.commit()
    await call.answer("🧪 وضعیت تست این پنل تغییر کرد.")
    call.data = f"pnl_card_{pid}"
    await open_single_panel_card(call, None)

@dp.callback_query(F.data.startswith("pnledit_"))
async def ask_panel_field_edit(call: CallbackQuery, state: FSMContext):
    await call.answer()
    parts = call.data.split("_", 2)
    pid = int(parts[1])
    fld = parts[2]
    prompts = {
        "name": "نام جدید پنل را وارد کنید:",
        "url": "آدرس URL جدید پنل را به همراه <code>/dashboard</code> وارد کنید (مثال: <code>https://sub.domain.com/dashboard</code>):",
        "username": "نام کاربری Sudo جدید پنل را وارد کنید:",
        "password": "رمز عبور Sudo جدید پنل را وارد کنید:",
        "test_hours": "مدت زمان اشتراک تست برای این پنل را به <b>ساعت</b> (فقط عدد) وارد کنید (مثلاً <code>24</code>):",
        "test_volume_gb": "حجم اشتراک تست برای این پنل را به <b>گیگابایت</b> (فقط عدد) وارد کنید (مثلاً <code>1</code>):"
    }
    await state.update_data(edit_pid=pid, edit_fld=fld)
    kb = InlineKeyboardMarkup(inline_keyboard=[[InlineKeyboardButton(text="🔙 انصراف", callback_data=f"pnl_card_{pid}")]])
    await call.message.edit_text(f"✏️ {prompts.get(fld, 'مقدار جدید را وارد کنید:')}", reply_markup=kb)
    await state.set_state(EditPanelState.value)

@dp.message(EditPanelState.value)
async def save_panel_field_edit(message: Message, state: FSMContext):
    data = await state.get_data()
    pid = data["edit_pid"]
    fld = data["edit_fld"]
    val = (message.text or "").strip()
    if fld in ("test_hours", "test_volume_gb"):
        if not val.isdigit() or int(val) <= 0:
            await message.answer("❌ لطفاً فقط عدد معتبر بیشتر از صفر وارد کنید:")
            return
        val = int(val)
    elif fld == "url":
        val = val.rstrip("/")
    async with aiosqlite.connect(DB_NAME) as db:
        await db.execute(f"UPDATE panels SET {fld} = ? WHERE id = ?", (val, pid))
        await db.commit()
    await state.clear()
    kb = InlineKeyboardMarkup(inline_keyboard=[[InlineKeyboardButton(text="🖥 بازگشت به صفحه پنل", callback_data=f"pnl_card_{pid}")]])
    await message.answer("✅ مشخصات پنل با موفقیت بروزرسانی شد!", reply_markup=kb)

@dp.callback_query(F.data.startswith("delpanel_ask_"))
async def confirm_del_panel(call: CallbackQuery):
    await call.answer()
    pid = int(call.data.split("_")[2])
    kb = InlineKeyboardMarkup(inline_keyboard=[
        [InlineKeyboardButton(text="✅ بله، پنل حذف شود", callback_data=f"delpanel_yes_{pid}")],
        [InlineKeyboardButton(text="❌ انصراف", callback_data=f"pnl_card_{pid}")]
    ])
    await call.message.edit_text("⚠️ آیا از حذف این پنل مطمئن هستید؟", reply_markup=kb)

@dp.callback_query(F.data.startswith("delpanel_yes_"))
async def delete_panel_confirmed(call: CallbackQuery, state: FSMContext):
    pid = int(call.data.split("_")[2])
    async with aiosqlite.connect(DB_NAME) as db:
        await db.execute("DELETE FROM panels WHERE id = ?", (pid,))
        await db.commit()
    await call.answer("✅ پنل حذف شد.")
    await shop_panels_hub(call, state)

# --- ADD NEW PANEL WIZARD ---
@dp.callback_query(F.data == "admin_add_panel")
async def start_add_panel(call: CallbackQuery, state: FSMContext):
    await state.clear()
    await call.answer()
    kb = InlineKeyboardMarkup(inline_keyboard=[[InlineKeyboardButton(text="🔙 انصراف", callback_data="shop_panels")]])
    await call.message.edit_text("1️⃣ یک <b>نام دلخواه</b> برای این پنل وارد کنید (مثلاً: <code>مولتی لوکیشن</code> یا <code>فول تانل</code>):", reply_markup=kb)
    await state.set_state(AddPanelState.name)

@dp.message(AddPanelState.name)
async def panel_name_step(message: Message, state: FSMContext):
    await state.update_data(name=message.text.strip())
    kb = InlineKeyboardMarkup(inline_keyboard=[
        [InlineKeyboardButton(text="PasarGuard / Rebecca", callback_data="ptype_pasargad"),
         InlineKeyboardButton(text="Marzban (مرزبان)", callback_data="ptype_marzban")],
        [InlineKeyboardButton(text="3X-UI / Sanaei", callback_data="ptype_3xui"),
         InlineKeyboardButton(text="سایر پنل‌ها", callback_data="ptype_other")]
    ])
    await message.answer("2️⃣ نوع هسته پنل را انتخاب کنید:", reply_markup=kb)
    await state.set_state(AddPanelState.panel_type)

@dp.callback_query(F.data.startswith("ptype_"))
async def panel_type_step(call: CallbackQuery, state: FSMContext):
    await call.answer()
    await state.update_data(panel_type=call.data.split("_")[1])
    await call.message.edit_text("3️⃣ <b>آدرس کامل پنل (URL)</b> را به همراه <code>/dashboard</code> در انتهای آن ارسال کنید:\nمثال: <code>https://sub.domain.com/dashboard</code>")
    await state.set_state(AddPanelState.url)

@dp.message(AddPanelState.url)
async def panel_url_step(message: Message, state: FSMContext):
    await state.update_data(url=message.text.strip().rstrip("/"))
    await message.answer("4️⃣ <b>نام کاربری (Username)</b> ادمین کل (Sudo) پنل را وارد کنید:")
    await state.set_state(AddPanelState.username)

@dp.message(AddPanelState.username)
async def panel_user_step(message: Message, state: FSMContext):
    await state.update_data(username=message.text.strip())
    await message.answer("5️⃣ <b>رمز عبور (Password)</b> ادمین کل پنل را وارد کنید:")
    await state.set_state(AddPanelState.password)

@dp.message(AddPanelState.password)
async def panel_pass_step(message: Message, state: FSMContext):
    data = await state.get_data()
    pname, ptype, purl, puser, ppass = data["name"], data["panel_type"], data["url"], data["username"], message.text.strip()
    async with aiosqlite.connect(DB_NAME) as db:
        cur = await db.execute("INSERT INTO panels (name, panel_type, url, username, password, test_enabled) VALUES (?, ?, ?, ?, ?, 0)", (pname, ptype, purl, puser, ppass))
        new_pid = cur.lastrowid
        await db.commit()
    await state.clear()
    ok, ping_msg = await ping_panel_connection(purl, puser, ppass)
    kb = InlineKeyboardMarkup(inline_keyboard=[
        [InlineKeyboardButton(text="🖥 ورود به مدیریت این پنل", callback_data=f"pnl_card_{new_pid}")],
        [InlineKeyboardButton(text="📋 لیست همه پنل‌ها", callback_data="shop_panels")]
    ])
    await message.answer(
        f"✅ <b>پنل جدید با موفقیت ثبت شد!</b>\n"
        f"📌 نام: <b>{pname}</b>\n"
        f"🌐 آدرس: <code>{purl}</code>\n\n"
        f"{ping_msg}\n\n"
        f"💡 <b>توجه ادمین:</b> حتماً وارد بخش <b>«🖥 ورود به مدیریت این پنل»</b> شوید و تنظیمات اختصاصی آن (روشن/خاموش کردن اشتراک تست، تایم تست و حجم تست این سرور) را تنظیم کنید.",
        reply_markup=kb
    )

# --- DYNAMIC CATEGORIES & PRODUCTS ---
@dp.callback_query(F.data == "adm_categories_list")
async def _adm_categories_list(call: CallbackQuery):
    await _ensure_categories_migrated()
    async with aiosqlite.connect(DB_NAME) as db:
        cats = await (await db.execute("SELECT id, name FROM categories ORDER BY id ASC")).fetchall()
    await call.answer()
    kb_rows = [[InlineKeyboardButton(text=f"📁 {c[1]}", callback_data=f"adm_cat_open_{c[0]}")] for c in cats]
    kb_rows.append([InlineKeyboardButton(text="➕ افزودن دسته جدید", callback_data="adm_category_add")])
    kb_rows.append([InlineKeyboardButton(text="🔙 بازگشت به فروشگاه", callback_data="back_shop_hub")])
    await call.message.edit_text("🗂 <b>دسته‌های فروشگاه:</b>\nروی هر دسته کلیک کنید تا محصولات آن را مدیریت یا محصول جدید اضافه کنید:", reply_markup=InlineKeyboardMarkup(inline_keyboard=kb_rows))

@dp.callback_query(F.data == "adm_category_add")
async def _adm_category_add_ask(call: CallbackQuery, state: FSMContext):
    await call.answer()
    await call.message.edit_text(
        "➕ <b>افزودن دسته جدید</b>\n\nنام دسته جدید را همراه با ایموجی ارسال کنید (مثلاً: <code>⚡ پنل‌های گیمینگ</code> یا <code>🌍 مولتی لوکیشن</code>):",
        reply_markup=InlineKeyboardMarkup(inline_keyboard=[[InlineKeyboardButton(text="🔙 انصراف", callback_data="adm_categories_list")]])
    )
    await state.set_state(DynCategoryState.new_cat_name)

@dp.message(DynCategoryState.new_cat_name)
async def _adm_category_add_save(message: Message, state: FSMContext):
    cname = (message.text or "").strip()
    if len(cname) < 2:
        await message.answer("❌ نام دسته معتبر وارد کنید:")
        return
    await _ensure_categories_migrated()
    async with aiosqlite.connect(DB_NAME) as db:
        cur = await db.execute("INSERT INTO categories (name, cat_type) VALUES (?, 'custom')", (cname,))
        new_cid = cur.lastrowid
        await db.commit()
    await state.clear()
    kb = InlineKeyboardMarkup(inline_keyboard=[
        [InlineKeyboardButton(text=f"📁 ورود به دسته {cname}", callback_data=f"adm_cat_open_{new_cid}")],
        [InlineKeyboardButton(text="🗂 مشاهده همه دسته‌ها", callback_data="adm_categories_list")]
    ])
    await message.answer(f"✅ دسته <b>{cname}</b> با موفقیت ساخته شد و به لیست دسته‌ها اضافه گردید!", reply_markup=kb)

@dp.callback_query(F.data.startswith("adm_cat_open_"))
async def _adm_cat_open(call: CallbackQuery):
    cid = int(call.data.split("_")[3])
    async with aiosqlite.connect(DB_NAME) as db:
        cat = await (await db.execute("SELECT id, name, cat_type FROM categories WHERE id = ?", (cid,))).fetchone()
        p_cnt = (await (await db.execute("SELECT COUNT(*) FROM plans WHERE category_id = ?", (cid,))).fetchone())[0]
    if not cat:
        await call.answer("❌ این دسته یافت نشد.", show_alert=True)
        return
    await call.answer()
    kb_rows = [
        [InlineKeyboardButton(text="➕ اضافه کردن محصول", callback_data=f"cat_add_prod_{cid}")],
        [InlineKeyboardButton(text=f"📦 محصول‌ها ({p_cnt})", callback_data=f"cat_prods_list_{cid}")],
        [InlineKeyboardButton(text="✏️ تغییر نام دسته", callback_data=f"cat_rename_{cid}"),
         InlineKeyboardButton(text="🗑 حذف دسته", callback_data=f"cat_del_ask_{cid}")],
        [InlineKeyboardButton(text="🔙 بازگشت به دسته‌ها", callback_data="adm_categories_list")]
    ]
    await call.message.edit_text(
        f"📁 <b>مدیریت دسته: {cat[1]}</b>\n📦 تعداد محصولات ثبت‌شده: <b>{p_cnt}</b>\n\nگزینه مورد نظر را انتخاب کنید:",
        reply_markup=InlineKeyboardMarkup(inline_keyboard=kb_rows)
    )

@dp.callback_query(F.data.startswith("cat_rename_"))
async def _cat_rename_ask(call: CallbackQuery, state: FSMContext):
    await call.answer()
    cid = int(call.data.split("_")[2])
    await state.update_data(rename_cid=cid)
    await call.message.edit_text("✍️ نام جدید این دسته را همراه با ایموجی ارسال کنید:")
    await state.set_state(DynCategoryState.rename_cat_id)

@dp.message(DynCategoryState.rename_cat_id)
async def _cat_rename_save(message: Message, state: FSMContext):
    data = await state.get_data()
    cid = data["rename_cid"]
    new_name = (message.text or "").strip()
    async with aiosqlite.connect(DB_NAME) as db:
        cat = await (await db.execute("SELECT cat_type FROM categories WHERE id = ?", (cid,))).fetchone()
        await db.execute("UPDATE categories SET name = ? WHERE id = ?", (new_name, cid))
        await db.commit()
    if cat and cat[0] in ("vol", "unl"):
        cfg = config.get_cfg()
        cfg["CAT_VOL_NAME" if cat[0] == "vol" else "CAT_UNL_NAME"] = new_name
        config.save_cfg(cfg)
    await state.clear()
    kb = InlineKeyboardMarkup(inline_keyboard=[[InlineKeyboardButton(text="📁 بازگشت به دسته", callback_data=f"adm_cat_open_{cid}")]])
    await message.answer(f"✅ نام دسته به <b>{new_name}</b> تغییر یافت.", reply_markup=kb)

@dp.callback_query(F.data.startswith("cat_del_ask_"))
async def _cat_del_ask(call: CallbackQuery):
    await call.answer()
    cid = int(call.data.split("_")[3])
    kb = InlineKeyboardMarkup(inline_keyboard=[
        [InlineKeyboardButton(text="✅ بله، دسته و محصولاتش حذف شوند", callback_data=f"cat_del_yes_{cid}")],
        [InlineKeyboardButton(text="❌ انصراف", callback_data=f"adm_cat_open_{cid}")]
    ])
    await call.message.edit_text("⚠️ آیا از حذف این دسته و تمام محصولات داخل آن مطمئن هستید؟", reply_markup=kb)

@dp.callback_query(F.data.startswith("cat_del_yes_"))
async def _cat_del_yes(call: CallbackQuery):
    cid = int(call.data.split("_")[3])
    async with aiosqlite.connect(DB_NAME) as db:
        await db.execute("DELETE FROM plans WHERE category_id = ?", (cid,))
        await db.execute("DELETE FROM categories WHERE id = ?", (cid,))
        await db.commit()
    await call.answer("🗑 دسته حذف شد.")
    await _adm_categories_list(call)

@dp.callback_query(F.data.startswith("cat_add_prod_"))
async def _cat_add_prod_step1(call: CallbackQuery, state: FSMContext):
    cid = int(call.data.split("_")[3])
    async with aiosqlite.connect(DB_NAME) as db:
        panels = await (await db.execute("SELECT id, name FROM panels")).fetchall()
    if not panels:
        await call.answer("❌ ابتدا باید از بخش «🖥 پنل‌ها» حداقل یک پنل اضافه کنید!", show_alert=True)
        return
    await call.answer()
    await state.update_data(target_cid=cid)
    btns = [[InlineKeyboardButton(text=f"🖥 {p[1]}", callback_data=f"cprod_pnl_{p[0]}")] for p in panels]
    btns.append([InlineKeyboardButton(text="🔙 بازگشت", callback_data=f"adm_cat_open_{cid}")])
    await call.message.edit_text("1️⃣ این محصول به کدام پنل متصل شود؟", reply_markup=InlineKeyboardMarkup(inline_keyboard=btns))
    await state.set_state(DynCategoryState.add_prod_panel)

@dp.callback_query(F.data.startswith("cprod_pnl_"), DynCategoryState.add_prod_panel)
async def _cat_add_prod_step2(call: CallbackQuery, state: FSMContext):
    await call.answer()
    pid = int(call.data.split("_")[2])
    await state.update_data(target_pid=pid)
    await call.message.edit_text("2️⃣ <b>عنوان محصول</b> را وارد کنید (مثلاً: <code>۱۰۰ گیگ یک‌ماهه</code>):")
    await state.set_state(DynCategoryState.add_prod_title)

@dp.message(DynCategoryState.add_prod_title)
async def _cat_add_prod_step3(message: Message, state: FSMContext):
    await state.update_data(ptitle=message.text.strip())
    await message.answer("3️⃣ <b>قیمت محصول</b> را به تومان (فقط عدد) وارد کنید:")
    await state.set_state(DynCategoryState.add_prod_price)

@dp.message(DynCategoryState.add_prod_price)
async def _cat_add_prod_step4(message: Message, state: FSMContext):
    raw = (message.text or "").strip().replace(",", "").replace("٬", "")
    if not raw.isdigit():
        await message.answer("❌ فقط عدد وارد کنید:")
        return
    await state.update_data(pprice=int(raw))
    await message.answer("4️⃣ <b>تایم محصول (به روز)</b> را وارد کنید (<code>0</code> = نامحدود):")
    await state.set_state(DynCategoryState.add_prod_days)

@dp.message(DynCategoryState.add_prod_days)
async def _cat_add_prod_step5(message: Message, state: FSMContext):
    if not (message.text or "").strip().isdigit():
        await message.answer("❌ فقط عدد وارد کنید:")
        return
    await state.update_data(pdays=int(message.text.strip()))
    await message.answer("5️⃣ <b>حجم محصول (به گیگابایت)</b> را وارد کنید (<code>0</code> = نامحدود):")
    await state.set_state(DynCategoryState.add_prod_vol)

@dp.message(DynCategoryState.add_prod_vol)
async def _cat_add_prod_step6(message: Message, state: FSMContext):
    if not (message.text or "").strip().isdigit():
        await message.answer("❌ فقط عدد وارد کنید:")
        return
    await state.update_data(pvol=int(message.text.strip()))
    await message.answer("6️⃣ <b>محدودیت تعداد یوزر</b> را وارد کنید (<code>0</code> = نامحدود):")
    await state.set_state(DynCategoryState.add_prod_ulimit)

@dp.message(DynCategoryState.add_prod_ulimit)
async def _cat_add_prod_finish(message: Message, state: FSMContext):
    if not (message.text or "").strip().isdigit():
        await message.answer("❌ فقط عدد وارد کنید:")
        return
    data = await state.get_data()
    cid = data["target_cid"]
    ulim = int(message.text.strip())
    async with aiosqlite.connect(DB_NAME) as db:
        await db.execute(
            "INSERT INTO plans (panel_id, category_id, title, price, days, volume_gb, user_limit) VALUES (?, ?, ?, ?, ?, ?, ?)",
            (data["target_pid"], cid, data["ptitle"], data["pprice"], data["pdays"], data["pvol"], ulim)
        )
        await db.commit()
    await state.clear()
    kb = InlineKeyboardMarkup(inline_keyboard=[
        [InlineKeyboardButton(text="📦 مشاهده محصولات این دسته", callback_data=f"cat_prods_list_{cid}")],
        [InlineKeyboardButton(text="📁 بازگشت به دسته", callback_data=f"adm_cat_open_{cid}")]
    ])
    await message.answer(f"✅ محصول <b>{data['ptitle']}</b> با موفقیت به دسته اضافه شد!", reply_markup=kb)

@dp.callback_query(F.data.startswith("cat_prods_list_"))
async def _cat_prods_list(call: CallbackQuery):
    cid = int(call.data.split("_")[3])
    async with aiosqlite.connect(DB_NAME) as db:
        cat = await (await db.execute("SELECT name FROM categories WHERE id = ?", (cid,))).fetchone()
        prods = await (await db.execute("SELECT id, title, price FROM plans WHERE category_id = ?", (cid,))).fetchall()
    if not prods:
        await call.answer("هنوز محصولی در این دسته ثبت نشده است!", show_alert=True)
        return
    await call.answer()
    cname = cat[0] if cat else "دسته"
    btns = [[InlineKeyboardButton(text=f"📦 {p[1]} | {p[2]:,} ت", callback_data=f"adm_prod_edit_{p[0]}")] for p in prods]
    btns.append([InlineKeyboardButton(text="➕ اضافه کردن محصول", callback_data=f"cat_add_prod_{cid}")])
    btns.append([InlineKeyboardButton(text="🔙 بازگشت به دسته", callback_data=f"adm_cat_open_{cid}")])
    await call.message.edit_text(
        f"📦 <b>محصولات دسته {cname}:</b>\nبرای تغییر مشخصات یا حذف هر محصول، روی آن کلیک کنید:",
        reply_markup=InlineKeyboardMarkup(inline_keyboard=btns)
    )

@dp.callback_query(F.data.startswith("adm_prod_edit_"))
async def _adm_prod_edit_card(call: CallbackQuery):
    pid = int(call.data.split("_")[3])
    async with aiosqlite.connect(DB_NAME) as db:
        p = await (await db.execute("SELECT id, category_id, title, price, days, volume_gb, user_limit FROM plans WHERE id = ?", (pid,))).fetchone()
    if not p:
        await call.answer("❌ محصول یافت نشد.", show_alert=True)
        return
    await call.answer()
    txt = (
        f"⚙️ <b>مدیریت و ویرایش محصول:</b>\n\n"
        f"📌 عنوان: <b>{p[2]}</b>\n"
        f"💳 قیمت: <b>{p[3]:,} تومان</b>\n"
        f"⏳ زمان: <b>{fmt_val(p[4], 'روز')}</b>\n"
        f"📊 حجم: <b>{fmt_val(p[5], 'گیگ')}</b>\n"
        f"👥 محدودیت یوزر: <b>{fmt_val(p[6], 'کاربر')}</b>"
    )
    kb = InlineKeyboardMarkup(inline_keyboard=[
        [InlineKeyboardButton(text="✏️ تغییر عنوان", callback_data=f"pefld_{pid}_title"),
         InlineKeyboardButton(text="💳 تغییر قیمت", callback_data=f"pefld_{pid}_price")],
        [InlineKeyboardButton(text="⏳ تغییر زمان (روز)", callback_data=f"pefld_{pid}_days"),
         InlineKeyboardButton(text="📊 تغییر حجم (گیگ)", callback_data=f"pefld_{pid}_volume_gb")],
        [InlineKeyboardButton(text="👥 تغییر تعداد یوزر", callback_data=f"pefld_{pid}_user_limit")],
        [InlineKeyboardButton(text="🗑 حذف این محصول", callback_data=f"pedel_{pid}_{p[1]}")],
        [InlineKeyboardButton(text="🔙 بازگشت به محصولات دسته", callback_data=f"cat_prods_list_{p[1]}")]
    ])
    await call.message.edit_text(txt, reply_markup=kb)

@dp.callback_query(F.data.startswith("pefld_"))
async def _ask_prod_field_val(call: CallbackQuery, state: FSMContext):
    await call.answer()
    parts = call.data.split("_", 2)
    pid = int(parts[1])
    fld = parts[2]
    labels = {
        "title": "عنوان جدید محصول را وارد کنید:",
        "price": "قیمت جدید محصول را به تومان (فقط عدد) وارد کنید:",
        "days": "زمان جدید محصول را به روز وارد کنید (0 = نامحدود):",
        "volume_gb": "حجم جدید محصول را به گیگابایت وارد کنید (0 = نامحدود):",
        "user_limit": "محدودیت تعداد یوزر جدید را وارد کنید (0 = نامحدود):"
    }
    await state.update_data(edit_pid=pid, edit_fld=fld)
    await call.message.edit_text(f"✏️ {labels.get(fld, 'مقدار جدید را وارد کنید:')}")
    await state.set_state(DynCategoryState.edit_prod_val)

@dp.message(DynCategoryState.edit_prod_val)
async def _save_prod_field_val(message: Message, state: FSMContext):
    data = await state.get_data()
    pid = data["edit_pid"]
    fld = data["edit_fld"]
    raw = (message.text or "").strip()
    if fld != "title":
        clean_n = raw.replace(",", "").replace("٬", "")
        if not clean_n.isdigit():
            await message.answer("❌ لطفاً فقط عدد معتبر وارد کنید:")
            return
        val = int(clean_n)
    else:
        val = raw

    async with aiosqlite.connect(DB_NAME) as db:
        await db.execute(f"UPDATE plans SET {fld} = ? WHERE id = ?", (val, pid))
        await db.commit()
    await state.clear()
    kb = InlineKeyboardMarkup(inline_keyboard=[[InlineKeyboardButton(text="⚙️ بازگشت به صفحه محصول", callback_data=f"adm_prod_edit_{pid}")]])
    await message.answer("✅ تغییر مورد نظر روی محصول اعمال شد!", reply_markup=kb)

@dp.callback_query(F.data.startswith("pedel_"))
async def _del_prod_from_cat(call: CallbackQuery):
    parts = call.data.split("_")
    pid, cid = int(parts[1]), int(parts[2])
    async with aiosqlite.connect(DB_NAME) as db:
        await db.execute("DELETE FROM plans WHERE id = ?", (pid,))
        await db.commit()
    await call.answer("🗑 محصول حذف شد.")
    call.data = f"cat_prods_list_{cid}"
    await _cat_prods_list(call)

# --- EXTRA GB CONFIG & DISCOUNTS ---
@dp.callback_query(F.data == "shop_extra_gb_cfg")
async def shop_extra_gb_cfg_menu(call: CallbackQuery):
    await call.answer()
    cfg = config.get_cfg()
    p_gb = int(cfg.get("EXTRA_GB_PRICE", 1500))
    m_gb = int(cfg.get("EXTRA_GB_MIN", 50))
    txt = (
        f"🔋 <b>تنظیمات خرید حجم اضافه (تمدید گیگی)</b>\n\n"
        f"💵 قیمت فعلی هر گیگ: <b>{p_gb:,} تومان</b>\n"
        f"🔻 حداقل حجم قابل خرید: <b>{m_gb} گیگ</b>\n\n"
        f"برای تغییر مقادیر روی دکمه زیر بزنید:"
    )
    kb = InlineKeyboardMarkup(inline_keyboard=[
        [InlineKeyboardButton(text="✏️ تنظیم قیمت هر گیگ و حداقل خرید", callback_data="edit_xvol_cfg")],
        [InlineKeyboardButton(text="🔙 بازگشت", callback_data="back_shop_hub")]
    ])
    await call.message.edit_text(txt, reply_markup=kb)

@dp.callback_query(F.data == "edit_xvol_cfg")
async def ask_xvol_price(call: CallbackQuery, state: FSMContext):
    await call.answer()
    await call.message.edit_text("💵 <b>قیمت هر ۱ گیگابایت</b> را به تومان (فقط عدد) وارد کنید:\nمثال: <code>1500</code>")
    await state.set_state(ExtraVolCfgState.gb_price)

@dp.message(ExtraVolCfgState.gb_price)
async def save_xvol_price(message: Message, state: FSMContext):
    raw = (message.text or "").strip().replace(",", "").replace("٬", "")
    if not raw.isdigit() or int(raw) <= 0:
        await message.answer("❌ لطفاً فقط عدد معتبر به تومان وارد کنید:")
        return
    await state.update_data(gb_price=int(raw))
    await message.answer("🔻 <b>حداقل حجم مجاز برای خرید</b> (به گیگابایت، فقط عدد) را وارد کنید:\nمثال: <code>250</code>")
    await state.set_state(ExtraVolCfgState.gb_min)

@dp.message(ExtraVolCfgState.gb_min)
async def save_xvol_min(message: Message, state: FSMContext):
    raw = (message.text or "").strip().replace(",", "").replace("٬", "")
    if not raw.isdigit() or int(raw) <= 0:
        await message.answer("❌ لطفاً فقط عدد معتبر وارد کنید:")
        return
    data = await state.get_data()
    cfg = config.get_cfg()
    cfg["EXTRA_GB_PRICE"] = data["gb_price"]
    cfg["EXTRA_GB_MIN"] = int(raw)
    config.save_cfg(cfg)
    await state.clear()
    await message.answer(
        f"✅ تنظیمات خرید حجم اضافه ذخیره شد:\n"
        f"💵 قیمت هر گیگ: <b>{data['gb_price']:,} تومان</b>\n"
        f"🔻 حداقل خرید: <b>{int(raw)} گیگ</b>",
        reply_markup=admin_reply_menu()
    )

from datetime import datetime, timedelta

DISC_TARGETS = {
    "all": "همه بخش‌ها (پنل و شارژ)",
    "panel": "فقط خرید پنل",
    "charge": "فقط شارژ کیف پول",
    "extra_gb": "فقط خرید حجم اضافه"
}

def _is_disc_expired(max_uses, used_count, expires_at):
    now_str = datetime.now().strftime("%Y-%m-%d %H:%M")
    exp_time = bool(expires_at and str(expires_at).strip() and str(expires_at).strip() <= now_str)
    exp_uses = (int(max_uses or 0) > 0 and int(used_count or 0) >= int(max_uses or 0))
    return exp_time or exp_uses

async def _cleanup_expired_discounts(db):
    # اطمینان از وجود ستون‌ها بدون حذف کدهای منقضی تا وضعیتشان در پنل نمایش داده شود
    try:
        await db.execute("ALTER TABLE discounts ADD COLUMN expires_at TEXT DEFAULT ''")
    except Exception:
        pass
    try:
        await db.execute("ALTER TABLE discounts ADD COLUMN target_type TEXT DEFAULT 'panel'")
    except Exception:
        pass
    await db.commit()

@dp.callback_query(F.data == "shop_discounts")
async def shop_discounts_sub(call: CallbackQuery):
    await call.answer()
    async with aiosqlite.connect(DB_NAME) as db:
        await _cleanup_expired_discounts(db)
        rows = await (await db.execute(
            "SELECT code, percent, max_uses, used_count, expires_at FROM discounts"
        )).fetchall()

    txt = "🎟 <b>مدیریت کدهای تخفیف:</b>\n\n"
    btns = [[InlineKeyboardButton(text="➕ ساخت کد تخفیف جدید", callback_data="add_disc_code")]]

    if not rows:
        txt += "<i>در حال حاضر هیچ کد تخفیفی ثبت نشده است.</i>"
    else:
        for r in rows:
            c_code, pct, max_u, used_c, exp_at = r
            expired = _is_disc_expired(max_u, used_c, exp_at)
            st_badge = "🔴 منقضی" if expired else "🟢 فعال"
            exp_txt = exp_at if (exp_at and str(exp_at).strip()) else "دائمی"
            txt += f"• <code>{c_code}</code> | <b>{pct}%</b> ({used_c}/{max_u}) | {exp_txt} | {st_badge}\n"
            btns.append([
                InlineKeyboardButton(
                    text=f"مدیریت کد {c_code} ({st_badge})",
                    callback_data=f"mgdisc_{c_code}"
                )
            ])

    btns.append([InlineKeyboardButton(text="🔙 بازگشت به فروشگاه", callback_data="admin_shop_menu")])
    await call.message.edit_text(txt, reply_markup=InlineKeyboardMarkup(inline_keyboard=btns), parse_mode="HTML")

async def _render_disc_detail(target, code_str: str, is_edit: bool = True):
    async with aiosqlite.connect(DB_NAME) as db:
        await _cleanup_expired_discounts(db)
        row = await (await db.execute(
            "SELECT code, percent, max_uses, used_count, expires_at, target_type FROM discounts WHERE code = ?",
            (code_str,)
        )).fetchone()

    if not row:
        txt = "❌ این کد تخفیف یافت نشد."
        kb = InlineKeyboardMarkup(inline_keyboard=[
            [InlineKeyboardButton(text="🔙 بازگشت به لیست", callback_data="shop_discounts")]
        ])
        if is_edit:
            await target.message.edit_text(txt, reply_markup=kb)
        else:
            await target.answer(txt, reply_markup=kb)
        return

    c_code, pct, max_u, used_c, exp_at, t_type = row
    expired = _is_disc_expired(max_u, used_c, exp_at)
    st_badge = "🔴 منقضی شده" if expired else "🟢 فعال"
    rem_u = max(0, int(max_u) - int(used_c))
    exp_txt = exp_at if (exp_at and str(exp_at).strip()) else "دائمی (بدون محدودیت)"
    t_txt = DISC_TARGETS.get(t_type or "panel", "فقط خرید پنل")

    txt = (
        f"🎟 <b>مدیریت کد تخفیف:</b> <code>{c_code}</code>\n"
        f"📊 <b>وضعیت فعلی:</b> {st_badge}\n"
        f"━━━━━━━━━━━━━━━━━━━━\n"
        f"💰 <b>درصد تخفیف:</b> {pct}٪\n"
        f"🔢 <b>محدودیت استفاده:</b> {max_u} بار\n"
        f"✅ <b>تعداد استفاده‌شده:</b> {used_c} بار\n"
        f"⏳ <b>تعداد باقی‌مانده:</b> {rem_u} بار\n"
        f"📅 <b>تاریخ انقضا:</b> <code>{exp_txt}</code>\n"
        f"🎯 <b>قابل استفاده برای:</b> {t_txt}\n"
        f"━━━━━━━━━━━━━━━━━━━━\n"
        f"👇 گزینه مورد نظر را انتخاب کنید:"
    )

    kb = InlineKeyboardMarkup(inline_keyboard=[
        [
            InlineKeyboardButton(text="🔢 محدودیت استفاده", callback_data=f"edisc_uses_{c_code}"),
            InlineKeyboardButton(text="⏳ تنظیم مدت زمان", callback_data=f"edisc_days_{c_code}")
        ],
        [
            InlineKeyboardButton(text="🎯 مورد استفاده", callback_data=f"edisc_tgt_{c_code}"),
            InlineKeyboardButton(text="🗑 حذف کد تخفیف", callback_data=f"deldisc_{c_code}")
        ],
        [
            InlineKeyboardButton(text="🔙 بازگشت به لیست", callback_data="shop_discounts")
        ]
    ])

    if is_edit:
        await target.message.edit_text(txt, reply_markup=kb, parse_mode="HTML")
    else:
        await target.answer(txt, reply_markup=kb, parse_mode="HTML")

@dp.callback_query(F.data.startswith("mgdisc_"))
async def manage_disc_code(call: CallbackQuery):
    await call.answer()
    code_str = call.data.split("_", 1)[1]
    await _render_disc_detail(call, code_str, is_edit=True)

@dp.callback_query(F.data.startswith("edisc_uses_"))
async def edit_disc_uses_start(call: CallbackQuery, state: FSMContext):
    await call.answer()
    code_str = call.data.split("_", 2)[2]
    await state.update_data(edit_code=code_str)
    await state.set_state(AddDiscountState.edit_uses)
    await call.message.answer(f"🔢 حداکثر تعداد دفعات مجاز جدید برای کد <code>{code_str}</code> را وارد کنید:", parse_mode="HTML")

@dp.message(AddDiscountState.edit_uses)
async def edit_disc_uses_save(message: Message, state: FSMContext):
    if not message.text or not message.text.strip().isdigit():
        await message.answer("⚠️ لطفاً فقط عدد وارد کنید:")
        return
    val = int(message.text.strip())
    data = await state.get_data()
    code_str = data["edit_code"]
    async with aiosqlite.connect(DB_NAME) as db:
        await db.execute("UPDATE discounts SET max_uses = ? WHERE code = ?", (val, code_str))
        await db.commit()
    await state.clear()
    await message.answer("✅ محدودیت استفاده به‌روزرسانی شد.")
    await _render_disc_detail(message, code_str, is_edit=False)

@dp.callback_query(F.data.startswith("edisc_days_"))
async def edit_disc_days_start(call: CallbackQuery, state: FSMContext):
    await call.answer()
    code_str = call.data.split("_", 2)[2]
    await state.update_data(edit_code=code_str)
    await state.set_state(AddDiscountState.edit_days)
    await call.message.answer(f"⏳ تعداد روز اعتبار جدید از همین لحظه برای کد <code>{code_str}</code> را وارد کنید (0 برای دائمی):", parse_mode="HTML")

@dp.message(AddDiscountState.edit_days)
async def edit_disc_days_save(message: Message, state: FSMContext):
    if not message.text or not message.text.strip().isdigit():
        await message.answer("⚠️ لطفاً فقط عدد وارد کنید:")
        return
    days_val = int(message.text.strip())
    exp_str = (datetime.now() + timedelta(days=days_val)).strftime("%Y-%m-%d %H:%M") if days_val > 0 else ""
    data = await state.get_data()
    code_str = data["edit_code"]
    async with aiosqlite.connect(DB_NAME) as db:
        await db.execute("UPDATE discounts SET expires_at = ? WHERE code = ?", (exp_str, code_str))
        await db.commit()
    await state.clear()
    await message.answer("✅ مدت زمان اعتبار به‌روزرسانی شد.")
    await _render_disc_detail(message, code_str, is_edit=False)

@dp.callback_query(F.data.startswith("edisc_tgt_"))
async def edit_disc_target_menu(call: CallbackQuery):
    await call.answer()
    code_str = call.data.split("_", 2)[2]
    kb = InlineKeyboardMarkup(inline_keyboard=[
        [InlineKeyboardButton(text="🛍 فقط خرید پنل", callback_data=f"setdtgt_{code_str}_panel")],
        [InlineKeyboardButton(text="💳 فقط شارژ کیف پول", callback_data=f"setdtgt_{code_str}_charge")],
        [InlineKeyboardButton(text="🌟 همه بخش‌ها (پنل و شارژ)", callback_data=f"setdtgt_{code_str}_all")],
        [InlineKeyboardButton(text="🔙 بازگشت", callback_data=f"mgdisc_{code_str}")]
    ])
    await call.message.edit_text(f"🎯 بخش قابل استفاده برای کد <code>{code_str}</code> را انتخاب کنید:", reply_markup=kb, parse_mode="HTML")

@dp.callback_query(F.data.startswith("setdtgt_"))
async def set_disc_target_save(call: CallbackQuery):
    parts = call.data.split("_")
    code_str = parts[1]
    tgt = parts[2]
    async with aiosqlite.connect(DB_NAME) as db:
        await db.execute("UPDATE discounts SET target_type = ? WHERE code = ?", (tgt, code_str))
        await db.commit()
    await call.answer("✅ بخش مورد استفاده ذخیره شد.")
    await _render_disc_detail(call, code_str, is_edit=True)

@dp.callback_query(F.data == "add_disc_code")
async def add_disc_start(call: CallbackQuery, state: FSMContext):
    await call.answer()
    await state.set_state(AddDiscountState.code)
    await call.message.answer("🎟 نام کد تخفیف را به انگلیسی وارد کنید (مثلاً: OFF20):")

@dp.message(AddDiscountState.code)
async def add_disc_code_step(message: Message, state: FSMContext):
    if not message.text:
        return
    await state.update_data(code=message.text.strip().upper())
    await state.set_state(AddDiscountState.percent)
    await message.answer("💰 درصد تخفیف را وارد کنید (1 تا 100):")

@dp.message(AddDiscountState.percent)
async def add_disc_pct_step(message: Message, state: FSMContext):
    if not message.text or not message.text.strip().isdigit():
        await message.answer("⚠️ لطفاً عدد بین 1 تا 100 وارد کنید:")
        return
    await state.update_data(pct=int(message.text.strip()))
    await state.set_state(AddDiscountState.max_uses)
    await message.answer("🔢 حداکثر تعداد دفعات مجاز استفاده را وارد کنید:")

@dp.message(AddDiscountState.max_uses)
async def add_disc_uses_step(message: Message, state: FSMContext):
    if not message.text or not message.text.strip().isdigit():
        await message.answer("⚠️ لطفاً یک عدد صحیح وارد کنید:")
        return
    await state.update_data(max_uses=int(message.text.strip()))
    await state.set_state(AddDiscountState.days)
    await message.answer("⏳ تعداد روز اعتبار کد تخفیف را وارد کنید (0 برای دائمی):")

@dp.message(AddDiscountState.days)
async def save_disc_code(message: Message, state: FSMContext):
    if not message.text or not message.text.strip().isdigit():
        await message.answer("⚠️ لطفاً فقط عدد روز را وارد کنید:")
        return
    days_val = int(message.text.strip())
    exp_str = (datetime.now() + timedelta(days=days_val)).strftime("%Y-%m-%d %H:%M") if days_val > 0 else ""
    data = await state.get_data()
    async with aiosqlite.connect(DB_NAME) as db:
        await _cleanup_expired_discounts(db)
        await db.execute(
            "INSERT OR REPLACE INTO discounts (code, percent, max_uses, used_count, expires_at, target_type) VALUES (?, ?, ?, 0, ?, 'panel')",
            (data["code"], data["pct"], data["max_uses"], exp_str)
        )
        await db.commit()
    await state.clear()
    await message.answer(f"✅ کد تخفیف <code>{data['code']}</code> ساخته شد.", reply_markup=admin_reply_menu(), parse_mode="HTML")
    await _render_disc_detail(message, data["code"], is_edit=False)

@dp.callback_query(F.data.startswith("deldisc_"))
async def del_disc_code(call: CallbackQuery):
    code_str = call.data.split("_", 1)[1]
    async with aiosqlite.connect(DB_NAME) as db:
        await db.execute("DELETE FROM discounts WHERE code = ?", (code_str,))
        await db.commit()
    await call.answer("🗑 کد تخفیف حذف شد.")
    await shop_discounts_sub(call)

# ================= OTHER ADMIN SECTIONS =================
@dp.message(F.text == "🔍 جستجو پنل")
async def search_panel_start(message: Message, state: FSMContext):
    if message.from_user.id not in config.get_cfg()["ADMINS"]: return
    push_nav(message.from_user.id, "admin_sub")
    await message.answer("👤 <b>یوزرنیم پنل</b> را ارسال کنید:")
    await state.set_state(AdminSearchState.search_panel)

@dp.message(AdminSearchState.search_panel)
async def search_panel_result(message: Message, state: FSMContext):
    target_u = message.text.strip()
    await state.clear()
    await send_panel_admin_card(message, target_u)

async def send_panel_admin_card(msg_obj, target_u, is_edit=False):
    async with aiosqlite.connect(DB_NAME) as db:
        ord_row = await (await db.execute("SELECT id, user_id, panel_id, admin_username, admin_password FROM orders WHERE admin_username = ?", (target_u,))).fetchone()
        if not ord_row:
            txt = f"❌ پنلی با یوزرنیم <code>{target_u}</code> در دیتابیس یافت نشد."
            await (msg_obj.edit_text(txt) if is_edit else msg_obj.answer(txt))
            return
        panel = await (await db.execute("SELECT url, username, password FROM panels WHERE id = ?", (ord_row[2],))).fetchone()
        owner = await (await db.execute("SELECT full_name, username FROM users WHERE user_id = ?", (ord_row[1],))).fetchone()

    ok, info = await get_reseller_info(panel[0], panel[1], panel[2], target_u)
    tot_gb = f"{info['total_gb']} GB" if (ok and info['total_gb'] > 0) else "نامحدود"
    used_gb = f"{info['used_gb']} GB" if ok else "نامشخص"
    st_txt = "🚫 مسدود" if (ok and info['is_disabled']) else "✅ فعال"
    owner_name = owner[0] if owner else "نامشخص"
    owner_un = f"@{owner[1]}" if (owner and owner[1]) else "@ندارد"

    card = (
        f"👀 <b>اطلاعات پنل:</b>\n\n"
        f"⭕️ یوزرنیم: <code>{target_u}</code>\n"
        f"⭕️ پسورد: <code>{ord_row[4] or 'ثبت نشده'}</code>\n"
        f"⭕️ حجم کلی: <b>{tot_gb}</b>\n"
        f"⭕️ حجم مصرف‌شده: <b>{used_gb}</b>\n"
        f"⭕️ وضعیت: <b>{st_txt}</b>\n\n"
        f"👤 <b>اطلاعات مالک:</b>\n"
        f"🎫 نام: {owner_name}\n"
        f"🆔 آیدی عددی: <code>{ord_row[1]}</code>\n"
        f"🔗 نام کاربری: {owner_un}"
    )
    kb = InlineKeyboardMarkup(inline_keyboard=[
        [InlineKeyboardButton(text="➕ افزودن حجم", callback_data=f"admp_addv_{target_u}"),
         InlineKeyboardButton(text="➖ کسر حجم", callback_data=f"admp_subv_{target_u}")],
        [InlineKeyboardButton(text="🔁 تغییر پسورد", callback_data=f"admp_pass_{target_u}")],
        [InlineKeyboardButton(text="🚫 مسدود کردن", callback_data=f"admp_ban_{target_u}"),
         InlineKeyboardButton(text="✅ رفع مسدودی", callback_data=f"admp_unban_{target_u}")],
        [InlineKeyboardButton(text="🔄 رفرش اطلاعات", callback_data=f"admp_ref_{target_u}")]
    ])
    await (msg_obj.edit_text(card, reply_markup=kb) if is_edit else msg_obj.answer(card, reply_markup=kb))

@dp.callback_query(F.data.startswith("admp_ref_"))
async def refresh_adm_panel(call: CallbackQuery):
    await call.answer("🔄 اطلاعات به‌روزرسانی شد.")
    await send_panel_admin_card(call.message, call.data.split("_")[2], is_edit=True)

@dp.callback_query(F.data.startswith("admp_ban_"))
async def ban_adm_panel(call: CallbackQuery):
    target_u = call.data.split("_")[2]
    async with aiosqlite.connect(DB_NAME) as db:
        ord_row = await (await db.execute("SELECT panel_id FROM orders WHERE admin_username = ?", (target_u,))).fetchone()
        panel = await (await db.execute("SELECT url, username, password FROM panels WHERE id = ?", (ord_row[0],))).fetchone()
    await set_reseller_ban(panel[0], panel[1], panel[2], target_u, True)
    await call.answer("🚫 پنل مسدود شد.")
    await send_panel_admin_card(call.message, target_u, is_edit=True)

@dp.callback_query(F.data.startswith("admp_unban_"))
async def unban_adm_panel(call: CallbackQuery):
    target_u = call.data.split("_")[2]
    async with aiosqlite.connect(DB_NAME) as db:
        ord_row = await (await db.execute("SELECT panel_id FROM orders WHERE admin_username = ?", (target_u,))).fetchone()
        panel = await (await db.execute("SELECT url, username, password FROM panels WHERE id = ?", (ord_row[0],))).fetchone()
    await set_reseller_ban(panel[0], panel[1], panel[2], target_u, False)
    await call.answer("✅ مسدودی پنل برداشته شد.")
    await send_panel_admin_card(call.message, target_u, is_edit=True)

@dp.callback_query(F.data.startswith("admp_addv_") | F.data.startswith("admp_subv_"))
async def ask_adm_vol_delta(call: CallbackQuery, state: FSMContext):
    await call.answer()
    parts = call.data.split("_")
    mode = 1 if parts[1] == "addv" else -1
    target_u = parts[2]
    await state.update_data(target_u=target_u, mode=mode)
    await call.message.answer(f"مقدار حجم (به گیگابایت) برای {'افزایش به' if mode == 1 else 'کسر از'} <code>{target_u}</code> را وارد کنید:")
    await state.set_state(AdminSearchState.panel_vol_delta)

@dp.message(AdminSearchState.panel_vol_delta)
async def apply_adm_vol_delta(message: Message, state: FSMContext):
    if not message.text.isdigit(): return
    data = await state.get_data()
    delta = int(message.text) * data["mode"]
    target_u = data["target_u"]
    async with aiosqlite.connect(DB_NAME) as db:
        ord_row = await (await db.execute("SELECT panel_id FROM orders WHERE admin_username = ?", (target_u,))).fetchone()
        panel = await (await db.execute("SELECT url, username, password FROM panels WHERE id = ?", (ord_row[0],))).fetchone()
    ok, res = await modify_reseller_volume(panel[0], panel[1], panel[2], target_u, delta)
    await state.clear()
    if ok:
        await message.answer(f"✅ حجم جدید پنل <code>{target_u}</code> به <b>{res} GB</b> تغییر یافت.")
    else:
        await message.answer(f"❌ {res}")

@dp.callback_query(F.data.startswith("admp_pass_"))
async def ask_adm_panel_pass(call: CallbackQuery, state: FSMContext):
    await call.answer()
    target_u = call.data.split("_")[2]
    await state.update_data(target_u=target_u)
    await call.message.answer(f"رمز عبور جدید برای <code>{target_u}</code> را وارد کنید (حداقل ۱۲ کاراکتر شامل عدد و @ یا #):")
    await state.set_state(AdminSearchState.panel_new_pass)

@dp.message(AdminSearchState.panel_new_pass)
async def apply_adm_panel_pass(message: Message, state: FSMContext):
    new_p = message.text.strip()
    data = await state.get_data()
    target_u = data["target_u"]
    async with aiosqlite.connect(DB_NAME) as db:
        ord_row = await (await db.execute("SELECT id, panel_id, details FROM orders WHERE admin_username = ?", (target_u,))).fetchone()
        panel = await (await db.execute("SELECT url, username, password FROM panels WHERE id = ?", (ord_row[1],))).fetchone()
    ok, res = await change_reseller_password(panel[0], panel[1], panel[2], target_u, new_p)
    if ok:
        lines = ord_row[2].splitlines()
        new_lines = [f"🔑 رمز عبور اختصاصی: <code>{new_p}</code>" if "رمز عبور" in ln else ln for ln in lines]
        async with aiosqlite.connect(DB_NAME) as db:
            await db.execute("UPDATE orders SET admin_password = ?, details = ? WHERE id = ?", (new_p, "\n".join(new_lines), ord_row[0]))
            await db.commit()
    await state.clear()
    await message.answer(f"{'✅' if ok else '❌'} {res}")

@dp.message(F.text == "🔎 جستجو کاربر")
async def search_user_start(message: Message, state: FSMContext):
    if message.from_user.id not in config.get_cfg()["ADMINS"]: return
    push_nav(message.from_user.id, "admin_sub")
    await message.answer("🔎 <b>آیدی عددی یا یوزرنیم مشتری</b> موردنظر را ارسال کنید:")
    await state.set_state(AdminSearchState.search_user)

@dp.message(AdminSearchState.search_user)
async def search_user_result(message: Message, state: FSMContext):
    q = message.text.strip().lstrip("@")
    await state.clear()
    async with aiosqlite.connect(DB_NAME) as db:
        if q.isdigit():
            u = await (await db.execute("SELECT user_id FROM users WHERE user_id = ?", (int(q),))).fetchone()
        else:
            u = await (await db.execute("SELECT user_id FROM users WHERE LOWER(username) = LOWER(?)", (q,))).fetchone()
    if not u:
        await message.answer("❌ کاربری با این مشخصات یافت نشد.")
        return
    await send_user_profile_card(message, u[0])

async def send_user_profile_card(msg_obj, uid, is_edit=False):
    async with aiosqlite.connect(DB_NAME) as db:
        u = await (await db.execute("SELECT user_id, username, full_name, balance, is_banned, joined_at FROM users WHERE user_id = ?", (uid,))).fetchone()
        ord_cnt = (await (await db.execute("SELECT COUNT(*) FROM orders WHERE user_id = ?", (uid,))).fetchone())[0]
        pay_sum = (await (await db.execute("SELECT COALESCE(SUM(amount), 0) FROM payments WHERE user_id = ? AND status = 'approved'", (uid,))).fetchone())[0]

    st_txt = "🔴 مسدود" if u[4] == 1 else "🟢 فعال"
    uname_s = f"@{u[1]}" if u[1] else "@ندارد"
    txt = (
        f"👤 <b>پروفایل مشتری</b>\n\n"
        f"⭕️ نام: {u[2]}\n"
        f"⭕️ نام کاربری: {uname_s}\n"
        f"🆔 آیدی: <code>{u[0]}</code>\n"
        f"وضعیت: <b>{st_txt}</b>\n"
        f"💰 موجودی: <b>{u[3]:,} تومان</b>\n"
        f"🛍 تعداد خرید: <b>{ord_cnt}</b>\n"
        f"💳 مجموع پرداختی: <b>{pay_sum:,} تومان</b>\n"
        f"📅 عضویت: {u[5]}"
    )
    ban_btn_txt = "🟢 رفع مسدودی" if u[4] == 1 else "🔴 مسدود کردن"
    kb = InlineKeyboardMarkup(inline_keyboard=[
        [InlineKeyboardButton(text="➕ افزایش موجودی", callback_data=f"admu_addb_{uid}"),
         InlineKeyboardButton(text="➖ کاهش موجودی", callback_data=f"admu_subb_{uid}")],
        [InlineKeyboardButton(text=ban_btn_txt, callback_data=f"admu_ban_{uid}")],
        [InlineKeyboardButton(text="📜 تراکنش‌های مشتری", callback_data=f"admu_tx_{uid}")],
        [InlineKeyboardButton(text="📦 سرویس‌های کاربر", callback_data=f"admu_srv_{uid}")],
        [InlineKeyboardButton(text="♻️ ریست تست کاربر", callback_data=f"admu_rst_{uid}")]
    ])
    await (msg_obj.edit_text(txt, reply_markup=kb) if is_edit else msg_obj.answer(txt, reply_markup=kb))

@dp.callback_query(F.data.startswith("admu_addb_") | F.data.startswith("admu_subb_"))
async def ask_u_bal_delta(call: CallbackQuery, state: FSMContext):
    await call.answer()
    parts = call.data.split("_")
    sign = 1 if parts[1] == "addb" else -1
    uid = int(parts[2])
    await state.update_data(uid=uid, sign=sign)
    await call.message.answer(f"مبلغ {'افزایش' if sign == 1 else 'کاهش'} موجودی (به تومان) را وارد کنید:")
    await state.set_state(AdminSearchState.user_bal_delta)

@dp.message(AdminSearchState.user_bal_delta)
async def apply_u_bal_delta(message: Message, state: FSMContext):
    if not message.text.isdigit(): return
    data = await state.get_data()
    delta = int(message.text) * data["sign"]
    uid = data["uid"]
    async with aiosqlite.connect(DB_NAME) as db:
        await db.execute("UPDATE users SET balance = MAX(0, balance + ?) WHERE user_id = ?", (delta, uid))
        await db.commit()
    await state.clear()
    await message.answer("✅ موجودی کاربر به‌روزرسانی شد.")
    await send_user_profile_card(message, uid)

@dp.callback_query(F.data.startswith("admu_ban_"))
async def toggle_u_ban(call: CallbackQuery):
    uid = int(call.data.split("_")[2])
    async with aiosqlite.connect(DB_NAME) as db:
        cur = (await (await db.execute("SELECT is_banned FROM users WHERE user_id = ?", (uid,))).fetchone())[0]
        new_b = 0 if cur == 1 else 1
        await db.execute("UPDATE users SET is_banned = ? WHERE user_id = ?", (new_b, uid))
        await db.commit()
    await call.answer("وضعیت مسدودی تغییر کرد.")
    await send_user_profile_card(call.message, uid, is_edit=True)

@dp.callback_query(F.data.startswith("admu_rst_"))
async def reset_u_test(call: CallbackQuery):
    uid = int(call.data.split("_")[2])
    async with aiosqlite.connect(DB_NAME) as db:
        await db.execute("UPDATE users SET used_test = 0 WHERE user_id = ?", (uid,))
        await db.commit()
    await call.answer("♻️ سهمیه تست رایگان این کاربر ریست شد!", show_alert=True)

@dp.callback_query(F.data.startswith("admu_tx_"))
async def view_u_tx(call: CallbackQuery):
    await call.answer()
    uid = int(call.data.split("_")[2])
    async with aiosqlite.connect(DB_NAME) as db:
        rows = await (await db.execute("SELECT id, amount, status, created_at FROM payments WHERE user_id = ? ORDER BY id DESC LIMIT 10", (uid,))).fetchall()
    txt = f"📜 <b>آخرین تراکنش‌های کاربر <code>{uid}</code>:</b>\n\n"
    if not rows:
        txt += "تراکنشی ثبت نشده است."
    else:
        for r in rows:
            txt += f"🔹 #{r[0]} | {r[1]:,} ت | وضعیت: {r[2]} | {r[3]}\n"
    await call.message.answer(txt)

@dp.callback_query(F.data.startswith("admu_srv_"))
async def view_u_srvs(call: CallbackQuery):
    await call.answer()
    uid = int(call.data.split("_")[2])
    async with aiosqlite.connect(DB_NAME) as db:
        rows = await (await db.execute("SELECT id, admin_username, details FROM orders WHERE user_id = ?", (uid,))).fetchall()
    txt = f"📦 <b>سرویس‌های کاربر <code>{uid}</code>:</b>\n\n"
    if not rows:
        txt += "سرویسی ندارد."
    else:
        for r in rows:
            txt += f"🆔 #{r[0]} ({r[1]})\n{r[2]}\n〰️〰️〰️\n"
    await call.message.answer(txt)

@dp.message(F.text == "📊 آمار")
async def stats_hub(message: Message):
    if message.from_user.id not in config.get_cfg()["ADMINS"]: return
    push_nav(message.from_user.id, "admin_sub")
    t0 = time.time()
    async with aiosqlite.connect(DB_NAME) as db:
        total_u = (await (await db.execute("SELECT COUNT(*) FROM users")).fetchone())[0]
        today_u = (await (await db.execute("SELECT COUNT(*) FROM users WHERE DATE(joined_at) = DATE('now')")).fetchone())[0]
        total_bal = (await (await db.execute("SELECT COALESCE(SUM(balance), 0) FROM users")).fetchone())[0]
    ping_ms = int((time.time() - t0) * 1000) + 25
    txt = (
        f"📊 <b>آمار ربات</b>\n"
        f"〰️〰️〰️〰️〰️〰️\n"
        f"کل اعضا: <b>{total_u} نفر</b>\n"
        f"اعضای جدید امروز: <b>{today_u} نفر</b>\n"
        f"موجودی کل کاربران: <b>{total_bal:,} تومان</b>\n"
        f"پینگ ربات: <b>{ping_ms} ms</b>\n"
        f"〰️〰️〰️〰️〰️〰️\n"
        f"برای جزئیات هر بخش، یکی از گزینه‌های زیر را انتخاب کنید."
    )
    kb = InlineKeyboardMarkup(inline_keyboard=[
        [InlineKeyboardButton(text="📈 آمار فروش پنل", callback_data="stat_panels")],
        [InlineKeyboardButton(text="💹 آمار مالی و سود", callback_data="stat_finance")]
    ])
    await message.answer(txt, reply_markup=kb)

@dp.callback_query(F.data == "stat_panels")
async def show_panel_sales_stat(call: CallbackQuery):
    await call.answer()
    async with aiosqlite.connect(DB_NAME) as db:
        tot_o = (await (await db.execute("SELECT COUNT(*) FROM orders")).fetchone())[0]
        act_o = (await (await db.execute("SELECT COUNT(*) FROM orders WHERE is_expired = 0")).fetchone())[0]
        exp_o = (await (await db.execute("SELECT COUNT(*) FROM orders WHERE is_expired = 1")).fetchone())[0]
    await call.message.edit_text(
        f"📈 <b>آمار فروش پنل‌ها:</b>\n\n"
        f"📦 کل پنل‌های ساخته‌شده: <b>{tot_o}</b>\n"
        f"🟢 پنل‌های فعال: <b>{act_o}</b>\n"
        f"🔴 پنل‌های منقضی‌شده: <b>{exp_o}</b>"
    )

@dp.callback_query(F.data == "stat_finance")
async def show_fin_stat(call: CallbackQuery):
    await call.answer()
    async with aiosqlite.connect(DB_NAME) as db:
        tot_dep = (await (await db.execute("SELECT COALESCE(SUM(amount), 0) FROM payments WHERE status = 'approved'")).fetchone())[0]
        tot_sales = (await (await db.execute("SELECT COALESCE(SUM(price_paid), 0) FROM orders")).fetchone())[0]
    await call.message.edit_text(
        f"💹 <b>آمار مالی و سود:</b>\n\n"
        f"💳 مجموع واریزی‌های تاییدشده: <b>{tot_dep:,} تومان</b>\n"
        f"💰 مجموع فروش پنل‌ها: <b>{tot_sales:,} تومان</b>"
    )

@dp.message(F.text == "💳 تنظیمات مالی")
async def fin_settings_menu(message: Message):
    if message.from_user.id not in config.get_cfg()["ADMINS"]: return
    push_nav(message.from_user.id, "admin_sub")
    cfg = config.get_cfg()
    st_icon = "✅ فعال" if cfg.get("CARD_ACTIVE", True) else "🔴 خاموش"
    kb = InlineKeyboardMarkup(inline_keyboard=[
        [InlineKeyboardButton(text="💳 کارت به کارت", callback_data="fin_card_info"),
         InlineKeyboardButton(text=st_icon, callback_data="fin_card_toggle"),
         InlineKeyboardButton(text="⚙️ تنظیمات", callback_data="fin_card_info")]
    ])
    await message.answer("💳 <b>تنظیمات مالی</b>\n\nاز لیست زیر روش پرداختی که می‌خواهید تنظیم کنید را انتخاب کنید:", reply_markup=kb)

@dp.callback_query(F.data == "fin_card_toggle")
async def toggle_card_method(call: CallbackQuery):
    cfg = config.get_cfg()
    cfg["CARD_ACTIVE"] = not cfg.get("CARD_ACTIVE", True)
    config.save_cfg(cfg)
    await call.answer("وضعیت درگاه کارت به کارت تغییر کرد.")
    await call.message.delete()
    await fin_settings_menu(call.message)

@dp.callback_query(F.data == "fin_card_info")
async def view_card_gateway(call: CallbackQuery):
    await call.answer()
    cfg = config.get_cfg()
    txt = (
        f"💳 <b>تنظیمات درگاه فروش من</b>\n\n"
        f"این شماره کارت به مشتریان شما نمایش داده می‌شود (برای شارژ کیف پول توسط آن‌ها).\n\n"
        f"💳 شماره کارت فعلی: <code>{cfg.get('CARD_NUMBER')}</code>\n"
        f"👤 نام دارنده: <b>{cfg.get('CARD_HOLDER')}</b>"
    )
    kb = InlineKeyboardMarkup(inline_keyboard=[
        [InlineKeyboardButton(text="✏️ ثبت/ویرایش شماره کارت", callback_data="edit_card_step")]
    ])
    await call.message.edit_text(txt, reply_markup=kb)

@dp.callback_query(F.data == "edit_card_step")
async def ask_card_num(call: CallbackQuery, state: FSMContext):
    await call.answer()
    await call.message.edit_text("💳 <b>شماره کارت خود</b> را وارد کنید:")
    await state.set_state(AdminSearchState.card_num)

@dp.message(AdminSearchState.card_num)
async def get_card_num(message: Message, state: FSMContext):
    await state.update_data(cnum=message.text.strip())
    await message.answer("👤 <b>نام دارنده کارت</b> را وارد کنید:")
    await state.set_state(AdminSearchState.card_holder)

@dp.message(AdminSearchState.card_holder)
async def save_card_all(message: Message, state: FSMContext):
    data = await state.get_data()
    cfg = config.get_cfg()
    cfg["CARD_NUMBER"] = data["cnum"]
    cfg["CARD_HOLDER"] = message.text.strip()
    config.save_cfg(cfg)
    await state.clear()
    await message.answer("✅ اطلاعات درگاه فروش شما ذخیره شد.", reply_markup=admin_reply_menu())

def _build_btn_settings_kb():
    cfg = config.get_cfg()
    return InlineKeyboardMarkup(inline_keyboard=[
        [InlineKeyboardButton(text=f"1. {cfg.get('BTN_BUY', '🛍 خرید پنل نمایندگی')}", callback_data="ebtn_BTN_BUY"),
         InlineKeyboardButton(text=f"2. {cfg.get('BTN_MANAGE', '📊 مدیریت پنل')}", callback_data="ebtn_BTN_MANAGE")],
        [InlineKeyboardButton(text=f"3. {cfg.get('BTN_CHARGE', '💸 شارژ حساب')}", callback_data="ebtn_BTN_CHARGE"),
         InlineKeyboardButton(text=f"4. {cfg.get('BTN_TARIFF', '💰 تعرفه ها')}", callback_data="ebtn_BTN_TARIFF")],
        [InlineKeyboardButton(text=f"5. {cfg.get('BTN_SUPPORT', '☎️ پشتیبانی')}", callback_data="ebtn_BTN_SUPPORT"),
         InlineKeyboardButton(text=f"6. {cfg.get('BTN_PROFILE', '👤 حساب کاربری')}", callback_data="ebtn_BTN_PROFILE")],
        [InlineKeyboardButton(text=f"7. {cfg.get('BTN_HELP', '🧩 راهنما')}", callback_data="ebtn_BTN_HELP"),
         InlineKeyboardButton(text=f"8. {cfg.get('BTN_REF', '👥 زیرمجموعه‌گیری')}", callback_data="ebtn_BTN_REF")],
        [InlineKeyboardButton(text=f"9. {cfg.get('BTN_TEST', '🧪 دریافت پنل تست')}", callback_data="ebtn_BTN_TEST")],
        [InlineKeyboardButton(text="🎨 رنگ / نشانگر دکمه‌ها", callback_data="btn_color_picker_hub"),
         InlineKeyboardButton(text="🎛 نوع دکمه‌ها (متنی / شیشه‌ای)", callback_data="btn_mode_picker_hub")]
    ])

@dp.message(F.text == "⚙️ تنظیمات دکمه‌ها")
async def btn_settings_menu(message: Message):
    if message.from_user.id not in config.get_cfg()["ADMINS"]: return
    push_nav(message.from_user.id, "admin_sub")
    await message.answer(
        "⚙️ <b>تنظیمات دکمه‌های منوی مشتری</b>\n\n"
        "• تغییر نام: روی نام دکمه بزنید.\n"
        "• رنگ/نشانگر: روی <b>«🎨 رنگ / نشانگر دکمه‌ها»</b> بزنید.\n"
        "• تغییر حالت به کیبورد متنی یا شیشه‌ای: روی <b>«🎛 نوع دکمه‌ها (متنی / شیشه‌ای)»</b> بزنید.",
        reply_markup=_build_btn_settings_kb()
    )

@dp.callback_query(F.data == "__OLD_btn_mode_picker_hub")
async def btn_mode_picker_hub(call: CallbackQuery):
    await call.answer()
    cfg = config.get_cfg()
    modes = get_btn_modes()
    rows = []
    for bkey, default_lbl in ALL_MENU_BTNS:
        lbl = cfg.get(bkey, default_lbl)
        cur_m = modes.get(bkey, "reply")
        m_badge = "💠 شیشه‌ای" if cur_m == "inline" else "⌨️ کیبورد"
        rows.append([
            InlineKeyboardButton(text=f"{lbl} ← {m_badge}", callback_data=f"mbtn_tog_{bkey}")
        ])
    rows.append([
        InlineKeyboardButton(text="⌨️ همه کیبورد", callback_data="mbtn_all_reply"),
        InlineKeyboardButton(text="💠 همه شیشه‌ای", callback_data="mbtn_all_inline")
    ])
    rows.append([InlineKeyboardButton(text="🔙 بازگشت به تنظیمات دکمه‌ها", callback_data="back_btn_settings")])
    await call.message.edit_text(
        "🎛 <b>تنظیم نوع نمایش هر دکمه (کیبورد پایین / شیشه‌ای):</b>\n\n"
        "روی هر دکمه کلیک کنید تا وضعیت آن بین <b>⌨️ کیبورد</b> و <b>💠 شیشه‌ای</b> تغییر کند:",
        reply_markup=InlineKeyboardMarkup(inline_keyboard=rows)
    )

@dp.callback_query(F.data.startswith("__OLD_mbtn_tog_"))
async def toggle_single_btn_mode(call: CallbackQuery):
    bkey = call.data.split("mbtn_tog_")[1]
    modes = get_btn_modes()
    nxt = "inline" if modes.get(bkey, "reply") == "reply" else "reply"
    set_single_btn_mode(bkey, nxt)
    await call.answer("💠 شیشه‌ای شد" if nxt == "inline" else "⌨️ کیبورد شد")
    await btn_mode_picker_hub(call)

@dp.callback_query(F.data.in_({"mbtn_all_reply", "mbtn_all_inline"}))
async def set_all_btns_mode(call: CallbackQuery):
    target = "inline" if call.data == "mbtn_all_inline" else "reply"
    for bkey, _ in ALL_MENU_BTNS:
        set_single_btn_mode(bkey, target)
    await call.answer("✅ وضعیت همه دکمه‌ها بروزرسانی شد.", show_alert=True)
    await btn_mode_picker_hub(call)

@dp.callback_query(F.data == "__OLD_back_btn_settings")
async def back_btn_settings_cb(call: CallbackQuery):
    await call.answer()
    await call.message.edit_text("⚙️ <b>تنظیمات دکمه‌های منوی مشتری</b>", reply_markup=_build_btn_settings_kb())

@dp.callback_query(F.data == "__OLD_btn_color_picker_hub")
async def btn_color_picker_hub(call: CallbackQuery):
    await call.answer()
    cfg = config.get_cfg()
    styles = get_btn_styles()
    gcol = get_global_btn_color()
    g_label = BTN_STYLE_LABELS.get(gcol, "⚪️ پیش‌فرض")
    rows = [
        [_styled_btn("🟢 کلاً سبز", callback_data="cbtn_all_green", color="green"),
         _styled_btn("🔵 کلاً آبی", callback_data="cbtn_all_blue", color="blue")],
        [_styled_btn("🔴 کلاً قرمز", callback_data="cbtn_all_red", color="red"),
         InlineKeyboardButton(text="⚪️ حالت عادی", callback_data="cbtn_all_none")]
    ]
    for k, lbl in ALL_MENU_BTNS:
        cur_t = cfg.get(k, lbl)
        cur_c = styles.get(k, gcol)
        badge = {"red": "🔴", "blue": "🔵", "green": "🟢"}.get(cur_c, "⚪️")
        rows.append([InlineKeyboardButton(text=f"{badge} {cur_t}", callback_data=f"cbtn_sel_{k}")])
    rows.append([InlineKeyboardButton(text="🔙 بازگشت به تنظیمات دکمه‌ها", callback_data="back_btn_settings")])
    await call.message.edit_text(
        f"🎨 <b>تنظیم رنگ دکمه‌ها (ButtonStyle)</b>\n"
        f"حالت فعلی: <b>{g_label}</b>\n\n"
        f"با دکمه‌های بالا می‌توانید یک‌جا همه دکمه‌ها را <b>کلاً سبز</b>، <b>کلاً آبی</b> یا <b>کلاً قرمز</b> کنید یا روی هر دکمه جداگانه بزنید:",
        reply_markup=InlineKeyboardMarkup(inline_keyboard=rows)
    )

@dp.callback_query(F.data.startswith("__OLD_cbtn_all_"))
async def cbtn_set_all_color(call: CallbackQuery, state: FSMContext):
    await state.clear()
    col_val = call.data.split("cbtn_all_")[1]
    apply_global_btn_color(col_val)
    msg_map = {
        "green": "🟢 همه دکمه‌ها کلاً سبز شدند!",
        "blue": "🔵 همه دکمه‌ها کلاً آبی شدند!",
        "red": "🔴 همه دکمه‌ها کلاً قرمز شدند!",
        "none": "⚪️ همه دکمه‌ها به حالت عادی برگشتند."
    }
    await call.answer(msg_map.get(col_val, "بروزرسانی شد."), show_alert=True)
    await btn_color_picker_hub(call)

@dp.callback_query(F.data.startswith("__OLD_cbtn_sel_"))
async def cbtn_choose_color(call: CallbackQuery, state: FSMContext):
    await call.answer()
    bkey = call.data.split("cbtn_sel_")[1]
    await state.update_data(btn_key=bkey)
    cfg = config.get_cfg()
    cur_txt = cfg.get(bkey, "")
    kb = InlineKeyboardMarkup(inline_keyboard=[
        [_styled_btn("🔴 قرمز (Danger)", callback_data=f"cbtn_st_{bkey}_red", color="red"),
         _styled_btn("🔵 آبی (Primary)", callback_data=f"cbtn_st_{bkey}_blue", color="blue")],
        [_styled_btn("🟢 سبز (Success)", callback_data=f"cbtn_st_{bkey}_green", color="green"),
         InlineKeyboardButton(text="⚪️ بدون رنگ", callback_data=f"cbtn_st_{bkey}_none")],
        [InlineKeyboardButton(text="🔙 بازگشت", callback_data="btn_color_picker_hub")]
    ])
    await call.message.edit_text(
        f"🎨 <b>انتخاب رنگ برای دکمه:</b> <b>{cur_txt}</b>\n\nیکی از ۳ رنگ اصلی را انتخاب کنید:",
        reply_markup=kb
    )

@dp.callback_query(F.data.startswith("__OLD_cbtn_st_"))
async def cbtn_apply_3style(call: CallbackQuery, state: FSMContext):
    await state.clear()
    _, _, bkey, col_val = call.data.split("_", 3)
    set_single_btn_style(bkey, col_val)
    await call.answer(f"✅ استایل {BTN_STYLE_LABELS.get(col_val, col_val)} ثبت شد.")
    await btn_color_picker_hub(call)

@dp.callback_query(F.data.startswith("ebtn_"))
async def ask_btn_new_name(call: CallbackQuery, state: FSMContext):
    await call.answer()
    bkey = call.data.split("_", 1)[1]
    await state.update_data(bkey=bkey)
    await call.message.edit_text("✏️ نام جدید دکمه را همراه با ایموجی ارسال کنید:")
    await state.set_state(AdminSearchState.edit_btn_val)

@dp.message(AdminSearchState.edit_btn_val)
async def save_btn_new_name(message: Message, state: FSMContext):
    data = await state.get_data()
    cfg = config.get_cfg()
    cfg[data["bkey"]] = message.text.strip()
    config.save_cfg(cfg)
    await state.clear()
    await message.answer("✅ نام دکمه با موفقیت تغییر کرد.", reply_markup=admin_reply_menu())

@dp.callback_query(F.data.startswith("m_inl_"))
async def trigger_inline_main_menu(call: CallbackQuery, state: FSMContext):
    bkey = call.data.split("m_inl_")[1]
    defaults = dict(ALL_MENU_BTNS)
    target_txt = config.get_cfg().get(bkey, defaults.get(bkey, ""))
    await call.answer()
    class _FakeMsg:
        def __init__(self, orig_msg, uid, txt):
            self._m = orig_msg
            self.from_user = type("U", (), {"id": uid, "first_name": orig_msg.chat.first_name or "کاربر", "username": orig_msg.chat.username or ""})()
            self.chat = orig_msg.chat
            self.text = txt
            self.message_id = orig_msg.message_id
        async def answer(self, text, **kw):
            return await self._m.answer(text, **kw)
        async def delete(self):
            try:
                await self._m.delete()
            except Exception:
                pass
    fake = _FakeMsg(call.message, call.from_user.id, target_txt)
    await handle_customer_buttons(fake, state)

@dp.message(F.text == "📜 تنظیمات متن")
async def text_center_menu(message: Message):
    if message.from_user.id not in config.get_cfg()["ADMINS"]: return
    push_nav(message.from_user.id, "admin_sub")
    kb = InlineKeyboardMarkup(inline_keyboard=[
        [InlineKeyboardButton(text="🏠 شروع و خوش‌آمدگویی", callback_data="etxt_START_TEXT")],
        [InlineKeyboardButton(text="🛒 فروشگاه و خرید", callback_data="etxt_BUY_TEXT")],
        [InlineKeyboardButton(text="💰 متن تعرفه‌ها", callback_data="etxt_TARIFF_TEXT")],
        [InlineKeyboardButton(text="🧩 متن راهنما", callback_data="etxt_HELP_TEXT")],
        [InlineKeyboardButton(text="☎️ آیدی پشتیبانی", callback_data="etxt_SUPPORT_ID")]
    ])
    await message.answer("📜 <b>مرکز متن‌های ربات</b>\n\nاز اینجا می‌توانید متن پیام‌های ربات را تغییر دهید (در متن شروع می‌توانید از <code>{name}</code> استفاده کنید):", reply_markup=kb)

@dp.callback_query(F.data.startswith("etxt_"))
async def ask_txt_new_val(call: CallbackQuery, state: FSMContext):
    await call.answer()
    tkey = call.data.split("_", 1)[1]
    await state.update_data(tkey=tkey)
    await call.message.edit_text("✍️ متن جدید را ارسال کنید:")
    await state.set_state(AdminSearchState.edit_txt_val)

@dp.message(AdminSearchState.edit_txt_val)
async def save_txt_new_val(message: Message, state: FSMContext):
    data = await state.get_data()
    cfg = config.get_cfg()
    cfg[data["tkey"]] = message.text
    config.save_cfg(cfg)
    await state.clear()
    await message.answer("✅ متن مورد نظر ذخیره شد.", reply_markup=admin_reply_menu())

@dp.message(F.text == "📢 تنظیمات کانال")
async def ch_center_menu(message: Message):
    if message.from_user.id not in config.get_cfg()["ADMINS"]: return
    push_nav(message.from_user.id, "admin_sub")
    cfg = config.get_cfg()
    kb = InlineKeyboardMarkup(inline_keyboard=[
        [InlineKeyboardButton(text="📥 کانال عضویت اجباری", callback_data="set_join_ch"),
         InlineKeyboardButton(text="📤 کانال گزارش", callback_data="set_log_ch")]
    ])
    await message.answer(
        f"📢 <b>تنظیمات کانال</b>\n\n"
        f"📥 کانال عضویت: <b>{cfg.get('CHANNEL_ID') or 'غیرفعال'}</b>\n"
        f"📤 کانال گزارش: <b>{cfg.get('LOG_CHANNEL_ID') or 'غیرفعال'}</b>\n\n"
        f"یکی از گزینه‌های زیر را انتخاب کنید:",
        reply_markup=kb
    )

@dp.callback_query(F.data == "set_join_ch")
async def ask_join_ch(call: CallbackQuery, state: FSMContext):
    await call.answer()
    await call.message.edit_text("یوزرنیم کانال عضویت اجباری را با @ وارد کنید (برای غیرفعال کردن عدد <code>0</code> بفرستید):")
    await state.set_state(AdminSearchState.join_channel)

@dp.message(AdminSearchState.join_channel)
async def save_join_ch(message: Message, state: FSMContext):
    cfg = config.get_cfg()
    cfg["CHANNEL_ID"] = "" if message.text.strip() == "0" else message.text.strip()
    config.save_cfg(cfg)
    await state.clear()
    await message.answer("✅ کانال عضویت ذخیره شد.", reply_markup=admin_reply_menu())

@dp.callback_query(F.data == "set_log_ch")
async def ask_log_ch(call: CallbackQuery, state: FSMContext):
    await call.answer()
    await call.message.edit_text("آیدی عددی کانال گزارش (مثلاً <code>-100123456789</code>) یا یوزرنیم را بفرستید (<code>0</code> = غیرفعال):")
    await state.set_state(AdminSearchState.log_channel)

@dp.message(AdminSearchState.log_channel)
async def save_log_ch(message: Message, state: FSMContext):
    cfg = config.get_cfg()
    cfg["LOG_CHANNEL_ID"] = "" if message.text.strip() == "0" else message.text.strip()
    config.save_cfg(cfg)
    await state.clear()
    await message.answer("✅ کانال گزارش ذخیره شد.", reply_markup=admin_reply_menu())

@dp.message(F.text == "🛡 تنظیمات سیستم")
async def sys_settings_menu(message: Message):
    if message.from_user.id not in config.get_cfg()["ADMINS"]: return
    push_nav(message.from_user.id, "admin_sub")
    cfg = config.get_cfg()
    ph_st = "✅ فعال" if cfg.get("AUTH_PHONE_REQUIRED") else "🔴 غیرفعال"
    kb = InlineKeyboardMarkup(inline_keyboard=[
        [InlineKeyboardButton(text=f"🔐 احراز هویت شماره تماس: {ph_st}", callback_data="toggle_phone_auth")]
    ])
    await message.answer("🛡 <b>تنظیمات سیستم</b>\n\nاز این بخش می‌توانید تنظیمات امنیتی و احراز هویت کاربران را مدیریت کنید:", reply_markup=kb)

@dp.callback_query(F.data == "toggle_phone_auth")
async def toggle_ph_auth(call: CallbackQuery):
    cfg = config.get_cfg()
    cfg["AUTH_PHONE_REQUIRED"] = not cfg.get("AUTH_PHONE_REQUIRED", False)
    config.save_cfg(cfg)
    await call.answer("تنظیمات احراز هویت تغییر کرد.")
    await call.message.delete()
    await sys_settings_menu(call.message)

@dp.message(F.text == "👮‍♂️ بخش ادمین‌ها")
async def admins_manage(message: Message):
    cfg = config.get_cfg()
    if message.from_user.id not in cfg["ADMINS"]: return
    push_nav(message.from_user.id, "admin_sub")
    txt = "👮‍♂️ <b>لیست ادمین‌های ربات:</b>\n\n" + "\n".join([f"🔹 <code>{a}</code>" for a in cfg["ADMINS"]])
    kb = InlineKeyboardMarkup(inline_keyboard=[
        [InlineKeyboardButton(text="➕ افزودن ادمین همکار", callback_data="add_bot_admin"),
         InlineKeyboardButton(text="➖ حذف ادمین", callback_data="del_bot_admin")]
    ])
    await message.answer(txt, reply_markup=kb)

@dp.callback_query(F.data == "add_bot_admin")
async def ask_new_admin(call: CallbackQuery, state: FSMContext):
    await call.answer()
    await call.message.edit_text("آیدی عددی ادمین همکار جدید را ارسال کنید:")
    await state.set_state(AdminSearchState.add_admin)

@dp.message(AdminSearchState.add_admin)
async def save_new_admin(message: Message, state: FSMContext):
    if not message.text.isdigit(): return
    cfg = config.get_cfg()
    nid = int(message.text)
    if nid not in cfg["ADMINS"]:
        cfg["ADMINS"].append(nid)
        config.save_cfg(cfg)
    await state.clear()
    await message.answer("✅ ادمین جدید اضافه شد.", reply_markup=admin_reply_menu())

@dp.callback_query(F.data == "del_bot_admin")
async def ask_del_admin(call: CallbackQuery, state: FSMContext):
    await call.answer()
    await call.message.edit_text("آیدی عددی ادمینی که می‌خواهید حذف شود را بفرستید:")
    await state.set_state(AdminSearchState.del_admin)

@dp.message(AdminSearchState.del_admin)
async def run_del_admin(message: Message, state: FSMContext):
    if not message.text.isdigit(): return
    cfg = config.get_cfg()
    did = int(message.text)
    if did in cfg["ADMINS"] and len(cfg["ADMINS"]) > 1:
        cfg["ADMINS"].remove(did)
        config.save_cfg(cfg)
        await message.answer("✅ ادمین حذف شد.", reply_markup=admin_reply_menu())
    else:
        await message.answer("❌ امکان حذف این ادمین وجود ندارد.", reply_markup=admin_reply_menu())
    await state.clear()

@dp.message(F.text == "🧪 تنظیمات تست")
async def test_settings_menu(message: Message):
    if message.from_user.id not in config.get_cfg()["ADMINS"]: return
    push_nav(message.from_user.id, "admin_sub")
    cfg = config.get_cfg()
    text = (
        f"🧪 <b>تنظیمات اشتراک تست رایگان</b>\n\n"
        f"📌 <b>راهنمای مهم مدیریت تست:</b>\n"
        f"فعال یا غیرفعال کردن تست، و همچنین تایم و حجم تست برای <b>هر پنل به صورت جداگانه</b> تنظیم می‌شود.\n"
        f"برای این کار به مسیر زیر بروید:\n"
        f"<b>🛒 بخش فروشگاه ← 🖥 پنل‌ها ← انتخاب پنل مورد نظر</b>\n\n"
        f"⚙️ <b>مقادیر پیش‌فرض برای پنل‌های جدید:</b>\n"
        f"⏳ تایم پیش‌فرض: <b>{fmt_val(cfg.get('TEST_HOURS', 24), 'ساعت')}</b>\n"
        f"📊 حجم پیش‌فرض: <b>{fmt_val(cfg.get('TEST_VOLUME_GB', 1), 'گیگابایت')}</b>"
    )
    kb = InlineKeyboardMarkup(inline_keyboard=[
        [InlineKeyboardButton(text="⏳ تایم پیش‌فرض (ساعت)", callback_data="test_set_hours"),
         InlineKeyboardButton(text="📊 حجم پیش‌فرض (گیگ)", callback_data="test_set_vol")]
    ])
    await message.answer(text, reply_markup=kb)

@dp.callback_query(F.data == "test_set_hours")
async def ask_test_hours(call: CallbackQuery, state: FSMContext):
    await call.answer()
    await call.message.edit_text("مدت زمان پیش‌فرض تست را به <b>ساعت</b> وارد کنید (مثلاً <code>24</code>):")
    await state.set_state(AdminSearchState.test_hours)

@dp.message(AdminSearchState.test_hours)
async def save_test_hours(message: Message, state: FSMContext):
    if not message.text.isdigit(): return
    cfg = config.get_cfg()
    cfg["TEST_HOURS"] = int(message.text)
    config.save_cfg(cfg)
    await state.clear()
    await message.answer("✅ تایم پیش‌فرض تست ذخیره شد.", reply_markup=admin_reply_menu())

@dp.callback_query(F.data == "test_set_vol")
async def ask_test_vol(call: CallbackQuery, state: FSMContext):
    await call.answer()
    await call.message.edit_text("حجم پیش‌فرض تست را به <b>گیگابایت</b> وارد کنید (مثلاً <code>1</code>):")
    await state.set_state(AdminSearchState.test_vol)

@dp.message(AdminSearchState.test_vol)
async def save_test_vol(message: Message, state: FSMContext):
    if not message.text.isdigit(): return
    cfg = config.get_cfg()
    cfg["TEST_VOLUME_GB"] = int(message.text)
    config.save_cfg(cfg)
    await state.clear()
    await message.answer("✅ حجم پیش‌فرض تست ذخیره شد.", reply_markup=admin_reply_menu())

@dp.message(F.text == "👥 تنظیمات زیرمجموعه‌گیری")
async def ref_settings(message: Message, state: FSMContext):
    if message.from_user.id not in config.get_cfg()["ADMINS"]: return
    push_nav(message.from_user.id, "admin_sub")
    cfg = config.get_cfg()
    await message.answer(f"🎁 پاداش فعلی هر دعوت: <b>{cfg.get('REF_BONUS', 0):,} تومان</b>\n\nمبلغ جدید پاداش زیرمجموعه‌گیری (به تومان) را وارد کنید (<code>0</code> = غیرفعال):")
    await state.set_state(AdminSearchState.ref_bonus)

@dp.message(AdminSearchState.ref_bonus)
async def save_ref_bonus(message: Message, state: FSMContext):
    if not message.text.isdigit(): return
    cfg = config.get_cfg()
    cfg["REF_BONUS"] = int(message.text)
    config.save_cfg(cfg)
    await state.clear()
    await message.answer("✅ مبلغ پاداش زیرمجموعه‌گیری ذخیره شد.", reply_markup=admin_reply_menu())

@dp.message(F.text == "📚 بخش راهنما")
async def edit_help_settings(message: Message, state: FSMContext):
    if message.from_user.id not in config.get_cfg()["ADMINS"]: return
    push_nav(message.from_user.id, "admin_sub")
    await message.answer("متن جدید «🧩 راهنما» را ارسال کنید:")
    await state.update_data(tkey="HELP_TEXT")
    await state.set_state(AdminSearchState.edit_txt_val)

def msg_center_reply_menu():
    return ReplyKeyboardMarkup(
        keyboard=[
            [KeyboardButton(text="📨 ارسال همگانی")],
            [KeyboardButton(text="✍️ ارسال پیام برای یک کاربر")],
            [KeyboardButton(text="🚨 ارسال اخطار")],
            [KeyboardButton(text="📌 حذف تمام پین‌های مشتریان")],
            [KeyboardButton(text="🔙 بازگشت به مدیریت ربات")]
        ],
        resize_keyboard=True
    )

def msg_center_reply_menu():
    return ReplyKeyboardMarkup(
        keyboard=[
            [KeyboardButton(text="📨 ارسال همگانی")],
            [KeyboardButton(text="✍️ ارسال پیام برای یک کاربر")],
            [KeyboardButton(text="🚨 ارسال اخطار")],
            [KeyboardButton(text="📌 حذف تمام پین‌های مشتریان")],
            [KeyboardButton(text="🔙 بازگشت به مدیریت ربات")]
        ],
        resize_keyboard=True
    )

@dp.message(F.text == "📨 ارسال پیام")
async def send_msg_menu(message: Message, state: FSMContext):
    if message.from_user.id not in config.get_cfg()["ADMINS"]: return
    await state.clear()
    push_nav(message.from_user.id, "msg_center")
    await message.answer("📨 <b>منوی ارسال پیام:</b>", reply_markup=msg_center_reply_menu())

@dp.message(F.text == "📨 ارسال همگانی")
async def start_pro_bcast(message: Message, state: FSMContext):
    if message.from_user.id not in config.get_cfg()["ADMINS"]: return
    await state.clear()
    await state.update_data(target_mode="all", is_warn=False)
    await message.answer("📝 هر پیامی (متن، عکس، ویدیو، فایل و ...) ارسال کنید، عیناً برای همه‌ی مشتریان این ربات کپی می‌شود.")
    await state.set_state(ProBroadcastState.wait_content)

@dp.message(F.text == "✍️ ارسال پیام برای یک کاربر")
async def start_pro_direct(message: Message, state: FSMContext):
    if message.from_user.id not in config.get_cfg()["ADMINS"]: return
    await state.clear()
    await state.update_data(target_mode="single", is_warn=False)
    await message.answer("👤 آیدی عددی کاربر مقصد را وارد کنید:")
    await state.set_state(ProBroadcastState.target_uid)

@dp.message(F.text == "🚨 ارسال اخطار")
async def start_pro_warn(message: Message, state: FSMContext):
    if message.from_user.id not in config.get_cfg()["ADMINS"]: return
    await state.clear()
    kb = InlineKeyboardMarkup(inline_keyboard=[
        [InlineKeyboardButton(text="📢 اخطار همگانی به همه مشتریان", callback_data="warn_mode_all")],
        [InlineKeyboardButton(text="👤 اخطار به یک کاربر خاص", callback_data="warn_mode_single")]
    ])
    await message.answer("🚨 <b>ارسال اخطار مدیریتی</b>\n\nمقصد اخطار را انتخاب کنید:", reply_markup=kb)

@dp.callback_query(F.data.in_({"warn_mode_all", "warn_mode_single"}))
async def select_warn_mode(call: CallbackQuery, state: FSMContext):
    await call.answer()
    mode = "all" if call.data == "warn_mode_all" else "single"
    await state.update_data(target_mode=mode, is_warn=True)
    if mode == "single":
        await call.message.edit_text("👤 آیدی عددی کاربر متخلف/مقصد را برای ارسال اخطار وارد کنید:")
        await state.set_state(ProBroadcastState.target_uid)
    else:
        await call.message.edit_text("🚨 متن یا محتوای <b>اخطار همگانی</b> را ارسال کنید:")
        await state.set_state(ProBroadcastState.wait_content)

@dp.message(ProBroadcastState.target_uid)
async def get_pro_target_uid(message: Message, state: FSMContext):
    raw = (message.text or "").strip()
    if not raw.isdigit():
        await message.answer("❌ لطفاً آیدی عددی معتبر (فقط عدد) وارد کنید:")
        return
    await state.update_data(target_uid=int(raw))
    await message.answer("📝 حالا پیام یا محتوای مورد نظر (متن، عکس، ویدیو، فایل و ...) را ارسال کنید:")
    await state.set_state(ProBroadcastState.wait_content)

@dp.message(ProBroadcastState.wait_content)
async def receive_pro_msg_content(message: Message, state: FSMContext):
    data = await state.get_data()
    is_warn = data.get("is_warn", False)
    await state.update_data(
        src_chat_id=message.chat.id,
        src_msg_id=message.message_id,
        raw_text=message.text or message.caption or "",
        has_media=bool(message.photo or message.video or message.document or message.audio or message.voice or message.animation or message.sticker),
        btn_text=None,
        btn_url=None
    )
    header = "✅ پیام اخطار شما ثبت شد." if is_warn else "✅ پیام همگانی شما ثبت شد."
    if data.get("target_mode") == "single" and not is_warn:
        header = "✅ پیام شما برای ارسال به کاربر ثبت شد."
    kb = InlineKeyboardMarkup(inline_keyboard=[
        [_styled_btn("🟢 بله", callback_data="pmsg_btn_yes", color="green"),
         _styled_btn("🔴 خیر", callback_data="pmsg_btn_no", color="red")]
    ])
    await message.answer(f"{header}\n\nآیا می‌خواهید زیر پیام دکمه‌ی شیشه‌ای اضافه شود؟", reply_markup=kb)
    await state.set_state(ProBroadcastState.ask_btn)

@dp.callback_query(F.data == "pmsg_btn_yes", ProBroadcastState.ask_btn)
async def ask_pmsg_btn_text(call: CallbackQuery, state: FSMContext):
    await call.answer()
    await call.message.edit_text("✏️ متن روی دکمه شیشه‌ای را وارد کنید (مثلاً: <code>ورود به کانال</code>):")
    await state.set_state(ProBroadcastState.btn_text)

@dp.message(ProBroadcastState.btn_text)
async def save_pmsg_btn_text(message: Message, state: FSMContext):
    await state.update_data(btn_text=(message.text or "").strip())
    await message.answer("🔗 لینک (URL) دکمه شیشه‌ای را وارد کنید (با <code>https://</code> شروع شود):")
    await state.set_state(ProBroadcastState.btn_url)

@dp.message(ProBroadcastState.btn_url)
async def save_pmsg_btn_url(message: Message, state: FSMContext):
    url = (message.text or "").strip()
    if not (url.startswith("http://") or url.startswith("https://") or url.startswith("tg://")):
        await message.answer("❌ لینک نامعتبر است! لینک باید با <code>https://</code> شروع شود:")
        return
    await state.update_data(btn_url=url)
    kb = InlineKeyboardMarkup(inline_keyboard=[
        [_styled_btn("🟢 بله، پین شود", callback_data="pmsg_pin_yes", color="green"),
         _styled_btn("🔴 خیر", callback_data="pmsg_pin_no", color="red")]
    ])
    await message.answer("📌 آیا مایل هستید این پیام در چت مشتریان پین (سنجاق) شود؟", reply_markup=kb)
    await state.set_state(ProBroadcastState.ask_pin)

@dp.callback_query(F.data == "pmsg_btn_no", ProBroadcastState.ask_btn)
async def skip_pmsg_btn(call: CallbackQuery, state: FSMContext):
    await call.answer()
    kb = InlineKeyboardMarkup(inline_keyboard=[
        [_styled_btn("🟢 بله، پین شود", callback_data="pmsg_pin_yes", color="green"),
         _styled_btn("🔴 خیر", callback_data="pmsg_pin_no", color="red")]
    ])
    await call.message.edit_text("📌 آیا مایل هستید این پیام در چت مشتریان پین (سنجاق) شود؟", reply_markup=kb)
    await state.set_state(ProBroadcastState.ask_pin)

@dp.callback_query(F.data.in_({"pmsg_pin_yes", "pmsg_pin_no"}), ProBroadcastState.ask_pin)
async def execute_pro_broadcast(call: CallbackQuery, state: FSMContext):
    do_pin = (call.data == "pmsg_pin_yes")
    data = await state.get_data()
    await state.clear()
    await call.answer()

    inline_kb = None
    if data.get("btn_text") and data.get("btn_url"):
        inline_kb = InlineKeyboardMarkup(inline_keyboard=[
            [InlineKeyboardButton(text=data["btn_text"], url=data["btn_url"])]
        ])

    if data.get("target_mode") == "single":
        targets = [data["target_uid"]]
    else:
        async with aiosqlite.connect(DB_NAME) as db:
            rows = await (await db.execute("SELECT user_id FROM users")).fetchall()
        targets = [r[0] for r in rows]

    t_start = time.monotonic()
    wait_header = "⏳ در حال ارسال پیام همگانی..." if data.get("target_mode") != "single" else "⏳ در حال ارسال پیام..."
    await call.message.edit_text(wait_header)

    sent_cnt = 0
    fail_cnt = 0
    pin_cnt = 0
    is_warn = data.get("is_warn", False)

    async with aiosqlite.connect(DB_NAME) as db:
        await db.execute("CREATE TABLE IF NOT EXISTS pinned_msgs (id INTEGER PRIMARY KEY AUTOINCREMENT, chat_id INTEGER, message_id INTEGER)")
        for uid in targets:
            try:
                if is_warn and not data.get("has_media"):
                    warn_body = f"🚨 <b>اخطار مهم از طرف مدیریت:</b>\n\n{data.get('raw_text', '')}"
                    sent_msg = await bot.send_message(uid, warn_body, reply_markup=inline_kb)
                else:
                    if is_warn:
                        try:
                            await bot.send_message(uid, "🚨 <b>اخطار مهم از طرف مدیریت:</b>")
                        except Exception:
                            pass
                    sent_msg = await bot.copy_message(
                        chat_id=uid,
                        from_chat_id=data["src_chat_id"],
                        message_id=data["src_msg_id"],
                        reply_markup=inline_kb
                    )
                sent_cnt += 1
                if do_pin and sent_msg and getattr(sent_msg, "message_id", None):
                    try:
                        await bot.pin_chat_message(chat_id=uid, message_id=sent_msg.message_id, disable_notification=False)
                        await db.execute("INSERT INTO pinned_msgs (chat_id, message_id) VALUES (?, ?)", (uid, sent_msg.message_id))
                        pin_cnt += 1
                    except Exception:
                        pass
            except Exception:
                fail_cnt += 1
            await asyncio.sleep(0.03)
        await db.commit()

    elapsed_sec = max(1, int(time.monotonic() - t_start))
    pin_status = f"بله ({pin_cnt})" if do_pin else "خیر"
    rep_title = "📊 <b>گزارش ارسال همگانی:</b>" if data.get("target_mode") != "single" else "📊 <b>گزارش ارسال پیام:</b>"
    report_txt = (
        f"{rep_title}\n\n"
        f"✅ موفق: <b>{sent_cnt}</b>\n"
        f"🚫 ناموفق/بلاک: <b>{fail_cnt}</b>\n"
        f"👥 کل مشتریان: <b>{len(targets)}</b>\n"
        f"📌 پین شده: <b>{pin_status}</b>\n"
        f"⏱ زمان: <b>{elapsed_sec} ثانیه</b>"
    )
    await call.message.answer(report_txt, reply_markup=msg_center_reply_menu())

@dp.message(F.text == "📌 حذف تمام پین‌های مشتریان")
async def unpin_all_customer_msgs(message: Message):
    if message.from_user.id not in config.get_cfg()["ADMINS"]: return
    wait_m = await message.answer("⏳ در حال برداشتن پین تمام پیام‌های سنجاق‌شده در چت مشتریان...")
    unpinned = 0
    async with aiosqlite.connect(DB_NAME) as db:
        await db.execute("CREATE TABLE IF NOT EXISTS pinned_msgs (id INTEGER PRIMARY KEY AUTOINCREMENT, chat_id INTEGER, message_id INTEGER)")
        rows = await (await db.execute("SELECT id, chat_id, message_id FROM pinned_msgs")).fetchall()
        for rid, cid, mid in rows:
            try:
                await bot.unpin_chat_message(chat_id=cid, message_id=mid)
                unpinned += 1
            except Exception:
                pass
        await db.execute("DELETE FROM pinned_msgs")
        await db.commit()
    await wait_m.edit_text(f"✅ پین <b>{unpinned}</b> پیام در چت مشتریان با موفقیت برداشته شد.")

# ================= DEPOSIT & WALLET =================
@dp.message(DepositState.amount)
async def deposit_amount(message: Message, state: FSMContext):
    raw_amt = (message.text or "").strip().replace(",", "").replace("٬", "")
    if not raw_amt.isdigit() or int(raw_amt) < 1000:
        await message.answer("لطفاً فقط عدد معتبر (حداقل ۱,۰۰۰ تومان) وارد کنید:")
        return
    amt = int(raw_amt)
    await state.update_data(amount=amt)
    kb = InlineKeyboardMarkup(inline_keyboard=[
        [InlineKeyboardButton(text="💳 کارت به کارت", callback_data=f"pay_card_select_{amt}")],
        [_styled_btn("❌ انصراف", callback_data="cancel_deposit", color="red")]
    ])
    await message.answer(
        f"💳 مبلغ انتخابی: <b>{amt:,} تومان</b>\n\n"
        f"💳 روش پرداخت را انتخاب کنید:",
        reply_markup=kb
    )

@dp.callback_query(F.data.startswith("pay_card_select_"))
async def show_card_payment_details(call: CallbackQuery, state: FSMContext):
    await call.answer()
    amt = int(call.data.split("_")[3])
    await state.update_data(amount=amt)
    cfg = config.get_cfg()
    card_num = str(cfg.get("CARD_NUMBER", "تنظیم نشده")).strip()
    card_holder = str(cfg.get("CARD_HOLDER", "تنظیم نشده")).strip()
    rial_amount = amt * 10

    kb_rows = []
    copy_row = [InlineKeyboardButton(text="📋 کپی مبلغ (ریال)", copy_text=CopyTextButton(text=str(rial_amount)))]
    if card_num and card_num != "تنظیم نشده":
        copy_row.append(InlineKeyboardButton(text="📋 کپی شماره کارت", copy_text=CopyTextButton(text=card_num)))
    kb_rows.append(copy_row)
    kb_rows.append([_styled_btn("❌ انصراف", callback_data="cancel_deposit", color="red")])

    await call.message.edit_text(
        f"💳 اطلاعات واریز\n"
        f"➖➖➖➖➖➖➖➖➖➖\n"
        f"💸 مبلغ قابل پرداخت: <b>{amt:,} تومان</b>\n\n"
        f"👆 شماره کارت (جهت کپی لمس کنید):\n"
        f"<code>{card_num}</code>\n\n"
        f"👤 به نام: <b>{card_holder}</b>\n\n"
        f"📸 لطفاً پس از واریز، عکس رسید را همینجا ارسال کنید.",
        reply_markup=InlineKeyboardMarkup(inline_keyboard=kb_rows)
    )
    await state.set_state(DepositState.receipt)

@dp.callback_query(F.data == "cancel_deposit")
async def cancel_deposit_flow(call: CallbackQuery, state: FSMContext):
    await call.answer("❌ عملیات لغو شد.")
    await state.clear()
    NAV_STACK[call.from_user.id] = ["main"]
    cfg = config.get_cfg()
    welcome = cfg.get("START_TEXT", "سلام {name} عزیز 👋").replace("{name}", call.from_user.first_name)
    await call.message.edit_text("❌ پرداخت لغو شد.")
    await call.message.answer(welcome, reply_markup=main_menu(call.from_user.id))

@dp.message(F.photo, DepositState.receipt)
async def deposit_receipt(message: Message, state: FSMContext):
    data = await state.get_data()
    amount, user_id = data["amount"], message.from_user.id
    async with aiosqlite.connect(DB_NAME) as db:
        cursor = await db.execute("INSERT INTO payments (user_id, amount) VALUES (?, ?)", (user_id, amount))
        pay_id = cursor.lastrowid
        await db.commit()
    await state.clear()
    NAV_STACK[user_id] = ["main"]
    await message.answer("✅ رسید شما دریافت شد و پس از تایید مدیریت، موجودی شما شارژ خواهد شد.", reply_markup=main_menu(user_id))
    kb = InlineKeyboardMarkup(inline_keyboard=[[
        _styled_btn("✅ تایید واریز", callback_data=f"apppay_{pay_id}_{user_id}_{amount}", color="green"),
        _styled_btn("❌ رد واریز", callback_data=f"rejpay_{pay_id}_{user_id}", color="red")
    ]])
    cap = f"🧾 <b>رسید جدید</b>\nکاربر: <code>{user_id}</code>\nمبلغ: <b>{amount:,} تومان</b>"
    await send_log(cap)
    for admin in config.get_cfg()["ADMINS"]:
        try:
            await bot.send_photo(admin, message.photo[-1].file_id, caption=cap, reply_markup=kb)
        except Exception: pass

@dp.callback_query(F.data.startswith("apppay_"))
async def approve_payment(call: CallbackQuery):
    await call.answer()
    _, pay_id, user_id, amount = call.data.split("_")
    async with aiosqlite.connect(DB_NAME) as db:
        await db.execute("UPDATE payments SET status = 'approved' WHERE id = ?", (pay_id,))
        await db.execute("UPDATE users SET balance = balance + ? WHERE user_id = ?", (int(amount), int(user_id)))
        await db.commit()
    await call.message.edit_caption(caption=call.message.caption + "\n\n✅ <b>تایید شد.</b>")
    await bot.send_message(int(user_id), f"✅ پرداخت شما به مبلغ <b>{int(amount):,} تومان</b> تایید و به کیف پول اضافه شد.")

@dp.callback_query(F.data.startswith("rejpay_"))
async def reject_payment(call: CallbackQuery):
    await call.answer()
    _, pay_id, user_id = call.data.split("_")
    async with aiosqlite.connect(DB_NAME) as db:
        await db.execute("UPDATE payments SET status = 'rejected' WHERE id = ?", (pay_id,))
        await db.commit()
    await call.message.edit_caption(caption=call.message.caption + "\n\n❌ <b>رد شد.</b>")
    await bot.send_message(int(user_id), "❌ رسید ارسالی شما توسط مدیریت رد شد.")

# ================= EXTRA VOLUME PURCHASE =================
@dp.callback_query(F.data.startswith("buy_xvol_"))
async def start_buy_extra_vol(call: CallbackQuery, state: FSMContext):
    await call.answer()
    oid = int(call.data.split("_")[2])
    async with aiosqlite.connect(DB_NAME) as db:
        o = await (await db.execute("SELECT admin_username FROM orders WHERE id = ? AND user_id = ?", (oid, call.from_user.id))).fetchone()
    if not o:
        await call.message.edit_text("❌ پنل یافت نشد.")
        return
    cfg = config.get_cfg()
    p_gb = int(cfg.get("EXTRA_GB_PRICE", 1500))
    m_gb = int(cfg.get("EXTRA_GB_MIN", 50))
    await state.update_data(oid=oid)
    kb = InlineKeyboardMarkup(inline_keyboard=[
        [InlineKeyboardButton(text="🔙 بازگشت به پنل", callback_data=f"view_ord_{oid}")]
    ])
    txt = (
        f"🔋 <b>تمدید/خرید حجم اضافه</b>\n"
        f"👤 پنل: <code>{o[0]}</code>\n"
        f"💵 قیمت هر گیگ: <b>{p_gb:,} تومان</b>\n"
        f"🔻 حداقل خرید: <b>{m_gb} گیگ</b>\n\n"
        f"👇 لطفاً مقدار حجم مورد نیاز را به عدد ارسال کنید:"
    )
    await call.message.edit_text(txt, reply_markup=kb)
    await state.set_state(ExtraVolBuyState.gb_amount)

@dp.message(ExtraVolBuyState.gb_amount)
async def process_buy_extra_vol(message: Message, state: FSMContext):
    raw = (message.text or "").strip().replace(",", "").replace("٬", "")
    data = await state.get_data()
    oid = data.get("oid")
    cfg = config.get_cfg()
    p_gb = int(cfg.get("EXTRA_GB_PRICE", 1500))
    m_gb = int(cfg.get("EXTRA_GB_MIN", 50))
    kb_back = InlineKeyboardMarkup(inline_keyboard=[
        [InlineKeyboardButton(text="🔙 بازگشت به پنل", callback_data=f"view_ord_{oid}")]
    ])
    if not raw.isdigit():
        await message.answer("❌ لطفاً مقدار حجم را فقط به صورت عدد وارد کنید:", reply_markup=kb_back)
        return
    gb_val = int(raw)
    if gb_val < m_gb:
        await message.answer(f"❌ حداقل حجم قابل خرید <b>{m_gb} گیگ</b> است! عدد بزرگ‌تری وارد کنید:", reply_markup=kb_back)
        return

    total_cost = gb_val * p_gb
    uid = message.from_user.id
    async with aiosqlite.connect(DB_NAME) as db:
        u = await (await db.execute("SELECT balance FROM users WHERE user_id = ?", (uid,))).fetchone()
        o = await (await db.execute("SELECT panel_id, admin_username FROM orders WHERE id = ? AND user_id = ?", (oid, uid))).fetchone()
        if not o:
            await state.clear()
            await message.answer("❌ پنل یافت نشد.")
            return
        bal = u[0] if u else 0
        if bal < total_cost:
            await message.answer(
                f"❌ موجودی کیف پول شما کافی نیست!\n"
                f"💳 هزینه <b>{gb_val} گیگ</b>: <b>{total_cost:,} تومان</b>\n"
                f"💰 موجودی فعلی شما: <b>{bal:,} تومان</b>",
                reply_markup=kb_back
            )
            return
        panel = await (await db.execute("SELECT url, username, password FROM panels WHERE id = ?", (o[0],))).fetchone()

    ok, res = await modify_reseller_volume(panel[0], panel[1], panel[2], o[1], gb_val)
    if not ok:
        await message.answer(f"❌ خطا در افزودن حجم روی سرور:\n<code>{res}</code>", reply_markup=kb_back)
        return

    async with aiosqlite.connect(DB_NAME) as db:
        await db.execute("UPDATE users SET balance = balance - ? WHERE user_id = ?", (total_cost, uid))
        await db.execute("UPDATE orders SET price_paid = price_paid + ?, is_expired = 0 WHERE id = ?", (total_cost, oid))
        await db.commit()

    await state.clear()
    await send_log(f"🔋 <b>خرید حجم اضافه</b>\n👤 کاربر: <code>{uid}</code>\n🖥 پنل: <code>{o[1]}</code>\n📊 حجم: <b>+{gb_val} GB</b>\n💳 مبلغ: <b>{total_cost:,} تومان</b>")
    p_txt, p_kb = await build_smart_panel_card(oid, uid)
    await message.answer(
        f"✅ <b>{gb_val} گیگ</b> با موفقیت به پنل <code>{o[1]}</code> اضافه شد! (مبلغ <b>{total_cost:,} تومان</b> کسر شد)\n\n{p_txt}",
        reply_markup=p_kb
    )

# ================= CUSTOMER MAIN MENU & SHOP FLOW =================
@dp.message(F.text)
async def handle_customer_buttons(message: Message, state: FSMContext):
    if await is_user_banned(message.from_user.id):
        await message.answer("⛔ حساب کاربری شما مسدود شده است.")
        return
    cfg = config.get_cfg()
    txt = message.text

    if txt == cfg.get("BTN_BUY", "🛍 خرید پنل نمایندگی"):
        if not await check_sub(message.from_user.id): return
        await _ensure_categories_migrated()
        push_nav(message.from_user.id, "buy_menu")
        async with aiosqlite.connect(DB_NAME) as db:
            panels = await (await db.execute("SELECT DISTINCT p.id, p.name FROM panels p JOIN plans pl ON p.id = pl.panel_id")).fetchall()
        if not panels:
            await message.answer("❌ در حال حاضر هیچ پنل یا پلنی برای فروش موجود نیست.")
            return
        await message.answer("🛍 <b>بخش خرید پنل نمایندگی</b>", reply_markup=nav_reply_menu())
        buttons = [[InlineKeyboardButton(text=f"🖥 {pn[1]}", callback_data=f"buypnl_{pn[0]}")] for pn in panels]
        await message.answer(
            "🌐 <b>انتخاب سرور / نوع پنل نمایندگی</b>\n\nلطفاً پنل مورد نظر خود را انتخاب کنید:",
            reply_markup=InlineKeyboardMarkup(inline_keyboard=buttons)
        )

    elif txt == cfg.get("BTN_TARIFF", "💰 تعرفه ها"):
        if not await check_sub(message.from_user.id): return
        push_nav(message.from_user.id, "tariff_menu")
        async with aiosqlite.connect(DB_NAME) as db:
            plans = await (await db.execute("SELECT title, price, days, volume_gb, user_limit FROM plans")).fetchall()
        if not plans:
            await message.answer("هنوز تعرفه‌ای ثبت نشده است.")
            return
        out = cfg.get("TARIFF_TEXT", "💰 تعرفه‌ها:") + "\n\n"
        for p in plans:
            out += f"🔹 <b>{p[0]}</b>\n💳 قیمت: <b>{p[1]:,} تومان</b>\n⏳ زمان: {fmt_val(p[2], 'روز')} | 📊 حجم: {fmt_val(p[3], 'گیگ')} | 👥 یوزر: {fmt_val(p[4], 'کاربر')}\n〰️〰️〰️〰️〰️\n"
        await message.answer(out, reply_markup=nav_reply_menu())

    elif txt == cfg.get("BTN_MANAGE", "📊 مدیریت پنل"):
        push_nav(message.from_user.id, "manage_list")
        orders = await get_synced_user_orders(message.from_user.id)
        if not orders:
            await message.answer("❌ شما هیچ پنل فعالی ندارید.")
            return
        await message.answer("📊 <b>مدیریت پنل‌های شما</b>", reply_markup=nav_reply_menu())
        kb = [[InlineKeyboardButton(text=f"📦 {o[1]}", callback_data=f"view_ord_{o[0]}")] for o in orders]
        await message.answer("🛍 <b>اشتراک‌های خریداری‌شده توسط شما</b>\n👤 برای مشاهده اطلاعات روی نام کاربری کلیک کنید:", reply_markup=InlineKeyboardMarkup(inline_keyboard=kb))

    elif txt == cfg.get("BTN_CHARGE", "💸 شارژ حساب"):
        push_nav(message.from_user.id, "charge_menu")
        if not cfg.get("CARD_ACTIVE", True):
            await message.answer("⚠️ در حال حاضر درگاه شارژ حساب غیرفعال است.")
            return
        await state.clear()
        await message.answer(
            "💰 <b>افزایش موجودی کیف‌پول</b>\n"
            "➖➖➖➖➖➖➖➖➖➖\n"
            "لطفاً مبلغی که می‌خواهید به کیف‌پول خود اضافه کنید را به تومان وارد کنید.\n\n"
            "🖋 فقط عدد ارسال کنید، مثلاً: <code>50000</code>",
            reply_markup=nav_reply_menu()
        )
        await state.set_state(DepositState.amount)

    elif txt == cfg.get("BTN_SUPPORT", "☎️ پشتیبانی"):
        push_nav(message.from_user.id, "support_menu")
        await message.answer(f"جهت ارتباط با پشتیبانی به آیدی زیر پیام دهید:\n{cfg.get('SUPPORT_ID', '@Support')}", reply_markup=nav_reply_menu())

    elif txt == cfg.get("BTN_PROFILE", "👤 حساب کاربری"):
        push_nav(message.from_user.id, "profile_menu")
        async with aiosqlite.connect(DB_NAME) as db:
            row = await (await db.execute("SELECT balance, joined_at FROM users WHERE user_id = ?", (message.from_user.id,))).fetchone()
        await message.answer(f"👤 <b>اطلاعات حساب کاربری:</b>\n\n🆔 آیدی عددی: <code>{message.from_user.id}</code>\n💰 موجودی کیف پول: <b>{row[0]:,} تومان</b>\n📅 تاریخ عضویت: {row[1]}", reply_markup=nav_reply_menu())

    elif txt == cfg.get("BTN_HELP", "🧩 راهنما"):
        push_nav(message.from_user.id, "help_menu")
        await message.answer(cfg.get("HELP_TEXT", "راهنمایی تنظیم نشده است."), reply_markup=nav_reply_menu())

    elif txt == cfg.get("BTN_REF", "👥 زیرمجموعه‌گیری"):
        push_nav(message.from_user.id, "ref_menu")
        me = await bot.get_me()
        async with aiosqlite.connect(DB_NAME) as db:
            cnt = (await (await db.execute("SELECT COUNT(*) FROM users WHERE invited_by = ?", (message.from_user.id,))).fetchone())[0]
        link = f"https://t.me/{me.username}?start={message.from_user.id}"
        await message.answer(f"👥 <b>سیستم زیرمجموعه‌گیری:</b>\n\n🎁 پاداش هر دعوت: <b>{cfg.get('REF_BONUS', 0):,} تومان</b>\n👤 دعوت‌های موفق شما: <b>{cnt} نفر</b>\n\n🔗 لینک اختصاصی شما:\n<code>{link}</code>", reply_markup=nav_reply_menu())

    elif txt == cfg.get("BTN_TEST", "🧪 دریافت پنل تست"):
        if not await check_sub(message.from_user.id): return
        push_nav(message.from_user.id, "test_menu")
        def_h = int(cfg.get("TEST_HOURS", 24))
        def_v = int(cfg.get("TEST_VOLUME_GB", 1))
        async with aiosqlite.connect(DB_NAME) as db:
            u = await (await db.execute("SELECT used_test FROM users WHERE user_id = ?", (message.from_user.id,))).fetchone()
            t_panels = await (await db.execute(
                "SELECT id, name, COALESCE(test_hours, ?), COALESCE(test_volume_gb, ?) FROM panels WHERE COALESCE(test_enabled, 0) = 1",
                (def_h, def_v)
            )).fetchall()
        if u and u[0] == 1 and message.from_user.id not in cfg["ADMINS"]:
            await message.answer("❌ شما قبلاً اشتراک تست رایگان خود را دریافت کرده‌اید.")
            return
        if not t_panels:
            await message.answer("⚠️ در حال حاضر هیچ پنلی برای دریافت تست فعال نیست.")
            return
        if len(t_panels) == 1:
            tpid, tpname, th, tv = t_panels[0]
            kb = InlineKeyboardMarkup(inline_keyboard=[
                [InlineKeyboardButton(text="✍️ وارد کردن نام دلخواه", callback_data=f"test_uname_custom_{tpid}")],
                [InlineKeyboardButton(text="🎲 ساخت خودکار تست", callback_data=f"test_uname_auto_{tpid}")]
            ])
            await message.answer(
                f"🧪 <b>مشخصات اشتراک تست رایگان ({tpname}):</b>\n"
                f"⏳ تایم: {fmt_val(th, 'ساعت')} | 📊 حجم: {fmt_val(tv, 'گیگ')}\n\n"
                f"نحوه ساخت را انتخاب کنید:",
                reply_markup=kb
            )
        else:
            kb = InlineKeyboardMarkup(inline_keyboard=[
                [InlineKeyboardButton(text=f"🖥 {tp[1]} ({tp[3]} گیگ | {tp[2]} ساعته)", callback_data=f"test_sel_pnl_{tp[0]}")] for tp in t_panels
            ])
            await message.answer(
                f"🧪 <b>دریافت اشتراک تست رایگان</b>\n\n"
                f"👇 لطفاً سرور / پنل مورد نظر برای تست را انتخاب کنید:",
                reply_markup=kb
            )

# --- SHOP CALLBACKS ---
@dp.callback_query(F.data == "buypnl_back")
async def buy_panel_list_back(call: CallbackQuery):
    async with aiosqlite.connect(DB_NAME) as db:
        panels = await (await db.execute("SELECT DISTINCT p.id, p.name FROM panels p JOIN plans pl ON p.id = pl.panel_id")).fetchall()
    if not panels:
        await call.answer("❌ پنلی یافت نشد.", show_alert=True)
        return
    await call.answer()
    buttons = [[InlineKeyboardButton(text=f"🖥 {pn[1]}", callback_data=f"buypnl_{pn[0]}")] for pn in panels]
    await call.message.edit_text(
        "🌐 <b>انتخاب سرور / نوع پنل نمایندگی</b>\n\nلطفاً پنل مورد نظر خود را انتخاب کنید:",
        reply_markup=InlineKeyboardMarkup(inline_keyboard=buttons)
    )

@dp.callback_query(F.data.startswith("buypnl_"))
async def buy_select_panel_category(call: CallbackQuery):
    panel_id = int(call.data.split("_")[1])
    await _ensure_categories_migrated()
    async with aiosqlite.connect(DB_NAME) as db:
        pnl = await (await db.execute("SELECT name FROM panels WHERE id = ?", (panel_id,))).fetchone()
        cats = await (await db.execute("SELECT DISTINCT c.id, c.name FROM categories c JOIN plans p ON c.id = p.category_id WHERE p.panel_id = ? ORDER BY c.id ASC", (panel_id,))).fetchall()
        if not cats:
            cats = await (await db.execute("SELECT id, name FROM categories ORDER BY id ASC")).fetchall()
    if not pnl:
        await call.answer("❌ این پنل یافت نشد.", show_alert=True)
        return
    await call.answer()
    kb_rows = [[InlineKeyboardButton(text=c[1], callback_data=f"buycat_{panel_id}_{c[0]}")] for c in cats]
    kb_rows.append([InlineKeyboardButton(text="🔙 بازگشت به انتخاب پنل", callback_data="buypnl_back")])
    await call.message.edit_text(
        f"🖥 پنل انتخابی: <b>{pnl[0]}</b>\n\n👇 لطفاً دسته‌بندی اشتراک را انتخاب کنید:",
        reply_markup=InlineKeyboardMarkup(inline_keyboard=kb_rows)
    )

@dp.callback_query(F.data.startswith("buycat_"))
async def show_buy_category_plans(call: CallbackQuery):
    parts = call.data.split("_")
    panel_id = int(parts[1])
    cat_id = int(parts[2])
    async with aiosqlite.connect(DB_NAME) as db:
        pnl = await (await db.execute("SELECT name FROM panels WHERE id = ?", (panel_id,))).fetchone()
        cat = await (await db.execute("SELECT name FROM categories WHERE id = ?", (cat_id,))).fetchone()
        plans = await (await db.execute("SELECT id, title, price FROM plans WHERE panel_id = ? AND category_id = ?", (panel_id, cat_id))).fetchall()
    if not plans:
        await call.answer("❌ در حال حاضر پلنی در این دسته برای این پنل موجود نیست.", show_alert=True)
        return
    await call.answer()
    pnl_name = pnl[0] if pnl else "سرور"
    cat_title = cat[0] if cat else "دسته"
    buttons = [[InlineKeyboardButton(text=f"{p[1]} | {p[2]:,} تومان", callback_data=f"buyplan_{p[0]}_0")] for p in plans]
    buttons.append([InlineKeyboardButton(text="🔙 بازگشت به دسته‌بندی", callback_data=f"buypnl_{panel_id}")])
    await call.message.edit_text(
        f"🖥 <b>{pnl_name}</b> | <b>{cat_title}</b>\n\nجهت مشاهده جزئیات و خرید روی پلن کلیک کنید:",
        reply_markup=InlineKeyboardMarkup(inline_keyboard=buttons)
    )

@dp.callback_query(F.data.startswith("buyplan_"))
async def confirm_buy_plan(call: CallbackQuery):
    await call.answer()
    _, plan_id_s, pct_s = call.data.split("_")
    plan_id, disc_pct = int(plan_id_s), int(pct_s)
    async with aiosqlite.connect(DB_NAME) as db:
        plan = await (await db.execute("SELECT title, price, days, volume_gb, user_limit, panel_id, category_id FROM plans WHERE id = ?", (plan_id,))).fetchone()
        user = await (await db.execute("SELECT balance FROM users WHERE user_id = ?", (call.from_user.id,))).fetchone()
    if not plan: return
    final_price = int(plan[1] * (100 - disc_pct) / 100)
    disc_line = f"🎁 تخفیف اعمال‌شده: <b>{disc_pct}%</b>\n" if disc_pct > 0 else ""
    text = (
        f"📦 <b>مشخصات پنل انتخابی:</b>\n\n"
        f"🔹 نام پلن: <b>{plan[0]}</b>\n"
        f"⏳ تایم پنل: <b>{fmt_val(plan[2], 'روز')}</b>\n"
        f"📊 حجم پنل: <b>{fmt_val(plan[3], 'گیگابایت')}</b>\n"
        f"👥 محدودیت یوزر: <b>{fmt_val(plan[4], 'کاربر')}</b>\n"
        f"〰️〰️〰️〰️〰️\n"
        f"{disc_line}"
        f"💳 مبلغ قابل پرداخت: <b>{final_price:,} تومان</b>\n"
        f"💰 موجودی فعلی شما: {user[0]:,} تومان\n\n"
        f"👇 <b>نحوه انتخاب نام کاربری (Username) پنل را مشخص کنید:</b>"
    )
    kb = InlineKeyboardMarkup(inline_keyboard=[
        [InlineKeyboardButton(text="✍️ وارد کردن نام کاربری دلخواه", callback_data=f"uname_custom_{plan_id}_{disc_pct}")],
        [InlineKeyboardButton(text="🎲 ساخت خودکار (تصادفی)", callback_data=f"uname_auto_{plan_id}_{disc_pct}")],
        [InlineKeyboardButton(text="🎁 اعمال کد تخفیف", callback_data=f"apply_disc_{plan_id}")],
        [InlineKeyboardButton(text="🔙 بازگشت به لیست پلن‌ها", callback_data=f"buycat_{plan[5]}_{plan[6]}")]
    ])
    await call.message.edit_text(text, reply_markup=kb)

@dp.callback_query(F.data.startswith("apply_disc_"))
async def ask_buyer_disc(call: CallbackQuery, state: FSMContext):
    await call.answer()
    plan_id = int(call.data.split("_")[2])
    await state.update_data(plan_id=plan_id)
    await call.message.edit_text("🎁 <b>کد تخفیف</b> خود را وارد کنید:")
    await state.set_state(BuyUserState.discount_code)

@dp.message(BuyUserState.discount_code)
async def check_buyer_disc(message: Message, state: FSMContext):
    code = message.text.strip().upper()
    data = await state.get_data()
    plan_id = data["plan_id"]
    async with aiosqlite.connect(DB_NAME) as db:
        await _cleanup_expired_discounts(db)
        d = await (await db.execute("SELECT percent, max_uses, used_count, expires_at, target_type FROM discounts WHERE code = ?", (code,))).fetchone()
        now_str = datetime.now().strftime("%Y-%m-%d %H:%M")
        is_exp = bool(d and d[3] and str(d[3]).strip() and str(d[3]).strip() <= now_str)
        is_wrong = bool(d and d[4] not in (None, "", "all", "panel"))
        if not d or int(d[2]) >= int(d[1]) or is_exp or is_wrong:
            if d and (int(d[2]) >= int(d[1]) or is_exp):
                await db.execute("DELETE FROM discounts WHERE code = ?", (code,))
                await db.commit()
            await message.answer("❌ کد تخفیف نامعتبر، منقضی شده یا مخصوص این بخش نیست.")
            await state.clear()
            return
        await db.execute("DELETE FROM discounts WHERE code = ?", (code,)) if int(d[2]) + 1 >= int(d[1]) else await db.execute("UPDATE discounts SET used_count = used_count + 1 WHERE code = ?", (code,))
        await db.commit()
    await state.clear()
    kb = InlineKeyboardMarkup(inline_keyboard=[
        [InlineKeyboardButton(text="✍️ وارد کردن نام کاربری دلخواه", callback_data=f"uname_custom_{plan_id}_{d[0]}")],
        [InlineKeyboardButton(text="🎲 ساخت خودکار (تصادفی)", callback_data=f"uname_auto_{plan_id}_{d[0]}")]
    ])
    await message.answer(f"✅ کد تخفیف <b>{d[0]}%</b> اعمال شد! حالا نحوه انتخاب نام کاربری را بزنید:", reply_markup=kb)

@dp.callback_query(F.data.startswith("uname_custom_"))
async def ask_custom_uname(call: CallbackQuery, state: FSMContext):
    _, _, plan_id_s, pct_s = call.data.split("_")
    plan_id, disc_pct = int(plan_id_s), int(pct_s)
    async with aiosqlite.connect(DB_NAME) as db:
        plan = await (await db.execute("SELECT price FROM plans WHERE id = ?", (plan_id,))).fetchone()
        user = await (await db.execute("SELECT balance FROM users WHERE user_id = ?", (call.from_user.id,))).fetchone()
    final_price = int(plan[0] * (100 - disc_pct) / 100)
    if user[0] < final_price:
        await call.answer("❌ موجودی حساب شما کافی نیست! ابتدا حساب را شارژ کنید.", show_alert=True)
        return
    await call.answer()
    await state.update_data(plan_id=plan_id, disc_pct=disc_pct)
    await call.message.edit_text("✍️ <b>نام کاربری (Username) دلخواه</b> خود را به انگلیسی وارد کنید (حداقل ۳ حرف):\nمثال: <code>ali_vpn</code>")
    await state.set_state(BuyUserState.custom_username)

@dp.message(BuyUserState.custom_username)
async def receive_custom_uname(message: Message, state: FSMContext):
    data = await state.get_data()
    custom_u = message.text.strip()
    if (not custom_u.isalnum() and "_" not in custom_u) or len(custom_u) < 3:
        await message.answer("❌ نام کاربری نامعتبر است! فقط حروف انگلیسی و اعداد مجاز است:")
        return
    await state.clear()
    await execute_panel_purchase(message, message.from_user.id, data["plan_id"], custom_u, data.get("disc_pct", 0))

@dp.callback_query(F.data.startswith("uname_auto_"))
async def run_auto_uname(call: CallbackQuery):
    _, _, plan_id_s, pct_s = call.data.split("_")
    await call.answer()
    await execute_panel_purchase(call.message, call.from_user.id, int(plan_id_s), None, int(pct_s), is_edit=True)

async def execute_panel_purchase(msg_obj, user_id, plan_id, custom_username, disc_pct=0, is_edit=False):
    async with aiosqlite.connect(DB_NAME) as db:
        plan = await (await db.execute("SELECT title, price, panel_id, days, volume_gb, user_limit FROM plans WHERE id = ?", (plan_id,))).fetchone()
        user = await (await db.execute("SELECT balance FROM users WHERE user_id = ?", (user_id,))).fetchone()
        panel = await (await db.execute("SELECT name, panel_type, url, username, password FROM panels WHERE id = ?", (plan[2],))).fetchone()

        final_price = int(plan[1] * (100 - disc_pct) / 100)
        if not panel:
            await msg_obj.answer("❌ پنل متصل به این پلن یافت نشد!")
            return
        if user[0] < final_price:
            await msg_obj.answer("❌ موجودی حساب شما کافی نیست!")
            return

        wait_txt = "⏳ <b>در حال ساخت پنل اختصاصی شما در سرور... لطفاً صبر کنید.</b>"
        status_msg = await (msg_obj.edit_text(wait_txt) if is_edit else msg_obj.answer(wait_txt))

        ok, res = await create_reseller_admin(
            panel_type=panel[1], base_url=panel[2], sudo_user=panel[3], sudo_pass=panel[4],
            days=plan[3], volume_gb=plan[4], user_limit=plan[5], custom_username=custom_username
        )

        if not ok:
            await status_msg.edit_text(f"❌ <b>خطا در ساخت پنل:</b>\n<code>{res}</code>\n\nمبلغی از حساب شما کسر نشد.")
            return

        new_balance = user[0] - final_price
        await db.execute("UPDATE users SET balance = ? WHERE user_id = ?", (new_balance, user_id))
        order_details = (
            f"📌 پنل: <b>{panel[0]}</b> ({plan[0]})\n"
            f"🌐 آدرس ورود: <code>{panel[2]}</code>\n"
            f"👤 نام کاربری اختصاصی: <code>{res['username']}</code>\n"
            f"🔑 رمز عبور اختصاصی: <code>{res['password']}</code>\n"
            f"⏳ تایم: {fmt_val(plan[3], 'روز')} | 📊 حجم: {fmt_val(plan[4], 'گیگ')} | 👥 یوزر: {fmt_val(plan[5], 'کاربر')}"
        )
        exp_ts = int(time.time()) + (int(plan[3]) * 86400) if int(plan[3]) > 0 else 0
        cur_ord = await db.execute(
            "INSERT INTO orders (user_id, plan_id, panel_id, admin_username, admin_password, price_paid, expire_ts, details) VALUES (?, ?, ?, ?, ?, ?, ?, ?)",
            (user_id, plan_id, plan[2], res["username"], res["password"], final_price, exp_ts, order_details)
        )
        new_oid = cur_ord.lastrowid
        await db.commit()

    p_txt, p_kb = await build_smart_panel_card(new_oid, user_id)
    await status_msg.edit_text(f"🎉 <b>پنل اختصاصی شما با موفقیت ساخته شد!</b>\n💰 موجودی باقیمانده: <b>{new_balance:,} تومان</b>\n\n{p_txt}", reply_markup=p_kb)
    log_txt = f"🔔 <b>فروش موفق!</b>\n👤 خریدار: <code>{user_id}</code>\n💳 مبلغ: {final_price:,} ت\n{order_details}"
    await send_log(log_txt)
    for admin in config.get_cfg()["ADMINS"]:
        try:
            await bot.send_message(admin, log_txt)
        except Exception: pass

# ================= CUSTOMER PANEL MANAGEMENT =================
@dp.callback_query(F.data == "back_orders_list")
async def back_to_orders_list(call: CallbackQuery, state: FSMContext):
    await state.clear()
    await call.answer()
    orders = await get_synced_user_orders(call.from_user.id)
    if not orders:
        await call.message.edit_text("📊 شما هیچ پنل فعالی ندارید.")
        return
    kb = [[InlineKeyboardButton(text=f"📦 {o[1]}", callback_data=f"view_ord_{o[0]}")] for o in orders]
    await call.message.edit_text("🛍 <b>اشتراک‌های خریداری‌شده توسط شما</b>\n👤 برای مشاهده اطلاعات روی نام کاربری کلیک کنید:", reply_markup=InlineKeyboardMarkup(inline_keyboard=kb))

@dp.callback_query(F.data.startswith("view_ord_"))
async def view_single_order(call: CallbackQuery):
    await call.answer("🔄 بروزرسانی شد")
    oid = int(call.data.split("_")[2])
    txt, kb = await build_smart_panel_card(oid, call.from_user.id)
    if not txt:
        await call.message.edit_text("❌ این پنل یافت نشد.")
        return
    try:
        await call.message.edit_text(txt, reply_markup=kb)
    except Exception:
        pass

@dp.callback_query(F.data.startswith("tog_ord_"))
async def toggle_customer_panel(call: CallbackQuery):
    parts = call.data.split("_")
    oid, ban_flag = int(parts[2]), (parts[3] == "1")
    async with aiosqlite.connect(DB_NAME) as db:
        o = await (await db.execute("SELECT panel_id, admin_username FROM orders WHERE id = ? AND user_id = ?", (oid, call.from_user.id))).fetchone()
        if not o:
            return
        panel = await (await db.execute("SELECT url, username, password FROM panels WHERE id = ?", (o[0],))).fetchone()
    if panel:
        await set_reseller_ban(panel[0], panel[1], panel[2], o[1], ban_flag)
    await call.answer("🔴 پنل خاموش شد." if ban_flag else "🟢 پنل روشن شد.")
    txt, kb = await build_smart_panel_card(oid, call.from_user.id)
    if txt:
        try:
            await call.message.edit_text(txt, reply_markup=kb)
        except Exception:
            pass

@dp.callback_query(F.data.startswith("tr_ord_"))
async def start_transfer_panel(call: CallbackQuery, state: FSMContext):
    await call.answer()
    oid = int(call.data.split("_")[2])
    await state.update_data(oid=oid)
    kb = InlineKeyboardMarkup(inline_keyboard=[
        [InlineKeyboardButton(text="🔙 بازگشت به پنل", callback_data=f"view_ord_{oid}")]
    ])
    await call.message.edit_text(
        "👤 <b>ایدی عددی فردی که قصد انتقال سرویس به آن را دارید وارد کنید</b>",
        reply_markup=kb
    )
    await state.set_state(TransferPanelState.target_uid)

@dp.message(TransferPanelState.target_uid)
async def execute_transfer_panel(message: Message, state: FSMContext):
    raw = (message.text or "").strip()
    data = await state.get_data()
    oid = data.get("oid")
    kb_back = InlineKeyboardMarkup(inline_keyboard=[
        [InlineKeyboardButton(text="🔙 بازگشت به پنل", callback_data=f"view_ord_{oid}")]
    ])
    if not raw.isdigit():
        await message.answer("❌ لطفاً آیدی عددی معتبر (فقط عدد) وارد کنید:", reply_markup=kb_back)
        return

    target_uid = int(raw)
    sender_uid = message.from_user.id
    if target_uid == sender_uid:
        await message.answer("❌ نمی‌توانید پنل را به خودتان منتقل کنید! آیدی کاربر دیگری را وارد کنید:", reply_markup=kb_back)
        return

    async with aiosqlite.connect(DB_NAME) as db:
        target_u = await (await db.execute("SELECT user_id, full_name FROM users WHERE user_id = ?", (target_uid,))).fetchone()
        if not target_u:
            await message.answer("❌ کاربری با این آیدی عددی در ربات عضو نیست! کاربر مقصد ابتدا باید ربات را استارت کند:", reply_markup=kb_back)
            return

        o = await (await db.execute("SELECT admin_username, admin_password FROM orders WHERE id = ? AND user_id = ?", (oid, sender_uid))).fetchone()
        if not o:
            await state.clear()
            await message.answer("❌ این پنل دیگر در اختیار شما نیست.")
            return

        await db.execute("UPDATE orders SET user_id = ? WHERE id = ?", (target_uid, oid))
        await db.commit()

    await state.clear()
    NAV_STACK[sender_uid] = ["main"]
    await send_log(f"📥 <b>انتقال مالکیت پنل</b>\n🖥 پنل: <code>{o[0]}</code>\n👤 از: <code>{sender_uid}</code>\n👤 به: <code>{target_uid}</code>")

    try:
        p_txt, p_kb = await build_smart_panel_card(oid, target_uid)
        await bot.send_message(
            target_uid,
            f"🎁 <b>یک پنل نمایندگی به شما منتقل شد!</b>\n👤 از طرف کاربر: <code>{sender_uid}</code>\n\n{p_txt}",
            reply_markup=p_kb
        )
    except Exception:
        pass

    await message.answer(
        f"✅ مالکیت پنل <code>{o[0]}</code> با موفقیت به کاربر <b>{target_u[1]}</b> (<code>{target_uid}</code>) منتقل شد.",
        reply_markup=main_menu(sender_uid)
    )

@dp.callback_query(F.data.startswith("chpass_ord_"))
async def ask_new_panel_pass(call: CallbackQuery, state: FSMContext):
    await call.answer()
    oid = int(call.data.split("_")[2])
    await state.update_data(oid=oid)
    kb = InlineKeyboardMarkup(inline_keyboard=[
        [InlineKeyboardButton(text="🎲 ساخت خودکار رمز عبور جدید", callback_data=f"autopass_ord_{oid}")],
        [InlineKeyboardButton(text="🔙 انصراف", callback_data=f"view_ord_{oid}")]
    ])
    await call.message.edit_text(
        "🔑 <b>رمز عبور جدید</b> برای پنل را وارد کنید (حداقل ۱۲ کاراکتر شامل حروف انگلیسی، عدد و @ یا #) یا روی دکمه ساخت خودکار بزنید:",
        reply_markup=kb
    )
    await state.set_state(ChangePassState.new_pass)

@dp.callback_query(F.data.startswith("autopass_ord_"))
async def auto_gen_panel_pass(call: CallbackQuery, state: FSMContext):
    await state.clear()
    oid = int(call.data.split("_")[2])
    raw = list(
        ''.join(random.choices(string.ascii_uppercase, k=4))
        + ''.join(random.choices(string.ascii_lowercase, k=5))
        + ''.join(random.choices(string.digits, k=3))
        + ''.join(random.choices("@#$!", k=2))
    )
    random.shuffle(raw)
    new_p = ''.join(raw)

    async with aiosqlite.connect(DB_NAME) as db:
        o = await (await db.execute("SELECT panel_id, admin_username, details FROM orders WHERE id = ? AND user_id = ?", (oid, call.from_user.id))).fetchone()
        if not o:
            await call.answer("❌ پنل یافت نشد.", show_alert=True)
            return
        panel = await (await db.execute("SELECT url, username, password FROM panels WHERE id = ?", (o[0],))).fetchone()

    ok, msg = await change_reseller_password(panel[0], panel[1], panel[2], o[1], new_p)
    if not ok:
        await call.answer(f"❌ {msg}", show_alert=True)
        return

    lines = (o[2] or "").splitlines()
    new_lines = [f"🔑 رمز عبور اختصاصی: <code>{new_p}</code>" if "رمز عبور" in ln else ln for ln in lines]
    async with aiosqlite.connect(DB_NAME) as db:
        await db.execute("UPDATE orders SET admin_password = ?, details = ? WHERE id = ?", (new_p, "\n".join(new_lines), oid))
        await db.commit()

    await call.answer("✅ رمز عبور جدید ساخته و اعمال شد.")
    txt, kb = await build_smart_panel_card(oid, call.from_user.id)
    if txt:
        await call.message.edit_text(txt, reply_markup=kb)

@dp.message(ChangePassState.new_pass)
async def save_new_panel_pass(message: Message, state: FSMContext):
    new_p = (message.text or "").strip()
    if len(new_p) < 12:
        await message.answer("❌ رمز عبور باید حداقل ۱۲ کاراکتر باشد! دوباره وارد کنید:")
        return
    data = await state.get_data()
    oid = data["oid"]
    async with aiosqlite.connect(DB_NAME) as db:
        o = await (await db.execute("SELECT panel_id, admin_username, details FROM orders WHERE id = ?", (oid,))).fetchone()
        panel = await (await db.execute("SELECT url, username, password FROM panels WHERE id = ?", (o[0],))).fetchone()
    ok, msg = await change_reseller_password(panel[0], panel[1], panel[2], o[1], new_p)
    if not ok:
        await message.answer(f"❌ {msg}")
        return
    lines = (o[2] or "").splitlines()
    new_lines = [f"🔑 رمز عبور اختصاصی: <code>{new_p}</code>" if "رمز عبور" in ln else ln for ln in lines]
    async with aiosqlite.connect(DB_NAME) as db:
        await db.execute("UPDATE orders SET admin_password = ?, details = ? WHERE id = ?", (new_p, "\n".join(new_lines), oid))
        await db.commit()
    await state.clear()
    txt, kb = await build_smart_panel_card(oid, message.from_user.id)
    if txt:
        await message.answer(txt, reply_markup=kb)
    else:
        await message.answer(f"✅ رمز عبور پنل <code>{o[1]}</code> با موفقیت به <code>{new_p}</code> تغییر یافت!")

@dp.callback_query(F.data.startswith("del_ord_ask_"))
async def confirm_del_order(call: CallbackQuery):
    await call.answer()
    oid = int(call.data.split("_")[3])
    kb = InlineKeyboardMarkup(inline_keyboard=[
        [InlineKeyboardButton(text="✅ بله، حذف شود", callback_data=f"del_ord_yes_{oid}"),
         InlineKeyboardButton(text="❌ انصراف", callback_data=f"view_ord_{oid}")]
    ])
    await call.message.edit_text("⚠️ آیا از حذف کامل این پنل مطمئن هستید؟", reply_markup=kb)

@dp.callback_query(F.data.startswith("del_ord_yes_"))
async def execute_del_order(call: CallbackQuery):
    await call.answer()
    oid = int(call.data.split("_")[3])
    async with aiosqlite.connect(DB_NAME) as db:
        o = await (await db.execute("SELECT panel_id, admin_username FROM orders WHERE id = ? AND user_id = ?", (oid, call.from_user.id))).fetchone()
        if o:
            panel = await (await db.execute("SELECT url, username, password FROM panels WHERE id = ?", (o[0],))).fetchone()
            if panel:
                await delete_reseller_admin_hard(panel[0], panel[1], panel[2], o[1])
            await db.execute("DELETE FROM orders WHERE id = ?", (oid,))
            await db.commit()
    await call.message.edit_text("🗑 پنل با موفقیت حذف شد.")

# ================= TEST SUBSCRIPTION =================
@dp.callback_query(F.data.startswith("test_sel_pnl_"))
async def test_selected_panel_mode(call: CallbackQuery):
    tpid = int(call.data.split("_")[3])
    cfg = config.get_cfg()
    def_h = int(cfg.get("TEST_HOURS", 24))
    def_v = int(cfg.get("TEST_VOLUME_GB", 1))
    async with aiosqlite.connect(DB_NAME) as db:
        pnl = await (await db.execute(
            "SELECT name, COALESCE(test_hours, ?), COALESCE(test_volume_gb, ?) FROM panels WHERE id = ? AND COALESCE(test_enabled, 0) = 1",
            (def_h, def_v, tpid)
        )).fetchone()
    if not pnl:
        await call.answer("❌ این پنل دیگر برای تست فعال نیست.", show_alert=True)
        return
    await call.answer()
    kb = InlineKeyboardMarkup(inline_keyboard=[
        [InlineKeyboardButton(text="✍️ وارد کردن نام دلخواه", callback_data=f"test_uname_custom_{tpid}")],
        [InlineKeyboardButton(text="🎲 ساخت خودکار تست", callback_data=f"test_uname_auto_{tpid}")]
    ])
    await call.message.edit_text(
        f"🧪 <b>مشخصات اشتراک تست رایگان ({pnl[0]}):</b>\n"
        f"⏳ تایم: {fmt_val(pnl[1], 'ساعت')} | 📊 حجم: {fmt_val(pnl[2], 'گیگ')}\n\n"
        f"نحوه ساخت را انتخاب کنید:",
        reply_markup=kb
    )

@dp.callback_query(F.data.startswith("test_uname_custom"))
async def ask_test_custom_u(call: CallbackQuery, state: FSMContext):
    await call.answer()
    parts = call.data.split("_")
    tpid = int(parts[3]) if len(parts) > 3 else int(config.get_cfg().get("TEST_PANEL_ID", 0))
    await state.update_data(test_panel_id=tpid)
    await call.message.edit_text("✍️ نام دلخواه خود را به انگلیسی برای اکانت تست وارد کنید:")
    await state.set_state(TestUserState.custom_username)

@dp.message(TestUserState.custom_username)
async def run_test_custom_u(message: Message, state: FSMContext):
    cu = message.text.strip()
    if (not cu.isalnum() and "_" not in cu) or len(cu) < 3:
        await message.answer("❌ فقط حروف انگلیسی و اعداد مجاز است:")
        return
    data = await state.get_data()
    tpid = int(data.get("test_panel_id") or config.get_cfg().get("TEST_PANEL_ID", 0))
    await state.clear()
    await execute_test_creation(message, message.from_user.id, cu, panel_id=tpid)

@dp.callback_query(F.data.startswith("test_uname_auto"))
async def run_test_auto_u(call: CallbackQuery):
    await call.answer()
    parts = call.data.split("_")
    tpid = int(parts[3]) if len(parts) > 3 else int(config.get_cfg().get("TEST_PANEL_ID", 0))
    await execute_test_creation(call.message, call.from_user.id, None, is_edit=True, panel_id=tpid)

async def execute_test_creation(msg_obj, user_id, custom_username, is_edit=False, panel_id=0):
    cfg = config.get_cfg()
    def_h = int(cfg.get("TEST_HOURS", 24))
    def_v = int(cfg.get("TEST_VOLUME_GB", 1))
    target_pid = panel_id or int(cfg.get("TEST_PANEL_ID", 0))
    async with aiosqlite.connect(DB_NAME) as db:
        panel = await (await db.execute(
            "SELECT name, panel_type, url, username, password, COALESCE(test_hours, ?), COALESCE(test_volume_gb, ?) FROM panels WHERE id = ?",
            (def_h, def_v, target_pid)
        )).fetchone()
    if not panel:
        await msg_obj.answer("❌ پنل تست در تنظیمات یافت نشد.")
        return

    th, tv = panel[5], panel[6]
    wait_txt = "⏳ <b>در حال ساخت لینک تست...</b>"
    smsg = await (msg_obj.edit_text(wait_txt) if is_edit else msg_obj.answer(wait_txt))

    ok, res = await create_test_sub_user(
        base_url=panel[2], sudo_user=panel[3], sudo_pass=panel[4],
        hours=th, volume_gb=tv, custom_username=custom_username
    )
    if not ok:
        await smsg.edit_text(f"❌ خطا در ساخت لینک تست:\n<code>{res}</code>")
        return

    async with aiosqlite.connect(DB_NAME) as db:
        await db.execute("UPDATE users SET used_test = 1 WHERE user_id = ?", (user_id,))
        await db.commit()

    await smsg.edit_text(
        f"✅ <b>لینک اشتراک تست رایگان شما آماده شد!</b>\n\n"
        f"🖥 سرور: <b>{panel[0]}</b>\n"
        f"👤 شناسه: <code>{res['username']}</code>\n"
        f"⏳ اعتبار: {fmt_val(th, 'ساعت')} | 📊 حجم: {fmt_val(tv, 'گیگ')}\n\n"
        f"🔗 <b>لینک سابسکریپشن (برای کپی لمس کنید):</b>\n"
        f"<code>{res['sub_url']}</code>"
    )

# ================= BACKGROUND EXPIRY WATCHER =================
async def expiry_watcher():
    while True:
        try:
            now_ts = int(time.time())
            grace_sec = 2 * 86400
            async with aiosqlite.connect(DB_NAME) as db:
                rows = await (await db.execute(
                    "SELECT id, user_id, panel_id, admin_username, expire_ts, is_expired, COALESCE(expired_at, 0) FROM orders WHERE admin_username != ''"
                )).fetchall()

                for oid, uid, pid, adm_u, exp_ts, is_exp, exp_at in rows:
                    panel = await (await db.execute("SELECT url, username, password FROM panels WHERE id = ?", (pid,))).fetchone()
                    if not panel:
                        await db.execute("DELETE FROM orders WHERE id = ?", (oid,))
                        await db.commit()
                        continue

                    ok, info = await get_reseller_info(panel[0], panel[1], panel[2], adm_u)
                    if not ok:
                        if "NOT_FOUND_IN_PANEL" in str(info):
                            await db.execute("DELETE FROM orders WHERE id = ?", (oid,))
                            await db.commit()
                        continue

                    vol_empty = False
                    if isinstance(info, dict):
                        tot_g = float(info.get("total_gb", 0) or 0)
                        used_g = float(info.get("used_gb", 0) or 0)
                        if tot_g > 0 and used_g >= tot_g:
                            vol_empty = True

                    time_empty = bool(exp_ts and exp_ts > 0 and exp_ts <= now_ts)

                    if is_exp == 0 and (time_empty or vol_empty):
                        await disable_reseller_admin(panel[0], panel[1], panel[2], adm_u)
                        await db.execute("UPDATE orders SET is_expired = 1, expired_at = ? WHERE id = ?", (now_ts, oid))
                        await db.commit()
                        try:
                            await bot.send_message(
                                uid,
                                f"⚠️ <b>پایان اعتبار یا حجم پنل!</b>\n"
                                f"پنل <code>{adm_u}</code> غیرفعال شد. تا <b>۲ روز (۴۸ ساعت)</b> فرصت دارید آن را تمدید کنید؛ در غیر این صورت به صورت خودکار حذف خواهد شد."
                            )
                        except Exception:
                            pass
                    elif is_exp == 1:
                        base_off = exp_at if exp_at > 0 else (exp_ts if exp_ts > 0 else now_ts)
                        if (now_ts - base_off) >= grace_sec:
                            await delete_reseller_admin_hard(panel[0], panel[1], panel[2], adm_u)
                            await db.execute("DELETE FROM orders WHERE id = ?", (oid,))
                            await db.commit()
                            try:
                                await bot.send_message(
                                    uid,
                                    f"🗑 <b>حذف خودکار پنل منقضی‌شده</b>\n"
                                    f"مهلت ۲ روزه تمدید پنل <code>{adm_u}</code> به پایان رسید و پنل به صورت کامل حذف شد."
                                )
                            except Exception:
                                pass
        except Exception:
            pass
        await asyncio.sleep(300)


@dp.callback_query(F.data == "fx_btn_color_hub")
async def _direct_open_color_hub(call: CallbackQuery):
    try:
        cfg = _safe_cfg()
        gcol = _get_gcol_fix()
        st_map = dict(cfg.get("BTN_COLOR_STYLES") or {})
        g_lbl = {"green": "🟢 کلاً سبز", "blue": "🔵 کلاً آبی", "red": "🔴 کلاً قرمز"}.get(gcol, "⚪️ عادی")
        rows = [
            [_styled_btn("🟢 کلاً سبز", callback_data="fx_call_green", color="green"),
             _styled_btn("🔵 کلاً آبی", callback_data="fx_call_blue", color="blue")],
            [_styled_btn("🔴 کلاً قرمز", callback_data="fx_call_red", color="red"),
             InlineKeyboardButton(text="⚪️ حالت عادی", callback_data="fx_call_none")]
        ]
        for k, lbl in _MENU_BTNS_FIXED:
            t = cfg.get(k, lbl)
            c = st_map.get(k, gcol)
            ico = {"red": "🔴", "blue": "🔵", "green": "🟢"}.get(c, "⚪️")
            rows.append([InlineKeyboardButton(text=f"{ico} {t}", callback_data=f"fx_csel_{k}")])
        rows.append([InlineKeyboardButton(text="🔙 بازگشت به تنظیمات دکمه‌ها", callback_data="fx_back_btn_set")])
        await call.answer()
        await call.message.edit_text(
            f"🎨 <b>تنظیم رنگ دکمه‌ها (ButtonStyle)</b>\nحالت فعلی: <b>{g_lbl}</b>",
            reply_markup=InlineKeyboardMarkup(inline_keyboard=rows)
        )
    except Exception as e:
        await call.answer(f"ERR: {str(e)[:120]}", show_alert=True)

@dp.callback_query(F.data == "fx_btn_mode_hub")
async def _direct_open_mode_hub(call: CallbackQuery):
    try:
        cfg = _safe_cfg()
        modes = _get_modes_fix()
        rows = []
        for k, lbl in _MENU_BTNS_FIXED:
            t = cfg.get(k, lbl)
            m_ico = "💠 شیشه‌ای" if modes.get(k) == "inline" else "⌨️ کیبورد"
            rows.append([InlineKeyboardButton(text=f"{t} ← {m_ico}", callback_data=f"fx_mtog_{k}")])
        rows.append([
            InlineKeyboardButton(text="⌨️ همه کیبورد", callback_data="fx_mall_reply"),
            InlineKeyboardButton(text="💠 همه شیشه‌ای", callback_data="fx_mall_inline")
        ])
        rows.append([InlineKeyboardButton(text="🔙 بازگشت به تنظیمات دکمه‌ها", callback_data="fx_back_btn_set")])
        await call.answer()
        await call.message.edit_text(
            "🎛 <b>تنظیم نوع دکمه‌ها (کیبورد متنی / شیشه‌ای):</b>",
            reply_markup=InlineKeyboardMarkup(inline_keyboard=rows)
        )
    except Exception as e:
        await call.answer(f"ERR: {str(e)[:120]}", show_alert=True)





async def main():
    await init_db()
    await _ensure_categories_migrated()
    asyncio.create_task(expiry_watcher())


    asyncio.create_task(_github_update_watcher(bot))
    await dp.start_polling(bot)




# --- BTN_COLOR_MODE_FIX ---
_STYLE_MAP = {
    "red": "danger",
    "danger": "danger",
    "blue": "primary",
    "primary": "primary",
    "green": "success",
    "success": "success",
}

def _get_btn_style(cfg, bkey):
    st_map = dict(cfg.get("BTN_COLOR_STYLES") or {})
    col = st_map.get(bkey) or cfg.get("GLOBAL_BTN_STYLE") or "none"
    return _STYLE_MAP.get(col)

def _mk_rbtn(cfg, bkey, label):
    st = _get_btn_style(cfg, bkey)
    if st:
        try:
            return KeyboardButton(text=label, style=st)
        except Exception:
            pass
    return KeyboardButton(text=label)

def _mk_ibtn(cfg, bkey, label, cb):
    st = _get_btn_style(cfg, bkey)
    if st:
        try:
            return InlineKeyboardButton(text=label, callback_data=cb, style=st)
        except Exception:
            pass
    return InlineKeyboardButton(text=label, callback_data=cb)


_MENU_BTNS_FIXED = [
    ("BTN_BUY", "🛍 خرید پنل نمایندگی"),
    ("BTN_MANAGE", "📊 مدیریت پنل"),
    ("BTN_CHARGE", "💸 شارژ حساب"),
    ("BTN_TARIFF", "💰 تعرفه ها"),
    ("BTN_SUPPORT", "☎️ پشتیبانی"),
    ("BTN_PROFILE", "👤 حساب کاربری"),
    ("BTN_HELP", "🧩 راهنما"),
    ("BTN_REF", "👥 زیرمجموعه‌گیری"),
    ("BTN_TEST", "🧪 دریافت پنل تست"),
]

def _safe_cfg():
    try:
        c = config.get_cfg()
        return c if isinstance(c, dict) else {}
    except Exception:
        return {}

def _safe_save(c):
    try:
        config.save_cfg(c)
    except Exception:
        pass

def _get_gcol_fix():
    return _safe_cfg().get("GLOBAL_BTN_STYLE", "none")

def _set_gcol_fix(col_val):
    cfg = _safe_cfg()
    cfg["GLOBAL_BTN_STYLE"] = col_val if col_val in ("red", "blue", "green", "none") else "none"
    st = dict(cfg.get("BTN_COLOR_STYLES") or {})
    for k, _ in _MENU_BTNS_FIXED:
        st[k] = cfg["GLOBAL_BTN_STYLE"]
    cfg["BTN_COLOR_STYLES"] = st
    _safe_save(cfg)

def _get_modes_fix():
    cfg = _safe_cfg()
    m = dict(cfg.get("BTN_DISPLAY_MODES") or {})
    for k, _ in _MENU_BTNS_FIXED:
        m.setdefault(k, "reply")
    return m

def _set_mode_fix(bkey, mval):
    cfg = _safe_cfg()
    m = dict(cfg.get("BTN_DISPLAY_MODES") or {})
    m[bkey] = "inline" if mval == "inline" else "reply"
    cfg["BTN_DISPLAY_MODES"] = m
    _safe_save(cfg)

def _btn_set_kb_fix():
    cfg = _safe_cfg()
    return InlineKeyboardMarkup(inline_keyboard=[
        [InlineKeyboardButton(text=f"1. {cfg.get('BTN_BUY', '🛍 خرید پنل نمایندگی')}", callback_data="ebtn_BTN_BUY"),
         InlineKeyboardButton(text=f"2. {cfg.get('BTN_MANAGE', '📊 مدیریت پنل')}", callback_data="ebtn_BTN_MANAGE")],
        [InlineKeyboardButton(text=f"3. {cfg.get('BTN_CHARGE', '💸 شارژ حساب')}", callback_data="ebtn_BTN_CHARGE"),
         InlineKeyboardButton(text=f"4. {cfg.get('BTN_TARIFF', '💰 تعرفه ها')}", callback_data="ebtn_BTN_TARIFF")],
        [InlineKeyboardButton(text=f"5. {cfg.get('BTN_SUPPORT', '☎️ پشتیبانی')}", callback_data="ebtn_BTN_SUPPORT"),
         InlineKeyboardButton(text=f"6. {cfg.get('BTN_PROFILE', '👤 حساب کاربری')}", callback_data="ebtn_BTN_PROFILE")],
        [InlineKeyboardButton(text=f"7. {cfg.get('BTN_HELP', '🧩 راهنما')}", callback_data="ebtn_BTN_HELP"),
         InlineKeyboardButton(text=f"8. {cfg.get('BTN_REF', '👥 زیرمجموعه‌گیری')}", callback_data="ebtn_BTN_REF")],
        [InlineKeyboardButton(text=f"9. {cfg.get('BTN_TEST', '🧪 دریافت پنل تست')}", callback_data="ebtn_BTN_TEST")],
        [InlineKeyboardButton(text="🎨 رنگ / نشانگر دکمه‌ها", callback_data="fx_btn_color_hub"),
         InlineKeyboardButton(text="🎛 نوع دکمه‌ها (متنی / شیشه‌ای)", callback_data="fx_btn_mode_hub")]
    ])

async def _render_color_hub(call: CallbackQuery):
    cfg = _safe_cfg()
    gcol = _get_gcol_fix()
    st_map = dict(cfg.get("BTN_COLOR_STYLES") or {})
    g_lbl = {"green": "🟢 کلاً سبز", "blue": "🔵 کلاً آبی", "red": "🔴 کلاً قرمز"}.get(gcol, "⚪️ عادی")
    rows = [
        [_styled_btn("🟢 کلاً سبز", callback_data="fx_call_green", color="green"),
         _styled_btn("🔵 کلاً آبی", callback_data="fx_call_blue", color="blue")],
        [_styled_btn("🔴 کلاً قرمز", callback_data="fx_call_red", color="red"),
         InlineKeyboardButton(text="⚪️ حالت عادی", callback_data="fx_call_none")]
    ]
    for k, lbl in _MENU_BTNS_FIXED:
        t = cfg.get(k, lbl)
        c = st_map.get(k, gcol)
        ico = {"red": "🔴", "blue": "🔵", "green": "🟢"}.get(c, "⚪️")
        rows.append([InlineKeyboardButton(text=f"{ico} {t}", callback_data=f"fx_csel_{k}")])
    rows.append([InlineKeyboardButton(text="🔙 بازگشت به تنظیمات دکمه‌ها", callback_data="fx_back_btn_set")])
    await call.message.edit_text(
        f"🎨 <b>تنظیم رنگ دکمه‌ها (ButtonStyle)</b>\nحالت فعلی: <b>{g_lbl}</b>",
        reply_markup=InlineKeyboardMarkup(inline_keyboard=rows)
    )

async def _render_mode_hub(call: CallbackQuery):
    cfg = _safe_cfg()
    modes = _get_modes_fix()
    rows = []
    for k, lbl in _MENU_BTNS_FIXED:
        t = cfg.get(k, lbl)
        m_ico = "💠 شیشه‌ای" if modes.get(k) == "inline" else "⌨️ کیبورد"
        rows.append([InlineKeyboardButton(text=f"{t} ← {m_ico}", callback_data=f"fx_mtog_{k}")])
    rows.append([
        InlineKeyboardButton(text="⌨️ همه کیبورد", callback_data="fx_mall_reply"),
        InlineKeyboardButton(text="💠 همه شیشه‌ای", callback_data="fx_mall_inline")
    ])
    rows.append([InlineKeyboardButton(text="🔙 بازگشت به تنظیمات دکمه‌ها", callback_data="fx_back_btn_set")])
    await call.message.edit_text(
        "🎛 <b>تنظیم نوع دکمه‌ها (کیبورد متنی / شیشه‌ای):</b>",
        reply_markup=InlineKeyboardMarkup(inline_keyboard=rows)
    )

@dp.callback_query(F.data.startswith("fx_"))
async def _fx_all_cb_handler(call: CallbackQuery):
    d = call.data or ""
    cfg = _safe_cfg()
    st_map = dict(cfg.get("BTN_COLOR_STYLES") or {})
    modes = _get_modes_fix()

    if d == "fx_back_btn_set":
        await call.answer()
        await call.message.edit_text("⚙️ <b>تنظیمات دکمه‌های منوی مشتری</b>", reply_markup=_btn_set_kb_fix())
        return
    if d == "fx_btn_color_hub":
        await call.answer()
        await _render_color_hub(call)
        return
    if d.startswith("fx_call_"):
        cval = d.split("fx_call_")[1]
        _set_gcol_fix(cval)
        txt_map = {
            "green": "🟢 همه دکمه‌ها کلاً سبز شدند!",
            "blue": "🔵 همه دکمه‌ها کلاً آبی شدند!",
            "red": "🔴 همه دکمه‌ها کلاً قرمز شدند!",
            "none": "⚪️ همه دکمه‌ها به حالت عادی برگشتند."
        }
        await call.answer(txt_map.get(cval, "انجام شد"), show_alert=True)
        await _render_color_hub(call)
        return
    if d.startswith("fx_csel_"):
        bkey = d.split("fx_csel_")[1]
        cur_t = cfg.get(bkey, bkey)
        kb = InlineKeyboardMarkup(inline_keyboard=[
            [_styled_btn("🔴 قرمز", callback_data=f"fx_cset_{bkey}_red", color="red"),
             _styled_btn("🔵 آبی", callback_data=f"fx_cset_{bkey}_blue", color="blue")],
            [_styled_btn("🟢 سبز", callback_data=f"fx_cset_{bkey}_green", color="green"),
             InlineKeyboardButton(text="⚪️ عادی", callback_data=f"fx_cset_{bkey}_none")],
            [InlineKeyboardButton(text="🔙 بازگشت", callback_data="fx_btn_color_hub")]
        ])
        await call.answer()
        await call.message.edit_text(f"🎨 انتخاب رنگ برای <b>{cur_t}</b>:", reply_markup=kb)
        return
    if d.startswith("fx_cset_"):
        _, _, bkey, cval = d.split("_", 3)
        st_map[bkey] = cval
        cfg["BTN_COLOR_STYLES"] = st_map
        _safe_save(cfg)
        await call.answer("✅ رنگ دکمه ثبت شد.")
        await _render_color_hub(call)
        return
    if d == "fx_btn_mode_hub":
        await call.answer()
        await _render_mode_hub(call)
        return
    if d.startswith("fx_mtog_"):
        bkey = d.split("fx_mtog_")[1]
        nxt = "inline" if modes.get(bkey) == "reply" else "reply"
        _set_mode_fix(bkey, nxt)
        await call.answer("💠 شیشه‌ای شد" if nxt == "inline" else "⌨️ کیبورد شد")
        await _render_mode_hub(call)
        return
    if d in ("fx_mall_reply", "fx_mall_inline"):
        mval = "inline" if d == "fx_mall_inline" else "reply"
        for k, _ in _MENU_BTNS_FIXED:
            _set_mode_fix(k, mval)
        await call.answer("✅ همه دکمه‌ها بروزرسانی شدند.", show_alert=True)
        await _render_mode_hub(call)
        return
# --- END_BTN_COLOR_MODE_FIX ---


if __name__ == "__main__":
    asyncio.run(main())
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
echo "DONE"
