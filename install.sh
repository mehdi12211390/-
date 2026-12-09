#!/bin/bash
systemctl stop panel_shop_bot 2>/dev/null

apt update && apt install python3 python3-pip -y
pip3 install -U aiogram aiosqlite aiohttp --break-system-packages

mkdir -p /root/panel_shop_bot && cd /root/panel_shop_bot

cat << "EOF" > config.py
import os, json

SETTINGS_FILE = "settings.json"

DEFAULT_CFG = {
    "BOT_TOKEN": "",
    "ADMINS": [],
    "CARD_NUMBER": "تنظیم نشده",
    "CARD_HOLDER": "تنظیم نشده",
    "CARD_ACTIVE": True,
    "SUPPORT_ID": "@Support",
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
    "AUTH_PHONE_REQUIRED": False,
    "BTN_BUY": "🛍 خرید پنل نمایندگی",
    "BTN_MANAGE": "📊 مدیریت پنل",
    "BTN_CHARGE": "💸 شارژ حساب",
    "BTN_TARIFF": "💰 تعرفه ها",
    "BTN_SUPPORT": "☎️ پشتیبانی",
    "BTN_PROFILE": "👤 حساب کاربری",
    "BTN_HELP": "🧩 راهنما",
    "BTN_REF": "👥 زیرمجموعه‌گیری",
    "BTN_TEST": "🧪 دریافت پنل تست"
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
EOF

cat << "EOF" > database.py
import aiosqlite

DB_NAME = "panel_shop.db"

async def init_db():
    async with aiosqlite.connect(DB_NAME) as db:
        await db.execute("CREATE TABLE IF NOT EXISTS users (user_id INTEGER PRIMARY KEY, username TEXT, full_name TEXT, phone TEXT DEFAULT '', balance INTEGER DEFAULT 0, is_banned INTEGER DEFAULT 0, invited_by INTEGER DEFAULT 0, used_test INTEGER DEFAULT 0, joined_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP)")
        await db.execute("CREATE TABLE IF NOT EXISTS panels (id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT, panel_type TEXT, url TEXT, username TEXT, password TEXT)")
        await db.execute("CREATE TABLE IF NOT EXISTS plans (id INTEGER PRIMARY KEY AUTOINCREMENT, panel_id INTEGER, title TEXT, price INTEGER, days INTEGER DEFAULT 0, volume_gb INTEGER DEFAULT 0, user_limit INTEGER DEFAULT 0)")
        await db.execute("CREATE TABLE IF NOT EXISTS renew_packs (id INTEGER PRIMARY KEY AUTOINCREMENT, panel_id INTEGER, title TEXT, price INTEGER, days INTEGER DEFAULT 0, volume_gb INTEGER DEFAULT 0, user_limit INTEGER DEFAULT 0)")
        await db.execute("CREATE TABLE IF NOT EXISTS discounts (code TEXT PRIMARY KEY, percent INTEGER, max_uses INTEGER DEFAULT 100, used_count INTEGER DEFAULT 0)")
        await db.execute("CREATE TABLE IF NOT EXISTS payments (id INTEGER PRIMARY KEY AUTOINCREMENT, user_id INTEGER, amount INTEGER, status TEXT DEFAULT 'pending', created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP)")
        await db.execute("CREATE TABLE IF NOT EXISTS orders (id INTEGER PRIMARY KEY AUTOINCREMENT, user_id INTEGER, plan_id INTEGER, panel_id INTEGER DEFAULT 0, admin_username TEXT DEFAULT '', admin_password TEXT DEFAULT '', price_paid INTEGER DEFAULT 0, expire_ts INTEGER DEFAULT 0, is_expired INTEGER DEFAULT 0, details TEXT, created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP)")
        
        for col_sql in [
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
            "ALTER TABLE payments ADD COLUMN created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP"
        ]:
            try:
                await db.execute(col_sql)
            except Exception:
                pass
        await db.commit()
EOF

cat << "EOF" > panel_api.py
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
                last_err = f"{url} -> {resp.status}: {await resp.text()}"
        except Exception as e:
            last_err = str(e)
    return None, last_err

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
            return False, err
        headers = {"Authorization": f"Bearer {access_token}"}
        resp = await session.get(f"{root_url}/api/admin/{target_username}", headers=headers)
        if resp.status == 200:
            data = await resp.json()
            d_limit = data.get("data_limit") or 0
            d_used = data.get("used_traffic") or data.get("data_used") or 0
            is_dis = data.get("is_disabled", False)
            return True, {
                "total_gb": round(d_limit / (1024 ** 3), 2) if d_limit else 0,
                "used_gb": round(d_used / (1024 ** 3), 2),
                "is_disabled": is_dis
            }
        return False, f"خطا ({resp.status})"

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
        resp = await session.put(f"{root_url}/api/admin/{target_username}", json={"data_limit": new_bytes, "password": None}, headers=headers)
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
        resp = await session.put(f"{root_url}/api/admin/{target_username}", json={"is_disabled": ban_state, "password": None}, headers=headers)
        return resp.status in (200, 201), ""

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
EOF

cat << "EOF" > bot.py
import asyncio, logging, time, aiosqlite
from aiogram import Bot, Dispatcher, F
from aiogram.enums import ParseMode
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
    modify_reseller_volume, set_reseller_ban
)

logging.basicConfig(level=logging.INFO)
bot = Bot(token=config.BOT_TOKEN, default=DefaultBotProperties(parse_mode=ParseMode.HTML))
dp = Dispatcher()

class AddPanelState(StatesGroup):
    name = State()
    panel_type = State()
    url = State()
    username = State()
    password = State()

class AddRenewPackState(StatesGroup):
    panel_id = State()
    title = State()
    price = State()
    days = State()
    volume_gb = State()
    user_limit = State()

class AddPlanState(StatesGroup):
    panel_id = State()
    title = State()
    price = State()
    days = State()
    volume_gb = State()
    user_limit = State()

class AddDiscountState(StatesGroup):
    code = State()
    percent = State()
    max_uses = State()

class ChangePassState(StatesGroup):
    new_pass = State()

class BuyUserState(StatesGroup):
    discount_code = State()
    custom_username = State()

class TestUserState(StatesGroup):
    custom_username = State()

class DepositState(StatesGroup):
    amount = State()
    receipt = State()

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
    edit_txt_key = State()
    edit_txt_val = State()
    edit_btn_key = State()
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

def main_menu(user_id):
    cfg = config.get_cfg()
    kb = [
        [KeyboardButton(text=cfg.get("BTN_BUY", "🛍 خرید پنل نمایندگی")), KeyboardButton(text=cfg.get("BTN_MANAGE", "📊 مدیریت پنل"))],
        [KeyboardButton(text=cfg.get("BTN_CHARGE", "💸 شارژ حساب")), KeyboardButton(text=cfg.get("BTN_TARIFF", "💰 تعرفه ها"))],
        [KeyboardButton(text=cfg.get("BTN_SUPPORT", "☎️ پشتیبانی")), KeyboardButton(text=cfg.get("BTN_PROFILE", "👤 حساب کاربری"))],
        [KeyboardButton(text=cfg.get("BTN_HELP", "🧩 راهنما")), KeyboardButton(text=cfg.get("BTN_REF", "👥 زیرمجموعه‌گیری"))],
        [KeyboardButton(text=cfg.get("BTN_TEST", "🧪 دریافت پنل تست"))]
    ]
    if user_id in cfg["ADMINS"]:
        kb.append([KeyboardButton(text="⚙️ مدیریت ربات")])
    return ReplyKeyboardMarkup(keyboard=kb, resize_keyboard=True)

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
        [KeyboardButton(text="🔙 بازگشت به منوی اصلی")]
    ]
    return ReplyKeyboardMarkup(keyboard=kb, resize_keyboard=True)

@dp.message(CommandStart())
async def cmd_start(message: Message, command: CommandObject, state: FSMContext):
    await state.clear()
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

@dp.message(F.contact)
async def handle_contact_auth(message: Message):
    if message.contact.user_id != message.from_user.id:
        await message.answer("❌ لطفاً شماره تماس خودتان را ارسال کنید.")
        return
    async with aiosqlite.connect(DB_NAME) as db:
        await db.execute("UPDATE users SET phone = ? WHERE user_id = ?", (message.contact.phone_number, message.from_user.id))
        await db.commit()
    await message.answer("✅ احراز هویت شما با موفقیت انجام شد!", reply_markup=main_menu(message.from_user.id))

@dp.callback_query(F.data == "check_join")
async def recheck_join(call: CallbackQuery):
    if await check_sub(call.from_user.id):
        await call.message.delete()
        cfg = config.get_cfg()
        welcome = cfg.get("START_TEXT", "سلام {name} عزیز 👋").replace("{name}", call.from_user.first_name)
        await call.message.answer(welcome, reply_markup=main_menu(call.from_user.id))
    else:
        await call.answer("❌ هنوز در کانال عضو نشده‌اید!", show_alert=True)

@dp.message(F.text.in_({"🔙 بازگشت به منوی اصلی", "🔙 بازگشت به مدیریت ربات"}))
async def back_menus(message: Message, state: FSMContext):
    await state.clear()
    cfg = config.get_cfg()
    if message.text == "🔙 بازگشت به مدیریت ربات" and message.from_user.id in cfg["ADMINS"]:
        await message.answer("🛠 <b>پنل مدیریت ربات:</b>", reply_markup=admin_reply_menu())
    else:
        welcome = cfg.get("START_TEXT", "سلام {name} عزیز 👋").replace("{name}", message.from_user.first_name)
        await message.answer(welcome, reply_markup=main_menu(message.from_user.id))

@dp.message(F.text == "⚙️ مدیریت ربات")
async def open_admin_panel(message: Message, state: FSMContext):
    if message.from_user.id not in config.get_cfg()["ADMINS"]: return
    await state.clear()
    await message.answer("🏛 <b>پنل مدیریت ربات فروش نمایندگی شما</b>\n\nاز دکمه‌های زیر بخش موردنظر را انتخاب کنید 👇", reply_markup=admin_reply_menu())

# ==========================================
# 1. جستجو پنل
# ==========================================
@dp.message(F.text == "🔍 جستجو پنل")
async def search_panel_start(message: Message, state: FSMContext):
    if message.from_user.id not in config.get_cfg()["ADMINS"]: return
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

# ==========================================
# 2. جستجو کاربر
# ==========================================
@dp.message(F.text == "🔎 جستجو کاربر")
async def search_user_start(message: Message, state: FSMContext):
    if message.from_user.id not in config.get_cfg()["ADMINS"]: return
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

# ==========================================
# 3. آمار جامع
# ==========================================
@dp.message(F.text == "📊 آمار")
async def stats_hub(message: Message):
    if message.from_user.id not in config.get_cfg()["ADMINS"]: return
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

# ==========================================
# 4. بخش فروشگاه
# ==========================================
@dp.message(F.text == "🛒 بخش فروشگاه")
async def shop_section_menu(message: Message):
    if message.from_user.id not in config.get_cfg()["ADMINS"]: return
    kb = InlineKeyboardMarkup(inline_keyboard=[
        [InlineKeyboardButton(text="🖥 مدیریت سرورها / پنل‌ها", callback_data="shop_servers")],
        [InlineKeyboardButton(text="📦 افزودن حجم منوی خرید (پلن)", callback_data="admin_add_plan"),
         InlineKeyboardButton(text="📋 لیست پلن‌ها", callback_data="admin_list_plans")],
        [InlineKeyboardButton(text="🆕 محصولات جدید (بسته‌های تمدید)", callback_data="admin_add_rpack"),
         InlineKeyboardButton(text="🔄 لیست بسته‌های تمدید", callback_data="admin_list_rpacks")],
        [InlineKeyboardButton(text="🎁 کدهای تخفیف من", callback_data="shop_discounts")]
    ])
    await message.answer("🛒 <b>بخش فروشگاه</b>\nلطفاً یک گزینه را انتخاب کنید:", reply_markup=kb)

@dp.callback_query(F.data == "shop_servers")
async def shop_servers_sub(call: CallbackQuery):
    await call.answer()
    kb = InlineKeyboardMarkup(inline_keyboard=[
        [InlineKeyboardButton(text="➕ افزودن پنل/سرور جدید", callback_data="admin_add_panel"),
         InlineKeyboardButton(text="🖥 لیست سرورها", callback_data="admin_list_panels")]
    ])
    await call.message.edit_text("🖥 <b>مدیریت سرورهای متصل به فروشگاه:</b>", reply_markup=kb)

@dp.callback_query(F.data == "shop_discounts")
async def shop_discounts_sub(call: CallbackQuery):
    await call.answer()
    async with aiosqlite.connect(DB_NAME) as db:
        rows = await (await db.execute("SELECT code, percent, max_uses, used_count FROM discounts")).
