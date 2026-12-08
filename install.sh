#!/bin/bash
systemctl stop panel_shop_bot 2>/dev/null

apt update && apt install python3 python3-pip -y
pip3 install -U aiogram aiosqlite aiohttp --break-system-packages

mkdir -p /root/panel_shop_bot && cd /root/panel_shop_bot

cat << "EOF" > config.py
import os, json

SETTINGS_FILE = "settings.json"

def load_or_setup_config():
    if os.path.exists(SETTINGS_FILE):
        with open(SETTINGS_FILE, "r", encoding="utf-8") as f:
            return json.load(f)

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

    data = {
        "BOT_TOKEN": bot_token,
        "ADMINS": admins,
        "CARD_NUMBER": "تنظیم نشده (از تنظیمات مالی وارد کنید)",
        "SUPPORT_ID": "@Support",
        "START_TEXT": "سلام و درود\nشما میتوانید با خرید پنل خود یک نمایندگی فروش برای خود داشته باشید 🎭🎉\n\nهمین الان اشتراکتون رو با کف قیمت خریداری کنید",
        "HELP_TEXT": "🧩 <b>راهنمای استفاده از ربات:</b>\n\n1. ابتدا از بخش «💸 شارژ حساب» کیف پول خود را شارژ کنید.\n2. وارد بخش «🛍 خرید پنل نمایندگی» شوید و پلن دلخواه را انتخاب کنید.\n3. نام کاربری دلخواه خود را وارد کرده و آنی پنل اختصاصی را تحویل بگیرید.",
        "CHANNEL_ID": "",
        "REF_BONUS": 5000,
        "TEST_ENABLED": True,
        "TEST_PANEL_ID": 0,
        "TEST_HOURS": 24,
        "TEST_VOLUME_GB": 1,
        "TEST_USER_LIMIT": 2
    }

    with open(SETTINGS_FILE, "w", encoding="utf-8") as f:
        json.dump(data, f, ensure_ascii=False, indent=4)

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
        await db.execute("CREATE TABLE IF NOT EXISTS users (user_id INTEGER PRIMARY KEY, username TEXT, full_name TEXT, balance INTEGER DEFAULT 0, invited_by INTEGER DEFAULT 0, used_test INTEGER DEFAULT 0, joined_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP)")
        await db.execute("CREATE TABLE IF NOT EXISTS panels (id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT, panel_type TEXT, url TEXT, username TEXT, password TEXT)")
        await db.execute("CREATE TABLE IF NOT EXISTS plans (id INTEGER PRIMARY KEY AUTOINCREMENT, panel_id INTEGER, title TEXT, price INTEGER, days INTEGER DEFAULT 0, volume_gb INTEGER DEFAULT 0, user_limit INTEGER DEFAULT 0)")
        await db.execute("CREATE TABLE IF NOT EXISTS renew_packs (id INTEGER PRIMARY KEY AUTOINCREMENT, panel_id INTEGER, title TEXT, price INTEGER, days INTEGER DEFAULT 0, volume_gb INTEGER DEFAULT 0, user_limit INTEGER DEFAULT 0)")
        await db.execute("CREATE TABLE IF NOT EXISTS payments (id INTEGER PRIMARY KEY AUTOINCREMENT, user_id INTEGER, amount INTEGER, status TEXT DEFAULT 'pending')")
        await db.execute("CREATE TABLE IF NOT EXISTS orders (id INTEGER PRIMARY KEY AUTOINCREMENT, user_id INTEGER, plan_id INTEGER, panel_id INTEGER DEFAULT 0, admin_username TEXT DEFAULT '', expire_ts INTEGER DEFAULT 0, is_expired INTEGER DEFAULT 0, details TEXT, created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP)")
        
        for col_sql in [
            "ALTER TABLE plans ADD COLUMN volume_gb INTEGER DEFAULT 0",
            "ALTER TABLE plans ADD COLUMN user_limit INTEGER DEFAULT 0",
            "ALTER TABLE users ADD COLUMN invited_by INTEGER DEFAULT 0",
            "ALTER TABLE users ADD COLUMN used_test INTEGER DEFAULT 0",
            "ALTER TABLE orders ADD COLUMN panel_id INTEGER DEFAULT 0",
            "ALTER TABLE orders ADD COLUMN admin_username TEXT DEFAULT ''",
            "ALTER TABLE orders ADD COLUMN expire_ts INTEGER DEFAULT 0",
            "ALTER TABLE orders ADD COLUMN is_expired INTEGER DEFAULT 0"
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
from aiogram.types import Message, CallbackQuery, ReplyKeyboardMarkup, KeyboardButton, InlineKeyboardMarkup, InlineKeyboardButton
import config
from database import init_db, DB_NAME
from panel_api import create_reseller_admin, disable_reseller_admin, create_test_sub_user, renew_reseller_admin, change_reseller_password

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

class ChangePassState(StatesGroup):
    new_pass = State()

class BuyUserState(StatesGroup):
    custom_username = State()

class TestUserState(StatesGroup):
    custom_username = State()

class DepositState(StatesGroup):
    amount = State()
    receipt = State()

class AdminSettingsState(StatesGroup):
    card_info = State()
    support_id = State()
    ref_bonus = State()
    channel_id = State()
    start_text = State()
    help_text = State()
    add_admin_id = State()
    user_target = State()
    user_bal = State()
    broadcast_msg = State()
    direct_user_id = State()
    direct_msg = State()
    test_hours = State()
    test_vol = State()
    test_ulimit = State()

def fmt_val(val, unit=""):
    return "نامحدود ♾" if int(val) == 0 else f"{val} {unit}".strip()

async def check_sub(user_id):
    cfg = config.get_cfg()
    ch = cfg.get("CHANNEL_ID", "").strip()
    if not ch or user_id in cfg["ADMINS"]:
        return True
    try:
        member = await bot.get_chat_member(ch, user_id)
        return member.status in ("member", "administrator", "creator")
    except Exception:
        return True

def main_menu(user_id):
    cfg = config.get_cfg()
    kb = [
        [KeyboardButton(text="🛍 خرید پنل نمایندگی"), KeyboardButton(text="📊 مدیریت پنل")],
        [KeyboardButton(text="💸 شارژ حساب"), KeyboardButton(text="💰 تعرفه ها")],
        [KeyboardButton(text="☎️ پشتیبانی"), KeyboardButton(text="👤 حساب کاربری")],
        [KeyboardButton(text="🧩 راهنما"), KeyboardButton(text="👥 زیرمجموعه‌گیری")],
        [KeyboardButton(text="🧪 دریافت پنل تست")]
    ]
    if user_id in cfg["ADMINS"]:
        kb.append([KeyboardButton(text="⚙️ مدیریت ربات")])
    return ReplyKeyboardMarkup(keyboard=kb, resize_keyboard=True)

def admin_reply_menu():
    kb = [
        [KeyboardButton(text="🖥 مدیریت پنل‌ها و پلن‌ها")],
        [KeyboardButton(text="🧪 تنظیمات تست"), KeyboardButton(text="💳 تنظیمات مالی")],
        [KeyboardButton(text="👥 تنظیمات زیرمجموعه‌گیری"), KeyboardButton(text="📢 تنظیمات کانال")],
        [KeyboardButton(text="📜 تنظیمات متن"), KeyboardButton(text="📚 بخش راهنما")],
        [KeyboardButton(text="📨 ارسال پیام"), KeyboardButton(text="👮‍♂️ بخش ادمین‌ها")],
        [KeyboardButton(text="👤 مدیریت کاربران و آمار"), KeyboardButton(text="🔙 بازگشت به منوی اصلی")]
    ]
    return ReplyKeyboardMarkup(keyboard=kb, resize_keyboard=True)

@dp.message(CommandStart())
async def cmd_start(message: Message, command: CommandObject, state: FSMContext):
    await state.clear()
    user = message.from_user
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

    if not await check_sub(user.id):
        ch = cfg["CHANNEL_ID"]
        kb = InlineKeyboardMarkup(inline_keyboard=[
            [InlineKeyboardButton(text="📢 عضویت در کانال", url=f"https://t.me/{ch.lstrip('@')}")],
            [InlineKeyboardButton(text="✅ عضو شدم", callback_data="check_join")]
        ])
        await message.answer("⚠️ برای استفاده از ربات ابتدا در کانال ما عضو شوید:", reply_markup=kb)
        return

    welcome = cfg.get("START_TEXT", "سلام {name} عزیز 👋").replace("{name}", user.first_name)
    await message.answer(welcome, reply_markup=main_menu(user.id))

@dp.callback_query(F.data == "check_join")
async def recheck_join(call: CallbackQuery):
    if await check_sub(call.from_user.id):
        await call.message.delete()
        cfg = config.get_cfg()
        welcome = cfg.get("START_TEXT", "سلام {name} عزیز 👋").replace("{name}", call.from_user.first_name)
        await call.message.answer(welcome, reply_markup=main_menu(call.from_user.id))
    else:
        await call.answer("❌ هنوز در کانال عضو نشده‌اید!", show_alert=True)

@dp.message(F.text == "🔙 بازگشت به منوی اصلی")
async def back_main_menu(message: Message, state: FSMContext):
    await state.clear()
    cfg = config.get_cfg()
    welcome = cfg.get("START_TEXT", "سلام {name} عزیز 👋").replace("{name}", message.from_user.first_name)
    await message.answer(welcome, reply_markup=main_menu(message.from_user.id))

@dp.message(F.text == "⚙️ مدیریت ربات")
async def open_admin_panel(message: Message, state: FSMContext):
    if message.from_user.id not in config.get_cfg()["ADMINS"]: return
    await state.clear()
    await message.answer("🛠 <b>بخش مدیریت کل ربات:</b>", reply_markup=admin_reply_menu())

@dp.message(F.text == "🖥 مدیریت پنل‌ها و پلن‌ها")
async def panels_plans_hub(message: Message):
    if message.from_user.id not in config.get_cfg()["ADMINS"]: return
    kb = InlineKeyboardMarkup(inline_keyboard=[
        [InlineKeyboardButton(text="➕ افزودن پنل جدید", callback_data="admin_add_panel"),
         InlineKeyboardButton(text="🖥 لیست پنل‌ها", callback_data="admin_list_panels")],
        [InlineKeyboardButton(text="➕ افزودن پلن فروش", callback_data="admin_add_plan"),
         InlineKeyboardButton(text="📋 لیست پلن‌ها", callback_data="admin_list_plans")],
        [InlineKeyboardButton(text="➕ افزودن بسته تمدید", callback_data="admin_add_rpack"),
         InlineKeyboardButton(text="🔄 لیست بسته‌های تمدید", callback_data="admin_list_rpacks")]
    ])
    await message.answer("🖥 <b>مدیریت سرورها/پنل‌ها و پلن‌های فروش:</b>", reply_markup=kb)

@dp.callback_query(F.data == "admin_add_panel")
async def start_add_panel(call: CallbackQuery, state: FSMContext):
    await call.answer()
    await call.message.edit_text("1️⃣ یک <b>نام دلخواه</b> برای این پنل وارد کنید (مثلاً: سرور آلمان ۱):")
    await state.set_state(AddPanelState.name)

@dp.message(AddPanelState.name)
async def panel_name_step(message: Message, state: FSMContext):
    await state.update_data(name=message.text)
    kb = InlineKeyboardMarkup(inline_keyboard=[
        [InlineKeyboardButton(text="PasarGuard / Rebecca", callback_data="ptype_pasargad"),
         InlineKeyboardButton(text="Marzban (مرزبان)", callback_data="ptype_marzban")],
        [InlineKeyboardButton(text="3X-UI / Sanaei", callback_data="ptype_3xui"),
         InlineKeyboardButton(text="سایر پنل‌ها", callback_data="ptype_other")]
    ])
    await message.answer("2️⃣ نوع پنل را انتخاب کنید:", reply_markup=kb)
    await state.set_state(AddPanelState.panel_type)

@dp.callback_query(F.data.startswith("ptype_"))
async def panel_type_step(call: CallbackQuery, state: FSMContext):
    await call.answer()
    await state.update_data(panel_type=call.data.split("_")[1])
    await call.message.edit_text("3️⃣ <b>آدرس کامل پنل (URL)</b> را ارسال کنید:\nمثال: <code>https://sub.domain.com</code>")
    await state.set_state(AddPanelState.url)

@dp.message(AddPanelState.url)
async def panel_url_step(message: Message, state: FSMContext):
    await state.update_data(url=message.text.rstrip("/"))
    await message.answer("4️⃣ <b>نام کاربری (Username)</b> ادمین کل (Sudo) پنل را وارد کنید:")
    await state.set_state(AddPanelState.username)

@dp.message(AddPanelState.username)
async def panel_user_step(message: Message, state: FSMContext):
    await state.update_data(username=message.text)
    await message.answer("5️⃣ <b>رمز عبور (Password)</b> ادمین کل پنل را وارد کنید:")
    await state.set_state(AddPanelState.password)

@dp.message(AddPanelState.password)
async def panel_pass_step(message: Message, state: FSMContext):
    data = await state.get_data()
    pname, ptype, purl = data["name"], data["panel_type"], data["url"]
    async with aiosqlite.connect(DB_NAME) as db:
        await db.execute("INSERT INTO panels (name, panel_type, url, username, password) VALUES (?, ?, ?, ?, ?)", (pname, ptype, purl, data["username"], message.text))
        await db.commit()
    await state.clear()
    await message.answer(f"✅ <b>پنل جدید ثبت شد!</b>\n📌 نام: {pname}\n🌐 آدرس: <code>{purl}</code>")

@dp.callback_query(F.data == "admin_list_panels")
async def list_panels(call: CallbackQuery):
    async with aiosqlite.connect(DB_NAME) as db:
        rows = await (await db.execute("SELECT id, name, panel_type, url, username FROM panels")).fetchall()
    if not rows:
        await call.answer("هیچ پنلی ثبت نشده است!", show_alert=True)
        return
    await call.answer()
    buttons = []
    text = "🖥 <b>لیست پنل‌های متصل:</b>\n\n"
    for r in rows:
        text += f"🔹 <b>{r[1]}</b> ({r[2]})\n🌐 <code>{r[3]}</code> | 👤 <code>{r[4]}</code>\n〰️〰️〰️\n"
        buttons.append([InlineKeyboardButton(text=f"❌ حذف: {r[1]}", callback_data=f"delpanel_{r[0]}")])
    await call.message.edit_text(text, reply_markup=InlineKeyboardMarkup(inline_keyboard=buttons))

@dp.callback_query(F.data.startswith("delpanel_"))
async def delete_panel(call: CallbackQuery):
    async with aiosqlite.connect(DB_NAME) as db:
        await db.execute("DELETE FROM panels WHERE id = ?", (call.data.split("_")[1],))
        await db.commit()
    await call.answer("✅ پنل حذف شد.")
    await list_panels(call)

@dp.callback_query(F.data == "admin_add_plan")
async def start_add_plan(call: CallbackQuery, state: FSMContext):
    async with aiosqlite.connect(DB_NAME) as db:
        panels = await (await db.execute("SELECT id, name FROM panels")).fetchall()
    if not panels:
        await call.answer("ابتدا باید حداقل یک پنل اضافه کنید!", show_alert=True)
        return
    await call.answer()
    buttons = [[InlineKeyboardButton(text=p[1], callback_data=f"planpanel_{p[0]}")] for p in panels]
    await call.message.edit_text("1️⃣ این پلن فروش به کدام پنل متصل شود؟", reply_markup=InlineKeyboardMarkup(inline_keyboard=buttons))
    await state.set_state(AddPlanState.panel_id)

@dp.callback_query(F.data.startswith("planpanel_"))
async def plan_panel_step(call: CallbackQuery, state: FSMContext):
    await call.answer()
    await state.update_data(panel_id=call.data.split("_")[1])
    await call.message.edit_text("2️⃣ <b>عنوان پلن</b> را وارد کنید:")
    await state.set_state(AddPlanState.title)

@dp.message(AddPlanState.title)
async def plan_title_step(message: Message, state: FSMContext):
    await state.update_data(title=message.text)
    await message.answer("3️⃣ <b>قیمت پلن</b> را به تومان (فقط عدد) وارد کنید:")
    await state.set_state(AddPlanState.price)

@dp.message(AddPlanState.price)
async def plan_price_step(message: Message, state: FSMContext):
    if not message.text.isdigit():
        await message.answer("❌ فقط عدد وارد کنید:")
        return
    await state.update_data(price=int(message.text))
    await message.answer("4️⃣ <b>تایم پنل (به روز)</b> را وارد کنید (<code>0</code> = نامحدود):")
    await state.set_state(AddPlanState.days)

@dp.message(AddPlanState.days)
async def plan_days_step(message: Message, state: FSMContext):
    if not message.text.isdigit():
        await message.answer("❌ فقط عدد وارد کنید:")
        return
    await state.update_data(days=int(message.text))
    await message.answer("5️⃣ <b>حجم پنل (به گیگابایت)</b> را وارد کنید (<code>0</code> = نامحدود):")
    await state.set_state(AddPlanState.volume_gb)

@dp.message(AddPlanState.volume_gb)
async def plan_volume_step(message: Message, state: FSMContext):
    if not message.text.isdigit():
        await message.answer("❌ فقط عدد وارد کنید:")
        return
    await state.update_data(volume_gb=int(message.text))
    await message.answer("6️⃣ <b>محدودیت تعداد یوزر پنل</b> را وارد کنید (<code>0</code> = نامحدود):")
    await state.set_state(AddPlanState.user_limit)

@dp.message(AddPlanState.user_limit)
async def plan_user_limit_step(message: Message, state: FSMContext):
    if not message.text.isdigit():
        await message.answer("❌ فقط عدد وارد کنید:")
        return
    data = await state.get_data()
    ulimit = int(message.text)
    async with aiosqlite.connect(DB_NAME) as db:
        await db.execute("INSERT INTO plans (panel_id, title, price, days, volume_gb, user_limit) VALUES (?, ?, ?, ?, ?, ?)", (data["panel_id"], data["title"], data["price"], data["days"], data["volume_gb"], ulimit))
        await db.commit()
    await state.clear()
    await message.answer(f"✅ <b>پلن جدید ایجاد شد!</b>\n📌 {data['title']} | {data['price']:,} تومان\n⏳ {fmt_val(data['days'], 'روز')} | 📊 {fmt_val(data['volume_gb'], 'گیگ')} | 👥 {fmt_val(ulimit, 'کاربر')}")

@dp.callback_query(F.data == "admin_list_plans")
async def list_plans(call: CallbackQuery):
    async with aiosqlite.connect(DB_NAME) as db:
        rows = await (await db.execute("SELECT id, title, price, days, volume_gb, user_limit FROM plans")).fetchall()
    if not rows:
        await call.answer("هیچ پلنی ثبت نشده است!", show_alert=True)
        return
    await call.answer()
    buttons = []
    text = "📋 <b>لیست پلن‌های فروش:</b>\n\n"
    for r in rows:
        text += f"🔹 <b>{r[1]}</b> ({r[2]:,} تومان)\n   ⏳ {fmt_val(r[3], 'روز')} | 📊 {fmt_val(r[4], 'گیگ')} | 👥 {fmt_val(r[5], 'کاربر')}\n"
        buttons.append([InlineKeyboardButton(text=f"❌ حذف: {r[1]}", callback_data=f"delplan_{r[0]}")])
    await call.message.edit_text(text, reply_markup=InlineKeyboardMarkup(inline_keyboard=buttons))

@dp.callback_query(F.data.startswith("delplan_"))
async def delete_plan(call: CallbackQuery):
    async with aiosqlite.connect(DB_NAME) as db:
        await db.execute("DELETE FROM plans WHERE id = ?", (call.data.split("_")[1],))
        await db.commit()
    await call.answer("✅ پلن حذف شد.")
    await list_plans(call)

@dp.callback_query(F.data == "admin_add_rpack")
async def start_add_rpack(call: CallbackQuery, state: FSMContext):
    async with aiosqlite.connect(DB_NAME) as db:
        panels = await (await db.execute("SELECT id, name FROM panels")).fetchall()
    if not panels:
        await call.answer("ابتدا باید حداقل یک پنل اضافه کنید!", show_alert=True)
        return
    await call.answer()
    buttons = [[InlineKeyboardButton(text=p[1], callback_data=f"rpackpanel_{p[0]}")] for p in panels]
    await call.message.edit_text("1️⃣ این <b>بسته تمدید/تبدیل</b> برای کدام پنل باشد؟", reply_markup=InlineKeyboardMarkup(inline_keyboard=buttons))
    await state.set_state(AddRenewPackState.panel_id)

@dp.callback_query(F.data.startswith("rpackpanel_"))
async def rpack_panel_step(call: CallbackQuery, state: FSMContext):
    await call.answer()
    await state.update_data(panel_id=call.data.split("_")[1])
    await call.message.edit_text("2️⃣ <b>عنوان بسته تمدید</b> را وارد کنید (مثلاً: افزایش ۵۰ گیگ حجم یا تبدیل به ۳۰ روز نامحدود ۱۰ کاربر):")
    await state.set_state(AddRenewPackState.title)

@dp.message(AddRenewPackState.title)
async def rpack_title_step(message: Message, state: FSMContext):
    await state.update_data(title=message.text)
    await message.answer("3️⃣ <b>قیمت بسته تمدید</b> را به تومان (فقط عدد) وارد کنید:")
    await state.set_state(AddRenewPackState.price)

@dp.message(AddRenewPackState.price)
async def rpack_price_step(message: Message, state: FSMContext):
    if not message.text.isdigit():
        await message.answer("❌ فقط عدد وارد کنید:")
        return
    await state.update_data(price=int(message.text))
    await message.answer("4️⃣ <b>تایم تمدید (به روز)</b> را وارد کنید (<code>0</code> = بدون تغییر/نامحدود):")
    await state.set_state(AddRenewPackState.days)

@dp.message(AddRenewPackState.days)
async def rpack_days_step(message: Message, state: FSMContext):
    if not message.text.isdigit():
        await message.answer("❌ فقط عدد وارد کنید:")
        return
    await state.update_data(days=int(message.text))
    await message.answer("5️⃣ <b>حجم تمدید (به گیگابایت)</b> را وارد کنید (<code>0</code> = نامحدود / تبدیل به یوزری):")
    await state.set_state(AddRenewPackState.volume_gb)

@dp.message(AddRenewPackState.volume_gb)
async def rpack_vol_step(message: Message, state: FSMContext):
    if not message.text.isdigit():
        await message.answer("❌ فقط عدد وارد کنید:")
        return
    await state.update_data(volume_gb=int(message.text))
    await message.answer("6️⃣ <b>تعداد یوزر</b> را وارد کنید (<code>0</code> = نامحدود / تبدیل به حجمی):")
    await state.set_state(AddRenewPackState.user_limit)

@dp.message(AddRenewPackState.user_limit)
async def rpack_ulimit_step(message: Message, state: FSMContext):
    if not message.text.isdigit():
        await message.answer("❌ فقط عدد وارد کنید:")
        return
    data = await state.get_data()
    ulimit = int(message.text)
    async with aiosqlite.connect(DB_NAME) as db:
        await db.execute("INSERT INTO renew_packs (panel_id, title, price, days, volume_gb, user_limit) VALUES (?, ?, ?, ?, ?, ?)", (data["panel_id"], data["title"], data["price"], data["days"], data["volume_gb"], ulimit))
        await db.commit()
    await state.clear()
    await message.answer(f"✅ <b>بسته تمدید جدید ایجاد شد!</b>\n📌 {data['title']} | {data['price']:,} تومان\n⏳ {fmt_val(data['days'], 'روز')} | 📊 {fmt_val(data['volume_gb'], 'گیگ')} | 👥 {fmt_val(ulimit, 'کاربر')}")

@dp.callback_query(F.data == "admin_list_rpacks")
async def list_rpacks(call: CallbackQuery):
    async with aiosqlite.connect(DB_NAME) as db:
        rows = await (await db.execute("SELECT id, title, price, days, volume_gb, user_limit FROM renew_packs")).fetchall()
    if not rows:
        await call.answer("هیچ بسته تمدیدی ثبت نشده است!", show_alert=True)
        return
    await call.answer()
    buttons = []
    text = "🔄 <b>لیست بسته‌های تمدید و تبدیل:</b>\n\n"
    for r in rows:
        text += f"🔹 <b>{r[1]}</b> ({r[2]:,} تومان)\n   ⏳ {fmt_val(r[3], 'روز')} | 📊 {fmt_val(r[4], 'گیگ')} | 👥 {fmt_val(r[5], 'کاربر')}\n"
        buttons.append([InlineKeyboardButton(text=f"❌ حذف بسته: {r[1]}", callback_data=f"delrpack_{r[0]}")])
    await call.message.edit_text(text, reply_markup=InlineKeyboardMarkup(inline_keyboard=buttons))

@dp.callback_query(F.data.startswith("delrpack_"))
async def delete_rpack(call: CallbackQuery):
    async with aiosqlite.connect(DB_NAME) as db:
        await db.execute("DELETE FROM renew_packs WHERE id = ?", (call.data.split("_")[1],))
        await db.commit()
    await call.answer("✅ بسته تمدید حذف شد.")
    await list_rpacks(call)

@dp.message(F.text == "🧪 تنظیمات تست")
async def test_settings_menu(message: Message):
    if message.from_user.id not in config.get_cfg()["ADMINS"]: return
    cfg = config.get_cfg()
    status = "✅ فعال" if cfg.get("TEST_ENABLED") else "❌ غیرفعال"
    text = (
        f"🧪 <b>تنظیمات اشتراک تست رایگان:</b>\n\n"
        f"🔘 وضعیت تست: <b>{status}</b>\n"
        f"🖥 آیدی پنل متصل: <b>{cfg.get('TEST_PANEL_ID', 0)}</b>\n"
        f"⏳ تایم تست: <b>{fmt_val(cfg.get('TEST_HOURS', 24), 'ساعت')}</b>\n"
        f"📊 حجم تست: <b>{fmt_val(cfg.get('TEST_VOLUME_GB', 1), 'گیگابایت')}</b>"
    )
    kb = InlineKeyboardMarkup(inline_keyboard=[
        [InlineKeyboardButton(text="🔄 تغییر وضعیت (فعال/غیرفعال)", callback_data="test_toggle")],
        [InlineKeyboardButton(text="🖥 انتخاب پنل تست", callback_data="test_set_panel"),
         InlineKeyboardButton(text="⏳ تنظیم تایم (ساعت)", callback_data="test_set_hours")],
        [InlineKeyboardButton(text="📊 تنظیم حجم (گیگ)", callback_data="test_set_vol")]
    ])
    await message.answer(text, reply_markup=kb)

@dp.callback_query(F.data == "test_toggle")
async def toggle_test(call: CallbackQuery):
    cfg = config.get_cfg()
    cfg["TEST_ENABLED"] = not cfg.get("TEST_ENABLED", False)
    config.save_cfg(cfg)
    await call.answer(f"وضعیت تست تغییر کرد: {'فعال' if cfg['TEST_ENABLED'] else 'غیرفعال'}")
    await call.message.delete()
    await test_settings_menu(call.message)

@dp.callback_query(F.data == "test_set_panel")
async def test_select_panel(call: CallbackQuery):
    async with aiosqlite.connect(DB_NAME) as db:
        panels = await (await db.execute("SELECT id, name FROM panels")).fetchall()
    if not panels:
        await call.answer("ابتدا یک پنل اضافه کنید!", show_alert=True)
        return
    await call.answer()
    kb = InlineKeyboardMarkup(inline_keyboard=[[InlineKeyboardButton(text=p[1], callback_data=f"settestp_{p[0]}")] for p in panels])
    await call.message.edit_text("پنل مربوط به اکانت تست را انتخاب کنید:", reply_markup=kb)

@dp.callback_query(F.data.startswith("settestp_"))
async def save_test_panel(call: CallbackQuery):
    cfg = config.get_cfg()
    cfg["TEST_PANEL_ID"] = int(call.data.split("_")[1])
    config.save_cfg(cfg)
    await call.answer("✅ پنل تست ذخیره شد.")
    await call.message.edit_text("✅ پنل تست با موفقیت تنظیم شد.")

@dp.callback_query(F.data == "test_set_hours")
async def ask_test_hours(call: CallbackQuery, state: FSMContext):
    await call.answer()
    await call.message.edit_text("مدت زمان تست را به <b>ساعت</b> وارد کنید (مثلاً <code>24</code>):")
    await state.set_state(AdminSettingsState.test_hours)

@dp.message(AdminSettingsState.test_hours)
async def save_test_hours(message: Message, state: FSMContext):
    if not message.text.isdigit(): return
    cfg = config.get_cfg()
    cfg["TEST_HOURS"] = int(message.text)
    config.save_cfg(cfg)
    await state.clear()
    await message.answer("✅ تایم تست ذخیره شد.", reply_markup=admin_reply_menu())

@dp.callback_query(F.data == "test_set_vol")
async def ask_test_vol(call: CallbackQuery, state: FSMContext):
    await call.answer()
    await call.message.edit_text("حجم تست را به <b>گیگابایت</b> وارد کنید (مثلاً <code>1</code>):")
    await state.set_state(AdminSettingsState.test_vol)

@dp.message(AdminSettingsState.test_vol)
async def save_test_vol(message: Message, state: FSMContext):
    if not message.text.isdigit(): return
    cfg = config.get_cfg()
    cfg["TEST_VOLUME_GB"] = int(message.text)
    config.save_cfg(cfg)
    await state.clear()
    await message.answer("✅ حجم تست ذخیره شد.", reply_markup=admin_reply_menu())

@dp.message(F.text == "💳 تنظیمات مالی")
async def fin_settings(message: Message, state: FSMContext):
    if message.from_user.id not in config.get_cfg()["ADMINS"]: return
    cfg = config.get_cfg()
    await message.answer(f"💳 شماره کارت فعلی:\n<code>{cfg.get('CARD_NUMBER')}</code>\n\nشماره کارت و نام صاحب حساب جدید را ارسال کنید:")
    await state.set_state(AdminSettingsState.card_info)

@dp.message(AdminSettingsState.card_info)
async def save_card_info(message: Message, state: FSMContext):
    cfg = config.get_cfg()
    cfg["CARD_NUMBER"] = message.text
    config.save_cfg(cfg)
    await state.clear()
    await message.answer("✅ شماره کارت به‌روزرسانی شد.", reply_markup=admin_reply_menu())

@dp.message(F.text == "👥 تنظیمات زیرمجموعه‌گیری")
async def ref_settings(message: Message, state: FSMContext):
    if message.from_user.id not in config.get_cfg()["ADMINS"]: return
    cfg = config.get_cfg()
    await message.answer(f"🎁 پاداش فعلی هر دعوت: <b>{cfg.get('REF_BONUS', 0):,} تومان</b>\n\nمبلغ جدید پاداش زیرمجموعه‌گیری (به تومان) را وارد کنید (<code>0</code> = غیرفعال):")
    await state.set_state(AdminSettingsState.ref_bonus)

@dp.message(AdminSettingsState.ref_bonus)
async def save_ref_bonus(message: Message, state: FSMContext):
    if not message.text.isdigit(): return
    cfg = config.get_cfg()
    cfg["REF_BONUS"] = int(message.text)
    config.save_cfg(cfg)
    await state.clear()
    await message.answer("✅ مبلغ پاداش زیرمجموعه‌گیری ذخیره شد.", reply_markup=admin_reply_menu())

@dp.message(F.text == "📢 تنظیمات کانال")
async def ch_settings(message: Message, state: FSMContext):
    if message.from_user.id not in config.get_cfg()["ADMINS"]: return
    cfg = config.get_cfg()
    await message.answer(f"📢 کانال فعلی: <b>{cfg.get('CHANNEL_ID') or 'تنظیم نشده'}</b>\n\nیوزرنیم کانال را با @ وارد کنید (برای غیرفعال کردن عدد <code>0</code> بفرستید):")
    await state.set_state(AdminSettingsState.channel_id)

@dp.message(AdminSettingsState.channel_id)
async def save_ch_id(message: Message, state: FSMContext):
    cfg = config.get_cfg()
    cfg["CHANNEL_ID"] = "" if message.text.strip() == "0" else message.text.strip()
    config.save_cfg(cfg)
    await state.clear()
    await message.answer("✅ تنظیمات کانال ذخیره شد.", reply_markup=admin_reply_menu())

@dp.message(F.text == "📜 تنظیمات متن")
async def text_settings(message: Message, state: FSMContext):
    if message.from_user.id not in config.get_cfg()["ADMINS"]: return
    await message.answer("متن خوش‌آمدگویی استارت را ارسال کنید:")
    await state.set_state(AdminSettingsState.start_text)

@dp.message(AdminSettingsState.start_text)
async def save_start_txt(message: Message, state: FSMContext):
    cfg = config.get_cfg()
    cfg["START_TEXT"] = message.text
    config.save_cfg(cfg)
    await state.clear()
    await message.answer("✅ متن خوش‌آمدگویی ذخیره شد.", reply_markup=admin_reply_menu())

@dp.message(F.text == "📚 بخش راهنما")
async def edit_help_settings(message: Message, state: FSMContext):
    if message.from_user.id not in config.get_cfg()["ADMINS"]: return
    await message.answer("متن جدید «🧩 راهنما» را ارسال کنید:")
    await state.set_state(AdminSettingsState.help_text)

@dp.message(AdminSettingsState.help_text)
async def save_help_txt(message: Message, state: FSMContext):
    cfg = config.get_cfg()
    cfg["HELP_TEXT"] = message.text
    config.save_cfg(cfg)
    await state.clear()
    await message.answer("✅ متن راهنما ذخیره شد.", reply_markup=admin_reply_menu())

@dp.message(F.text == "👮‍♂️ بخش ادمین‌ها")
async def admins_manage(message: Message):
    cfg = config.get_cfg()
    if message.from_user.id not in cfg["ADMINS"]: return
    txt = "👮‍♂️ <b>لیست ادمین‌های ربات:</b>\n\n" + "\n".join([f"🔹 <code>{a}</code>" for a in cfg["ADMINS"]])
    kb = InlineKeyboardMarkup(inline_keyboard=[[InlineKeyboardButton(text="➕ افزودن ادمین جدید", callback_data="add_bot_admin")]])
    await message.answer(txt, reply_markup=kb)

@dp.callback_query(F.data == "add_bot_admin")
async def ask_new_admin(call: CallbackQuery, state: FSMContext):
    await call.answer()
    await call.message.edit_text("آیدی عددی ادمین جدید را ارسال کنید:")
    await state.set_state(AdminSettingsState.add_admin_id)

@dp.message(AdminSettingsState.add_admin_id)
async def save_new_admin(message: Message, state: FSMContext):
    if not message.text.isdigit(): return
    cfg = config.get_cfg()
    nid = int(message.text)
    if nid not in cfg["ADMINS"]:
        cfg["ADMINS"].append(nid)
        config.save_cfg(cfg)
    await state.clear()
    await message.answer("✅ ادمین جدید اضافه شد.", reply_markup=admin_reply_menu())

@dp.message(F.text == "📨 ارسال پیام")
async def send_msg_menu(message: Message):
    if message.from_user.id not in config.get_cfg()["ADMINS"]: return
    kb = InlineKeyboardMarkup(inline_keyboard=[
        [InlineKeyboardButton(text="📢 ارسال همگانی", callback_data="msg_broadcast"),
         InlineKeyboardButton(text="👤 ارسال به کاربر خاص", callback_data="msg_direct")]
    ])
    await message.answer("نوع ارسال پیام را انتخاب کنید:", reply_markup=kb)

@dp.callback_query(F.data == "msg_broadcast")
async def start_bcast(call: CallbackQuery, state: FSMContext):
    await call.answer()
    await call.message.edit_text("پیام خود را برای ارسال به همه کاربران بفرستید:")
    await state.set_state(AdminSettingsState.broadcast_msg)

@dp.message(AdminSettingsState.broadcast_msg)
async def run_bcast(message: Message, state: FSMContext):
    await state.clear()
    async with aiosqlite.connect(DB_NAME) as db:
        users = await (await db.execute("SELECT user_id FROM users")).fetchall()
    sent = 0
    for u in users:
        try:
            await bot.copy_message(u[0], message.chat.id, message.message_id)
            sent += 1
        except Exception: pass
    await message.answer(f"✅ پیام به {sent} کاربر ارسال شد.", reply_markup=admin_reply_menu())

@dp.callback_query(F.data == "msg_direct")
async def start_direct(call: CallbackQuery, state: FSMContext):
    await call.answer()
    await call.message.edit_text("آیدی عددی کاربر مقصد را وارد کنید:")
    await state.set_state(AdminSettingsState.direct_user_id)

@dp.message(AdminSettingsState.direct_user_id)
async def get_direct_uid(message: Message, state: FSMContext):
    if not message.text.isdigit(): return
    await state.update_data(uid=int(message.text))
    await message.answer("متن پیام خود را ارسال کنید:")
    await state.set_state(AdminSettingsState.direct_msg)

@dp.message(AdminSettingsState.direct_msg)
async def send_direct_done(message: Message, state: FSMContext):
    data = await state.get_data()
    await state.clear()
    try:
        await bot.send_message(data["uid"], f"📩 <b>پیام از طرف مدیریت:</b>\n\n{message.text}")
        await message.answer("✅ پیام ارسال شد.", reply_markup=admin_reply_menu())
    except Exception as e:
        await message.answer(f"❌ ارسال ناموفق: {e}", reply_markup=admin_reply_menu())

@dp.message(F.text == "👤 مدیریت کاربران و آمار")
async def users_and_stats(message: Message, state: FSMContext):
    if message.from_user.id not in config.get_cfg()["ADMINS"]: return
    async with aiosqlite.connect(DB_NAME) as db:
        u_count = (await (await db.execute("SELECT COUNT(*) FROM users")).fetchone())[0]
        p_count = (await (await db.execute("SELECT COUNT(*) FROM panels")).fetchone())[0]
        o_count = (await (await db.execute("SELECT COUNT(*) FROM orders")).fetchone())[0]
    await message.answer(
        f"📊 <b>آمار کلی ربات:</b>\n👥 کاربران: {u_count} | 🖥 پنل‌ها: {p_count} | 📦 سفارش‌ها: {o_count}\n\n"
        f"برای تغییر موجودی یک کاربر، <b>آیدی عددی</b> او را بفرستید:"
    )
    await state.set_state(AdminSettingsState.user_target)

@dp.message(AdminSettingsState.user_target)
async def get_target_u(message: Message, state: FSMContext):
    if not message.text.isdigit(): return
    await state.update_data(tid=int(message.text))
    await message.answer("مبلغ تغییر موجودی را وارد کنید (مثلاً 50000 یا -50000):")
    await state.set_state(AdminSettingsState.user_bal)

@dp.message(AdminSettingsState.user_bal)
async def set_target_bal(message: Message, state: FSMContext):
    data = await state.get_data()
    try: ch = int(message.text)
    except ValueError: return
    async with aiosqlite.connect(DB_NAME) as db:
        await db.execute("UPDATE users SET balance = balance + ? WHERE user_id = ?", (ch, data["tid"]))
        await db.commit()
    await state.clear()
    await message.answer("✅ موجودی کاربر تغییر کرد.", reply_markup=admin_reply_menu())

@dp.message(F.text == "🛍 خرید پنل نمایندگی")
async def buy_service(message: Message):
    if not await check_sub(message.from_user.id): return
    async with aiosqlite.connect(DB_NAME) as db:
        plans = await (await db.execute("SELECT id, title, price FROM plans")).fetchall()
    if not plans:
        await message.answer("در حال حاضر پلنی برای فروش موجود نیست.")
        return
    buttons = [[InlineKeyboardButton(text=f"{p[1]} | {p[2]:,} تومان", callback_data=f"buyplan_{p[0]}")] for p in plans]
    await message.answer("🛍 <b>لیست پلن‌های نمایندگی:</b>\nجهت مشاهده جزئیات و خرید روی پلن کلیک کنید:", reply_markup=InlineKeyboardMarkup(inline_keyboard=buttons))

@dp.message(F.text == "💰 تعرفه ها")
async def show_tariffs(message: Message):
    if not await check_sub(message.from_user.id): return
    async with aiosqlite.connect(DB_NAME) as db:
        plans = await (await db.execute("SELECT title, price, days, volume_gb, user_limit FROM plans")).fetchall()
    if not plans:
        await message.answer("هنوز تعرفه‌ای ثبت نشده است.")
        return
    txt = "💰 <b>لیست تعرفه‌ها و مشخصات پنل‌های نمایندگی:</b>\n\n"
    for p in plans:
        txt += (
            f"🔹 <b>{p[0]}</b>\n"
            f"💳 قیمت: <b>{p[1]:,} تومان</b>\n"
            f"⏳ زمان: {fmt_val(p[2], 'روز')} | 📊 حجم: {fmt_val(p[3], 'گیگ')} | 👥 یوزر: {fmt_val(p[4], 'کاربر')}\n"
            f"〰️〰️〰️〰️〰️\n"
        )
    await message.answer(txt)

@dp.callback_query(F.data.startswith("buyplan_"))
async def confirm_buy_plan(call: CallbackQuery):
    await call.answer()
    plan_id = call.data.split("_")[1]
    async with aiosqlite.connect(DB_NAME) as db:
        plan = await (await db.execute("SELECT title, price, days, volume_gb, user_limit FROM plans WHERE id = ?", (plan_id,))).fetchone()
        user = await (await db.execute("SELECT balance FROM users WHERE user_id = ?", (call.from_user.id,))).fetchone()
    if not plan: return
    text = (
        f"📦 <b>مشخصات پنل انتخابی:</b>\n\n"
        f"🔹 نام پلن: <b>{plan[0]}</b>\n"
        f"⏳ تایم پنل: <b>{fmt_val(plan[2], 'روز')}</b>\n"
        f"📊 حجم پنل: <b>{fmt_val(plan[3], 'گیگابایت')}</b>\n"
        f"👥 محدودیت یوزر: <b>{fmt_val(plan[4], 'کاربر')}</b>\n"
        f"〰️〰️〰️〰️〰️\n"
        f"💳 مبلغ قابل پرداخت: <b>{plan[1]:,} تومان</b>\n"
        f"💰 موجودی فعلی شما: {user[0]:,} تومان\n\n"
        f"👇 <b>نحوه انتخاب نام کاربری (Username) پنل را مشخص کنید:</b>"
    )
    kb = InlineKeyboardMarkup(inline_keyboard=[
        [InlineKeyboardButton(text="✍️ وارد کردن نام کاربری دلخواه", callback_data=f"uname_custom_{plan_id}")],
        [InlineKeyboardButton(text="🎲 ساخت خودکار (تصادفی)", callback_data=f"uname_auto_{plan_id}")]
    ])
    await call.message.edit_text(text, reply_markup=kb)

@dp.callback_query(F.data.startswith("uname_custom_"))
async def ask_custom_uname(call: CallbackQuery, state: FSMContext):
    plan_id = call.data.split("_")[2]
    async with aiosqlite.connect(DB_NAME) as db:
        plan = await (await db.execute("SELECT price FROM plans WHERE id = ?", (plan_id,))).fetchone()
        user = await (await db.execute("SELECT balance FROM users WHERE user_id = ?", (call.from_user.id,))).fetchone()
    if user[0] < plan[0]:
        await call.answer("❌ موجودی حساب شما کافی نیست! ابتدا حساب را شارژ کنید.", show_alert=True)
        return
    await call.answer()
    await state.update_data(plan_id=plan_id)
    await call.message.edit_text("✍️ <b>نام کاربری (Username) دلخواه</b> خود را به انگلیسی وارد کنید (حداقل ۳ حرف، فقط حروف انگلیسی و اعداد):\nمثال: <code>ali_vpn</code>")
    await state.set_state(BuyUserState.custom_username)

@dp.message(BuyUserState.custom_username)
async def receive_custom_uname(message: Message, state: FSMContext):
    data = await state.get_data()
    custom_u = message.text.strip()
    if not custom_u.isalnum() and "_" not in custom_u or len(custom_u) < 3:
        await message.answer("❌ نام کاربری نامعتبر است! فقط حروف انگلیسی، اعداد و زیرخط (_) مجاز است (حداقل ۳ کاراکتر):")
        return
    await state.clear()
    await execute_panel_purchase(message, message.from_user.id, data["plan_id"], custom_u)

@dp.callback_query(F.data.startswith("uname_auto_"))
async def run_auto_uname(call: CallbackQuery):
    plan_id = call.data.split("_")[2]
    await call.answer()
    await execute_panel_purchase(call.message, call.from_user.id, plan_id, None, is_edit=True)

async def execute_panel_purchase(msg_obj, user_id, plan_id, custom_username, is_edit=False):
    async with aiosqlite.connect(DB_NAME) as db:
        plan = await (await db.execute("SELECT title, price, panel_id, days, volume_gb, user_limit FROM plans WHERE id = ?", (plan_id,))).fetchone()
        user = await (await db.execute("SELECT balance FROM users WHERE user_id = ?", (user_id,))).fetchone()
        panel = await (await db.execute("SELECT name, panel_type, url, username, password FROM panels WHERE id = ?", (plan[2],))).fetchone()

        if not panel:
            await msg_obj.answer("❌ پنل متصل به این پلن یافت نشد!")
            return
        if user[0] < plan[1]:
            await msg_obj.answer("❌ موجودی حساب شما کافی نیست! ابتدا از بخش «💸 شارژ حساب» اقدام کنید.")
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

        new_balance = user[0] - plan[1]
        await db.execute("UPDATE users SET balance = ? WHERE user_id = ?", (new_balance, user_id))
        order_details = (
            f"📌 پنل: <b>{panel[0]}</b> ({plan[0]})\n"
            f"🌐 آدرس ورود: <code>{panel[2]}</code>\n"
            f"👤 نام کاربری اختصاصی: <code>{res['username']}</code>\n"
            f"🔑 رمز عبور اختصاصی: <code>{res['password']}</code>\n"
            f"⏳ تایم: {fmt_val(plan[3], 'روز')} | 📊 حجم: {fmt_val(plan[4], 'گیگ')} | 👥 یوزر: {fmt_val(plan[5], 'کاربر')}"
        )
        exp_ts = int(time.time()) + (int(plan[3]) * 86400) if int(plan[3]) > 0 else 0
        await db.execute("INSERT INTO orders (user_id, plan_id, panel_id, admin_username, expire_ts, details) VALUES (?, ?, ?, ?, ?, ?)", (user_id, plan_id, plan[2], res["username"], exp_ts, order_details))
        await db.commit()

    await status_msg.edit_text(f"🎉 <b>پنل اختصاصی شما با موفقیت ساخته شد!</b>\n\n{order_details}\n\n💰 موجودی باقیمانده: {new_balance:,} تومان")
    for admin in config.get_cfg()["ADMINS"]:
        try:
            await bot.send_message(admin, f"🔔 <b>فروش موفق!</b>\n👤 خریدار: <code>{user_id}</code>\n{order_details}")
        except Exception: pass

@dp.message(F.text == "🧪 دریافت پنل تست")
async def get_test_panel(message: Message, state: FSMContext):
    if not await check_sub(message.from_user.id): return
    cfg = config.get_cfg()
    if not cfg.get("TEST_ENABLED") or cfg.get("TEST_PANEL_ID", 0) == 0:
        await message.answer("⚠️ در حال حاضر بخش دریافت تست غیرفعال است یا پنلی برای تست تنظیم نشده.")
        return

    async with aiosqlite.connect(DB_NAME) as db:
        u = await (await db.execute("SELECT used_test FROM users WHERE user_id = ?", (message.from_user.id,))).fetchone()
    if u and u[0] == 1 and message.from_user.id not in cfg["ADMINS"]:
        await message.answer("❌ شما قبلاً یک بار اشتراک تست رایگان خود را دریافت کرده‌اید.")
        return

    kb = InlineKeyboardMarkup(inline_keyboard=[
        [InlineKeyboardButton(text="✍️ وارد کردن نام دلخواه", callback_data="test_uname_custom")],
        [InlineKeyboardButton(text="🎲 ساخت خودکار تست", callback_data="test_uname_auto")]
    ])
    await message.answer(
        f"🧪 <b>مشخصات اشتراک تست رایگان:</b>\n"
        f"⏳ تایم: {fmt_val(cfg.get('TEST_HOURS', 24), 'ساعت')}\n"
        f"📊 حجم: {fmt_val(cfg.get('TEST_VOLUME_GB', 1), 'گیگابایت')}\n\n"
        f"نحوه ساخت را انتخاب کنید:",
        reply_markup=kb
    )

@dp.callback_query(F.data == "test_uname_custom")
async def ask_test_custom_u(call: CallbackQuery, state: FSMContext):
    await call.answer()
    await call.message.edit_text("✍️ نام دلخواه خود را به انگلیسی برای اکانت تست وارد کنید:")
    await state.set_state(TestUserState.custom_username)

@dp.message(TestUserState.custom_username)
async def run_test_custom_u(message: Message, state: FSMContext):
    cu = message.text.strip()
    if not cu.isalnum() and "_" not in cu or len(cu) < 3:
        await message.answer("❌ فقط حروف انگلیسی و اعداد مجاز است:")
        return
    await state.clear()
    await execute_test_creation(message, message.from_user.id, cu)

@dp.callback_query(F.data == "test_uname_auto")
async def run_test_auto_u(call: CallbackQuery):
    await call.answer()
    await execute_test_creation(call.message, call.from_user.id, None, is_edit=True)

async def execute_test_creation(msg_obj, user_id, custom_username, is_edit=False):
    cfg = config.get_cfg()
    async with aiosqlite.connect(DB_NAME) as db:
        panel = await (await db.execute("SELECT name, panel_type, url, username, password FROM panels WHERE id = ?", (cfg["TEST_PANEL_ID"],))).fetchone()
    if not panel:
        await msg_obj.answer("❌ پنل تست در تنظیمات یافت نشد.")
        return

    wait_txt = "⏳ <b>در حال ساخت لینک تست...</b>"
    smsg = await (msg_obj.edit_text(wait_txt) if is_edit else msg_obj.answer(wait_txt))

    ok, res = await create_test_sub_user(
        base_url=panel[2], sudo_user=panel[3], sudo_pass=panel[4],
        hours=cfg.get("TEST_HOURS", 24), volume_gb=cfg.get("TEST_VOLUME_GB", 1),
        custom_username=custom_username
    )
    if not ok:
        await smsg.edit_text(f"❌ خطا در ساخت لینک تست:\n<code>{res}</code>")
        return

    async with aiosqlite.connect(DB_NAME) as db:
        await db.execute("UPDATE users SET used_test = 1 WHERE user_id = ?", (user_id,))
        await db.commit()

    await smsg.edit_text(
        f"✅ <b>لینک اشتراک تست رایگان شما آماده شد!</b>\n\n"
        f"👤 شناسه: <code>{res['username']}</code>\n"
        f"⏳ اعتبار: {fmt_val(cfg.get('TEST_HOURS', 24), 'ساعت')} | 📊 حجم: {fmt_val(cfg.get('TEST_VOLUME_GB', 1), 'گیگ')}\n\n"
        f"🔗 <b>لینک سابسکریپشن (برای کپی لمس کنید):</b>\n"
        f"<code>{res['sub_url']}</code>"
    )

@dp.message(F.text == "💸 شارژ حساب")
async def wallet_menu(message: Message):
    async with aiosqlite.connect(DB_NAME) as db:
        row = await (await db.execute("SELECT balance FROM users WHERE user_id = ?", (message.from_user.id,))).fetchone()
    kb = InlineKeyboardMarkup(inline_keyboard=[[InlineKeyboardButton(text="💳 شارژ حساب (کارت به کارت)", callback_data="deposit_card")]])
    await message.answer(f"💰 موجودی کیف پول شما: <b>{row[0]:,} تومان</b>", reply_markup=kb)

@dp.callback_query(F.data == "deposit_card")
async def deposit_start(call: CallbackQuery, state: FSMContext):
    await call.answer()
    await call.message.edit_text("مبلغ مورد نظر برای شارژ حساب را به <b>تومان</b> وارد کنید:")
    await state.set_state(DepositState.amount)

@dp.message(DepositState.amount)
async def deposit_amount(message: Message, state: FSMContext):
    if not message.text.isdigit():
        await message.answer("لطفاً فقط عدد وارد کنید:")
        return
    cfg = config.get_cfg()
    await state.update_data(amount=int(message.text))
    await message.answer(f"لطفاً مبلغ <b>{int(message.text):,} تومان</b> را به شماره کارت زیر واریز کرده و <b>عکس رسید</b> را ارسال کنید:\n\n💳 <code>{cfg.get('CARD_NUMBER')}</code>")
    await state.set_state(DepositState.receipt)

@dp.message(F.photo, DepositState.receipt)
async def deposit_receipt(message: Message, state: FSMContext):
    data = await state.get_data()
    amount, user_id = data["amount"], message.from_user.id
    async with aiosqlite.connect(DB_NAME) as db:
        cursor = await db.execute("INSERT INTO payments (user_id, amount) VALUES (?, ?)", (user_id, amount))
        pay_id = cursor.lastrowid
        await db.commit()
    await state.clear()
    await message.answer("✅ رسید شما دریافت شد و پس از تایید مدیریت، موجودی شما شارژ خواهد شد.")
    kb = InlineKeyboardMarkup(inline_keyboard=[[
        InlineKeyboardButton(text="✅ تایید واریز", callback_data=f"apppay_{pay_id}_{user_id}_{amount}"),
        InlineKeyboardButton(text="❌ رد واریز", callback_data=f"rejpay_{pay_id}_{user_id}")
    ]])
    for admin in config.get_cfg()["ADMINS"]:
        try:
            await bot.send_photo(admin, message.photo[-1].file_id, caption=f"🧾 <b>رسید جدید</b>\nکاربر: <code>{user_id}</code>\nمبلغ: <b>{amount:,} تومان</b>", reply_markup=kb)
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

@dp.message(F.text == "👥 زیرمجموعه‌گیری")
async def referral_info(message: Message):
    me = await bot.get_me()
    cfg = config.get_cfg()
    async with aiosqlite.connect(DB_NAME) as db:
        cnt = (await (await db.execute("SELECT COUNT(*) FROM users WHERE invited_by = ?", (message.from_user.id,))).fetchone())[0]
    link = f"https://t.me/{me.username}?start={message.from_user.id}"
    await message.answer(
        f"👥 <b>سیستم کسب درآمد و زیرمجموعه‌گیری:</b>\n\n"
        f"🎁 پاداش دعوت هر نفر: <b>{cfg.get('REF_BONUS', 0):,} تومان</b>\n"
        f"👤 تعداد دعوت‌های موفق شما: <b>{cnt} نفر</b>\n\n"
        f"🔗 لینک دعوت اختصاصی شما:\n<code>{link}</code>"
    )

@dp.message(F.text == "🧩 راهنما")
async def show_help(message: Message):
    cfg = config.get_cfg()
    await message.answer(cfg.get("HELP_TEXT", "راهنمایی تنظیم نشده است."))

@dp.message(F.text == "📊 مدیریت پنل")
async def my_services(message: Message):
    async with aiosqlite.connect(DB_NAME) as db:
        orders = await (await db.execute("SELECT id, admin_username FROM orders WHERE user_id = ? AND admin_username != ''", (message.from_user.id,))).fetchall()
    if not orders:
        await message.answer("📊 شما هنوز پنل نمایندگی فعالی ندارید.")
        return
    kb = [[InlineKeyboardButton(text=f"📦 {o[1]}", callback_data=f"view_ord_{o[0]}")] for o in orders]
    await message.answer(
        "🛍 <b>اشتراک‌های خریداری‌شده توسط شما</b>\n"
        "👤 برای مشاهده اطلاعات و مدیریت، روی نام کاربری کلیک کنید:",
        reply_markup=InlineKeyboardMarkup(inline_keyboard=kb)
    )

@dp.callback_query(F.data == "back_orders_list")
async def back_to_orders_list(call: CallbackQuery, state: FSMContext):
    await state.clear()
    await call.answer()
    async with aiosqlite.connect(DB_NAME) as db:
        orders = await (await db.execute("SELECT id, admin_username FROM orders WHERE user_id = ? AND admin_username != ''", (call.from_user.id,))).fetchall()
    if not orders:
        await call.message.edit_text("📊 شما هیچ پنل فعالی ندارید.")
        return
    kb = [[InlineKeyboardButton(text=f"📦 {o[1]}", callback_data=f"view_ord_{o[0]}")] for o in orders]
    await call.message.edit_text(
        "🛍 <b>اشتراک‌های خریداری‌شده توسط شما</b>\n"
        "👤 برای مشاهده اطلاعات و مدیریت، روی نام کاربری کلیک کنید:",
        reply_markup=InlineKeyboardMarkup(inline_keyboard=kb)
    )

@dp.callback_query(F.data.startswith("view_ord_"))
async def view_single_order(call: CallbackQuery):
    await call.answer()
    oid = int(call.data.split("_")[2])
    async with aiosqlite.connect(DB_NAME) as db:
        o = await (await db.execute("SELECT id, details, created_at, expire_ts, is_expired, admin_username FROM orders WHERE id = ? AND user_id = ?", (oid, call.from_user.id))).fetchone()
    if not o:
        await call.message.edit_text("❌ این پنل یافت نشد.")
        return
    now_ts = int(time.time())
    exp_ts = o[3] or 0
    if exp_ts == 0:
        rem_str = "نامحدود ♾"
    elif o[4] == 1 or exp_ts <= now_ts:
        rem_str = "🔴 منقضی شده"
    else:
        diff = exp_ts - now_ts
        rem_str = f"🟢 {diff // 86400} روز و {(diff % 86400) // 3600} ساعت"

    txt = (
        f"🖥 <b>مدیریت پنل <code>{o[5]}</code></b>\n\n"
        f"{o[1]}\n"
        f"⏳ وضعیت زمان: <b>{rem_str}</b>\n"
        f"📅 تاریخ ساخت: {o[2]}"
    )
    kb = InlineKeyboardMarkup(inline_keyboard=[
        [InlineKeyboardButton(text="🔄 تمدید زمان و حجم", callback_data=f"renew_ord_{oid}"),
         InlineKeyboardButton(text="⚙️ تغییر پسورد", callback_data=f"chpass_ord_{oid}")],
        [InlineKeyboardButton(text="🗑 حذف پنل", callback_data=f"del_ord_ask_{oid}"),
         InlineKeyboardButton(text="🔙 بازگشت به لیست", callback_data="back_orders_list")]
    ])
    await call.message.edit_text(txt, reply_markup=kb)

@dp.callback_query(F.data.startswith("chpass_ord_"))
async def ask_new_panel_pass(call: CallbackQuery, state: FSMContext):
    await call.answer()
    oid = int(call.data.split("_")[2])
    await state.update_data(oid=oid)
    await call.message.edit_text(
        "🔑 <b>رمز عبور جدید</b> برای پنل را وارد کنید:\n"
        "⚠️ <i>شرایط: حداقل ۱۲ کاراکتر شامل حروف انگلیسی، حداقل ۲ عدد و ۱ کاراکتر خاص (مثل @ یا #)</i>\n"
        "مثال: <code>Pass@12345678</code>"
    )
    await state.set_state(ChangePassState.new_pass)

@dp.message(ChangePassState.new_pass)
async def save_new_panel_pass(message: Message, state: FSMContext):
    new_p = message.text.strip()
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
    lines = o[2].splitlines()
    new_lines = [f"🔑 رمز عبور اختصاصی: <code>{new_p}</code>" if "رمز عبور" in ln else ln for ln in lines]
    async with aiosqlite.connect(DB_NAME) as db:
        await db.execute("UPDATE orders SET details = ? WHERE id = ?", ("\n".join(new_lines), oid))
        await db.commit()
    await state.clear()
    await message.answer(f"✅ رمز عبور پنل <code>{o[1]}</code> با موفقیت به <code>{new_p}</code> تغییر یافت!")

@dp.callback_query(F.data.startswith("del_ord_ask_"))
async def confirm_del_order(call: CallbackQuery):
    await call.answer()
    oid = int(call.data.split("_")[3])
    kb = InlineKeyboardMarkup(inline_keyboard=[
        [InlineKeyboardButton(text="✅ بله، حذف شود", callback_data=f"del_ord_yes_{oid}"),
         InlineKeyboardButton(text="❌ انصراف", callback_data=f"view_ord_{oid}")]
    ])
    await call.message.edit_text("⚠️ آیا از حذف کامل این پنل مطمئن هستید؟ (این عملیات غیرقابل بازگشت است)", reply_markup=kb)

@dp.callback_query(F.data.startswith("del_ord_yes_"))
async def execute_del_order(call: CallbackQuery):
    await call.answer()
    oid = int(call.data.split("_")[3])
    async with aiosqlite.connect(DB_NAME) as db:
        o = await (await db.execute("SELECT panel_id, admin_username FROM orders WHERE id = ? AND user_id = ?", (oid, call.from_user.id))).fetchone()
        if o:
            panel = await (await db.execute("SELECT url, username, password FROM panels WHERE id = ?", (o[0],))).fetchone()
            if panel:
                await disable_reseller_admin(panel[0], panel[1], panel[2], o[1])
            await db.execute("DELETE FROM orders WHERE id = ?", (oid,))
            await db.commit()
    await call.message.edit_text("🗑 پنل با موفقیت حذف شد.")

@dp.callback_query(F.data.startswith("renew_ord_"))
async def choose_renew_plan(call: CallbackQuery):
    await call.answer()
    oid = int(call.data.split("_")[2])
    async with aiosqlite.connect(DB_NAME) as db:
        ord_row = await (await db.execute("SELECT panel_id, admin_username FROM orders WHERE id = ? AND user_id = ?", (oid, call.from_user.id))).fetchone()
        if not ord_row:
            return
        rpacks = await (await db.execute("SELECT id, title, price, days, volume_gb, user_limit FROM renew_packs WHERE panel_id = ?", (ord_row[0],))).fetchall()
        plans = await (await db.execute("SELECT id, title, price, days, volume_gb, user_limit FROM plans WHERE panel_id = ?", (ord_row[0],))).fetchall()
    if not rpacks and not plans:
        await call.message.edit_text("❌ هیچ بسته تمدید یا پلنی برای این سرور ثبت نشده است.")
        return
    kb = []
    for p in rpacks:
        mode_tag = "یوزری نامحدود" if (p[4] == 0 and p[5] > 0) else ("حجمی" if (p[4] > 0 and p[5] == 0) else "ترکیبی")
        label = f"🔄 {p[1]} ({mode_tag}) | {p[2]:,} ت"
        kb.append([InlineKeyboardButton(text=label, callback_data=f"dorenew_{oid}_rp_{p[0]}")])
    for p in plans:
        mode_tag = "یوزری نامحدود" if (p[4] == 0 and p[5] > 0) else ("حجمی" if (p[4] > 0 and p[5] == 0) else "ترکیبی")
        label = f"📦 {p[1]} ({mode_tag}) | {p[2]:,} ت"
        kb.append([InlineKeyboardButton(text=label, callback_data=f"dorenew_{oid}_pl_{p[0]}")])
    kb.append([InlineKeyboardButton(text="🔙 بازگشت", callback_data=f"view_ord_{oid}")])
    await call.message.edit_text(
        f"🔄 <b>تمدید حجم/زمان یا تبدیل نوع پنل <code>{ord_row[1]}</code></b>\n\n"
        f"💡 <i>می‌توانید سرویس خود را به «حجمی» یا «یوزری نامحدود تایم‌دار» تبدیل کنید یا حجم اضافه بخرید:</i>",
        reply_markup=InlineKeyboardMarkup(inline_keyboard=kb)
    )

@dp.callback_query(F.data.startswith("dorenew_"))
async def execute_renew_plan(call: CallbackQuery):
    parts = call.data.split("_")
    oid = int(parts[1])
    src_type = parts[2] if len(parts) == 4 else "pl"
    plan_id = int(parts[3] if len(parts) == 4 else parts[2])
    tbl = "renew_packs" if src_type == "rp" else "plans"
    user_id = call.from_user.id
    async with aiosqlite.connect(DB_NAME) as db:
        ord_row = await (await db.execute("SELECT panel_id, admin_username, expire_ts FROM orders WHERE id = ? AND user_id = ?", (oid, user_id))).fetchone()
        plan = await (await db.execute(f"SELECT title, price, days, volume_gb, user_limit FROM {tbl} WHERE id = ?", (plan_id,))).fetchone()
        user = await (await db.execute("SELECT balance FROM users WHERE user_id = ?", (user_id,))).fetchone()
        if not ord_row or not plan:
            await call.answer("❌ اطلاعات یافت نشد!", show_alert=True)
            return
        panel = await (await db.execute("SELECT name, url, username, password FROM panels WHERE id = ?", (ord_row[0],))).fetchone()
        if user[0] < plan[1]:
            await call.answer("❌ موجودی کیف پول شما کافی نیست!", show_alert=True)
            return

        await call.answer()
        await call.message.edit_text("⏳ <b>در حال تمدید و اعمال تغییرات روی پنل...</b>")

        ok, res = await renew_reseller_admin(
            base_url=panel[1], sudo_user=panel[2], sudo_pass=panel[3],
            target_username=ord_row[1], add_days=plan[2], add_volume_gb=plan[3], add_user_limit=plan[4]
        )
        if not ok:
            await call.message.edit_text(f"❌ <b>خطا در تمدید پنل:</b>\n<code>{res}</code>")
            return

        new_balance = user[0] - plan[1]
        now_ts = int(time.time())
        cur_exp = ord_row[2] or 0
        new_exp_ts = 0 if int(plan[2]) == 0 else ((cur_exp if cur_exp > now_ts else now_ts) + (int(plan[2]) * 86400))

        await db.execute("UPDATE users SET balance = ? WHERE user_id = ?", (new_balance, user_id))
        await db.execute("UPDATE orders SET expire_ts = ?, is_expired = 0 WHERE id = ?", (new_exp_ts, oid))
        await db.commit()

    await call.message.edit_text(
        f"✅ <b>پنل <code>{ord_row[1]}</code> با موفقیت تمدید/تبدیل شد!</b>\n\n"
        f"📦 بسته: <b>{plan[0]}</b>\n"
        f"⏳ زمان: {fmt_val(plan[2], 'روز')}\n"
        f"📊 حجم: {fmt_val(plan[3], 'گیگ')}\n"
        f"👥 یوزر: {fmt_val(plan[4], 'کاربر')}\n"
        f"💰 موجودی باقیمانده: {new_balance:,} تومان"
    )

@dp.message(F.text == "👤 حساب کاربری")
async def user_profile(message: Message):
    async with aiosqlite.connect(DB_NAME) as db:
        row = await (await db.execute("SELECT balance, joined_at FROM users WHERE user_id = ?", (message.from_user.id,))).fetchone()
    await message.answer(f"👤 <b>اطلاعات حساب کاربری:</b>\n\n🆔 آیدی عددی: <code>{message.from_user.id}</code>\n💰 موجودی کیف پول: <b>{row[0]:,} تومان</b>\n📅 تاریخ عضویت: {row[1]}")

@dp.message(F.text == "☎️ پشتیبانی")
async def support_info(message: Message):
    await message.answer(f"جهت ارتباط با پشتیبانی به آیدی زیر پیام دهید:\n{config.get_cfg().get('SUPPORT_ID', '@Support')}")

async def expiry_watcher():
    while True:
        try:
            now_ts = int(time.time())
            async with aiosqlite.connect(DB_NAME) as db:
                expired_rows = await (await db.execute(
                    "SELECT id, user_id, panel_id, admin_username FROM orders WHERE expire_ts > 0 AND expire_ts <= ? AND is_expired = 0",
                    (now_ts,)
                )).fetchall()
                for row in expired_rows:
                    oid, uid, pid, adm_u = row
                    panel = await (await db.execute("SELECT url, username, password FROM panels WHERE id = ?", (pid,))).fetchone()
                    if panel and adm_u:
                        await disable_reseller_admin(panel[0], panel[1], panel[2], adm_u)
                    await db.execute("UPDATE orders SET is_expired = 1 WHERE id = ?", (oid,))
                    await db.commit()
                    try:
                        await bot.send_message(uid, f"⚠️ <b>پایان اعتبار پنل!</b>\nمدت زمان پنل <code>{adm_u}</code> به پایان رسید و غیرفعال شد. جهت تمدید با پشتیبانی در ارتباط باشید.")
                    except Exception:
                        pass
        except Exception:
            pass
        await asyncio.sleep(600)

async def main():
    await init_db()
    asyncio.create_task(expiry_watcher())
    await dp.start_polling(bot)

if __name__ == "__main__":
    asyncio.run(main())
EOF

python3 config.py < /dev/tty

cat << "EOF" > /etc/systemd/system/panel_shop_bot.service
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
EOF

systemctl daemon-reload
systemctl enable panel_shop_bot
systemctl restart panel_shop_bot
echo "🎉 ربات با تمام امکانات جدید آپدیت و اجرا شد!"
