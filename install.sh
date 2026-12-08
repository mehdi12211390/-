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
        await db.execute("CREATE TABLE IF NOT EXISTS payments (id INTEGER PRIMARY KEY AUTOINCREMENT, user_id INTEGER, amount INTEGER, status TEXT DEFAULT 'pending')")
        await db.execute("CREATE TABLE IF NOT EXISTS orders (id INTEGER PRIMARY KEY AUTOINCREMENT, user_id INTEGER, plan_id INTEGER, details TEXT, created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP)")
        
        for col_sql in [
            "ALTER TABLE plans ADD COLUMN volume_gb INTEGER DEFAULT 0",
            "ALTER TABLE plans ADD COLUMN user_limit INTEGER DEFAULT 0",
            "ALTER TABLE users ADD COLUMN invited_by INTEGER DEFAULT 0",
            "ALTER TABLE users ADD COLUMN used_test INTEGER DEFAULT 0"
        ]:
            try:
                await db.execute(col_sql)
            except Exception:
                pass
        await db.commit()
EOF

cat << "EOF" > panel_api.py
import aiohttp, random, string, time, re

def gen_creds(custom_user=None, prefix="panel"):
    if custom_user:
        clean_u = re.sub(r'[^a-zA-Z0-9_]', '', custom_user)
        username = clean_u if len(clean_u) >= 3 else f"{prefix}_{''.join(random.choices(string.digits, k=5))}"
    else:
        username = f"{prefix}_{''.join(random.choices(string.digits, k=5))}"
    chars = string.ascii_letters + string.digits
    password = ''.join(random.choices(chars, k=12))
    return username, password

async def create_reseller_admin(panel_type, base_url, sudo_user, sudo_pass, days=0, hours=0, volume_gb=0, user_limit=0, custom_username=None):
    base_url = base_url.rstrip("/")
    new_user, new_pass = gen_creds(custom_username, "panel")
    
    data_limit_bytes = int(volume_gb) * (1024 ** 3) if int(volume_gb) > 0 else None
    max_users = int(user_limit) if int(user_limit) > 0 else None
    total_sec = (int(days) * 86400) + (int(hours) * 3600)
    expire_ts = int(time.time()) + total_sec if total_sec > 0 else None

    connector = aiohttp.TCPConnector(ssl=False)
    async with aiohttp.ClientSession(connector=connector) as session:
        token_url = f"{base_url}/api/admin/token"
        async with session.post(token_url, data={"username": sudo_user, "password": sudo_pass}) as resp:
            if resp.status != 200:
                err_txt = await resp.text()
                return False, f"خطا در ورود به پنل ({resp.status}): {err_txt}"
            token_data = await resp.json()
            access_token = token_data.get("access_token")

        headers = {
            "Authorization": f"Bearer {access_token}",
            "Content-Type": "application/json"
        }

        admin_url = f"{base_url}/api/admin"
        payload = {
            "username": new_user,
            "password": new_pass,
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

        async with session.post(admin_url, json=payload, headers=headers) as resp:
            if resp.status in (200, 201):
                return True, {"username": new_user, "password": new_pass}
            if resp.status == 409:
                return False, "این نام کاربری قبلاً در پنل ثبت شده است! نام کاربری دیگری انتخاب کنید."
            
            basic_payload = {
                "username": new_user,
                "password": new_pass,
                "is_sudo": False
            }
            async with session.post(admin_url, json=basic_payload, headers=headers) as resp2:
                if resp2.status in (200, 201):
                    return True, {"username": new_user, "password": new_pass}
                err_txt = await resp2.text()
                return False, f"خطا در ساخت ادمین جدید ({resp2.status}): {err_txt}"
EOF

cat << "EOF" > bot.py
import asyncio, logging, aiosqlite
from aiogram import Bot, Dispatcher, F
from aiogram.enums import ParseMode
from aiogram.client.default import DefaultBotProperties
from aiogram.filters import CommandStart, CommandObject
from aiogram.fsm.context import FSMContext
from aiogram.fsm.state import State, StatesGroup
from aiogram.types import Message, CallbackQuery, ReplyKeyboardMarkup, KeyboardButton, InlineKeyboardMarkup, InlineKeyboardButton
import config
from database import init_db, DB_NAME
from panel_api import create_reseller_admin

logging.basicConfig(level=logging.INFO)
bot = Bot(token=config.BOT_TOKEN, default=DefaultBotProperties(parse_mode=ParseMode.HTML))
dp = Dispatcher()

class AddPanelState(StatesGroup):
    name = State()
    panel_type = State()
    url = State()
    username = State()
    password = State()

class AddPlanState(StatesGroup):
    panel_id = State()
    title = State()
    price = State()
    days = State()
    volume_gb = State()
    user_limit = State()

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

# --- مدیریت پنل‌ها و پلن‌ها ---
@dp.message(F.text == "🖥 مدیریت پنل‌ها و پلن‌ها")
async def panels_plans_hub(message: Message):
    if message.from_user.id not in config.get_cfg()["ADMINS"]: return
    kb = InlineKeyboardMarkup(inline_keyboard=[
        [InlineKeyboardButton(text="➕ افزودن پنل جدید", callback_data="admin_add_panel"),
         InlineKeyboardButton(text="🖥 لیست پنل‌ها", callback_data="admin_list_panels")],
        [InlineKeyboardButton(text="➕ افزودن پلن فروش", callback_data="admin_add_plan"),
         InlineKeyboardButton(text="📋 لیست پلن‌ها", callback_data="admin_list_plans")]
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

# --- تنظیمات تست ---
@dp.message(F.text == "🧪 تنظیمات تست")
async def test_settings_menu(message: Message):
    if message.from_user.id not in config.get_cfg()["ADMINS"]: return
    cfg = config.get_cfg()
    status = "✅ فعال" if cfg.get("TEST_ENABLED") else "❌ غیرفعال"
    text = (
        f"🧪 <b>تنظیمات پنل تست رایگان:</b>\n\n"
        f"🔘 وضعیت تست: <b>{status}</b>\n"
        f"🖥 آیدی پنل متصل: <b>{cfg.get('TEST_PANEL_ID', 0)}</b>\n"
        f"⏳ تایم تست: <b>{fmt_val(cfg.get('TEST_HOURS', 24), 'ساعت')}</b>\n"
        f"📊 حجم تست: <b>{fmt_val(cfg.get('TEST_VOLUME_GB', 1), 'گیگابایت')}</b>\n"
        f"👥 محدودیت یوزر: <b>{fmt_val(cfg.get('TEST_USER_LIMIT', 2), 'کاربر')}</b>"
    )
    kb = InlineKeyboardMarkup(inline_keyboard=[
        [InlineKeyboardButton(text="🔄 تغییر وضعیت (فعال/غیرفعال)", callback_data="test_toggle")],
        [InlineKeyboardButton(text="🖥 انتخاب پنل تست", callback_data="test_set_panel"),
         InlineKeyboardButton(text="⏳ تنظیم تایم (ساعت)", callback_data="test_set_hours")],
        [InlineKeyboardButton(text="📊 تنظیم حجم (گیگ)", callback_data="test_set_vol"),
         InlineKeyboardButton(text="👥 تنظیم محدودیت یوزر", callback_data="test_set_ulimit")]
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
    await call.message.edit_text("مدت زمان تست را به <b>ساعت</b> وارد کنید (مثلاً <code>24</code> یا <code>0</code> برای نامحدود):")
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
    await call.message.edit_text("حجم تست را به <b>گیگابایت</b> وارد کنید (مثلاً <code>2</code> یا <code>0</code> برای نامحدود):")
    await state.set_state(AdminSettingsState.test_vol)

@dp.message(AdminSettingsState.test_vol)
async def save_test_vol(message: Message, state: FSMContext):
    if not message.text.isdigit(): return
    cfg = config.get_cfg()
    cfg["TEST_VOLUME_GB"] = int(message.text)
    config.save_cfg(cfg)
    await state.clear()
    await message.answer("✅ حجم تست ذخیره شد.", reply_markup=admin_reply_menu())

@dp.callback_query(F.data == "test_set_ulimit")
async def ask_test_ulimit(call: CallbackQuery, state: FSMContext):
    await call.answer()
    await call.message.edit_text("محدودیت تعداد یوزر پنل تست را وارد کنید (مثلاً <code>2</code> یا <code>0</code> برای نامحدود):")
    await state.set_state(AdminSettingsState.test_ulimit)

@dp.message(AdminSettingsState.test_ulimit)
async def save_test_ulimit(message: Message, state: FSMContext):
    if not message.text.isdigit(): return
    cfg = config.get_cfg()
    cfg["TEST_USER_LIMIT"] = int(message.text)
    config.save_cfg(cfg)
    await state.clear()
    await message.answer("✅ محدودیت یوزر تست ذخیره شد.", reply_markup=admin_reply_menu())

# --- سایر بخش‌های پنل مدیریت ---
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
    await message.answer(f"📢 کانال فعلی: <b>{cfg.get('CHANNEL_ID') or 'تنظیم نشده'}</b>\n\nیوزرنیم کانال را با @ وارد کنید (ربات باید ادمین کانال باشد). برای غیرفعال کردن عدد <code>0</code> بفرستید:")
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
    kb = InlineKeyboardMarkup(inline_keyboard=[
        [InlineKeyboardButton(text="➕ افزودن ادمین جدید", callback_data="add_bot_admin")]
    ])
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

# --- منوی اصلی مشتریان (مطابق تصویر) ---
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
        await db.execute("INSERT INTO orders (user_id, plan_id, details) VALUES (?, ?, ?)", (user_id, plan_id, order_details))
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
        await message.answer("⚠️ در حال حاضر بخش دریافت پنل تست غیرفعال است یا پنلی برای تست تنظیم نشده.")
        return

    async with aiosqlite.connect(DB_NAME) as db:
        u = await (await db.execute("SELECT used_test FROM users WHERE user_id = ?", (message.from_user.id,))).fetchone()
    if u and u[0] == 1 and message.from_user.id not in cfg["ADMINS"]:
        await message.answer("❌ شما قبلاً یک بار پنل تست رایگان خود را دریافت کرده‌اید.")
        return

    kb = InlineKeyboardMarkup(inline_keyboard=[
        [InlineKeyboardButton(text="✍️ وارد کردن نام کاربری دلخواه", callback_data="test_uname_custom")],
        [InlineKeyboardButton(text="🎲 ساخت خودکار تست", callback_data="test_uname_auto")]
    ])
    await message.answer(
        f"🧪 <b>مشخصات پنل تست رایگان:</b>\n"
        f"⏳ تایم: {fmt_val(cfg.get('TEST_HOURS', 24), 'ساعت')}\n"
        f"📊 حجم: {fmt_val(cfg.get('TEST_VOLUME_GB', 1), 'گیگابایت')}\n"
        f"👥 محدودیت یوزر: {fmt_val(cfg.get('TEST_USER_LIMIT', 2), 'کاربر')}\n\n"
        f"نحوه انتخاب نام کاربری را مشخص کنید:",
        reply_markup=kb
    )

@dp.callback_query(F.data == "test_uname_custom")
async def ask_test_custom_u(call: CallbackQuery, state: FSMContext):
    await call.answer()
    await call.message.edit_text("✍️ نام کاربری دلخواه خود را به انگلیسی برای پنل تست وارد کنید:")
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

    wait_txt = "⏳ <b>در حال ساخت پنل تست...</b>"
    smsg = await (msg_obj.edit_text(wait_txt) if is_edit else msg_obj.answer(wait_txt))

    ok, res = await create_reseller_admin(
        panel_type=panel[1], base_url=panel[2], sudo_user=panel[3], sudo_pass=panel[4],
        hours=cfg.get("TEST_HOURS", 24), volume_gb=cfg.get("TEST_VOLUME_GB", 1),
        user_limit=cfg.get("TEST_USER_LIMIT", 2), custom_username=custom_username
    )
    if not ok:
        await smsg.edit_text(f"❌ خطا در ساخت تست:\n<code>{res}</code>")
        return

    async with aiosqlite.connect(DB_NAME) as db:
        await db.execute("UPDATE users SET used_test = 1 WHERE user_id = ?", (user_id,))
        await db.commit()

    await smsg.edit_text(
        f"✅ <b>پنل تست رایگان شما ساخته شد!</b>\n\n"
        f"🌐 آدرس ورود: <code>{panel[2]}</code>\n"
        f"👤 نام کاربری: <code>{res['username']}</code>\n"
        f"🔑 رمز عبور: <code>{res['password']}</code>"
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
        orders = await (await db.execute("SELECT id, details, created_at FROM orders WHERE user_id = ?", (message.from_user.id,))).fetchall()
    if not orders:
        await message.answer("📊 شما هنوز پنل نمایندگی خریداری نکرده‌اید.")
        return
    text = "📊 <b>لیست پنل‌های نمایندگی شما:</b>\n\n"
    for o in orders:
        text += f"🆔 کد سفارش: #{o[0]}\n{o[1]}\n📅 تاریخ فعال‌سازی: {o[2]}\n〰️〰️〰️〰️〰️\n"
    await message.answer(text)

@dp.message(F.text == "👤 حساب کاربری")
async def user_profile(message: Message):
    async with aiosqlite.connect(DB_NAME) as db:
        row = await (await db.execute("SELECT balance, joined_at FROM users WHERE user_id = ?", (message.from_user.id,))).fetchone()
    await message.answer(f"👤 <b>اطلاعات حساب کاربری:</b>\n\n🆔 آیدی عددی: <code>{message.from_user.id}</code>\n💰 موجودی کیف پول: <b>{row[0]:,} تومان</b>\n📅 تاریخ عضویت: {row[1]}")

@dp.message(F.text == "☎️ پشتیبانی")
async def support_info(message: Message):
    await message.answer(f"جهت ارتباط با پشتیبانی به آیدی زیر پیام دهید:\n{config.get_cfg().get('SUPPORT_ID', '@Support')}")

async def main():
    await init_db()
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
echo "🎉 ربات با منوهای جدید آپدیت و اجرا شد!"
