#!/bin/bash
systemctl stop panel_shop_bot 2>/dev/null
rm -rf /root/panel_shop_bot

apt update && apt install python3 python3-pip -y
pip3 install -U aiogram aiosqlite --break-system-packages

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
        "CARD_NUMBER": "تنظیم نشده (از پنل ادمین وارد کنید)",
        "SUPPORT_ID": "@Support"
    }

    with open(SETTINGS_FILE, "w", encoding="utf-8") as f:
        json.dump(data, f, ensure_ascii=False, indent=4)

    print("\n✅ تنظیمات ذخیره شد! در حال اجرای ربات...\n")
    return data

_cfg = load_or_setup_config()
BOT_TOKEN = _cfg["BOT_TOKEN"]
ADMINS = _cfg["ADMINS"]
CARD_NUMBER = _cfg.get("CARD_NUMBER", "")
SUPPORT_ID = _cfg.get("SUPPORT_ID", "")
EOF

cat << "EOF" > database.py
import aiosqlite

DB_NAME = "panel_shop.db"

async def init_db():
    async with aiosqlite.connect(DB_NAME) as db:
        await db.execute("CREATE TABLE IF NOT EXISTS users (user_id INTEGER PRIMARY KEY, username TEXT, full_name TEXT, balance INTEGER DEFAULT 0, joined_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP)")
        await db.execute("CREATE TABLE IF NOT EXISTS panels (id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT, panel_type TEXT, url TEXT, username TEXT, password TEXT)")
        await db.execute("CREATE TABLE IF NOT EXISTS plans (id INTEGER PRIMARY KEY AUTOINCREMENT, panel_id INTEGER, title TEXT, price INTEGER, days INTEGER, limit_info TEXT)")
        await db.execute("CREATE TABLE IF NOT EXISTS payments (id INTEGER PRIMARY KEY AUTOINCREMENT, user_id INTEGER, amount INTEGER, status TEXT DEFAULT 'pending')")
        await db.execute("CREATE TABLE IF NOT EXISTS orders (id INTEGER PRIMARY KEY AUTOINCREMENT, user_id INTEGER, plan_id INTEGER, details TEXT, created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP)")
        await db.commit()
EOF

cat << "EOF" > bot.py
import asyncio, logging, json, aiosqlite
from aiogram import Bot, Dispatcher, F
from aiogram.enums import ParseMode
from aiogram.client.default import DefaultBotProperties
from aiogram.filters import CommandStart
from aiogram.fsm.context import FSMContext
from aiogram.fsm.state import State, StatesGroup
from aiogram.types import Message, CallbackQuery, ReplyKeyboardMarkup, KeyboardButton, InlineKeyboardMarkup, InlineKeyboardButton
import config
from database import init_db, DB_NAME

logging.basicConfig(level=logging.INFO)
bot = Bot(token=config.BOT_TOKEN, default=DefaultBotProperties(parse_mode=ParseMode.HTML))
dp = Dispatcher()

class AddPanelState(StatesGroup):
    name, panel_type, url, username, password = State(), State(), State(), State(), State()

class AddPlanState(StatesGroup):
    panel_id, title, price, days, limit_info = State(), State(), State(), State(), State()

class DepositState(StatesGroup):
    amount, receipt = State(), State()

class UserManageState(StatesGroup):
    user_id, balance_change = State(), State()

class BroadcastState(StatesGroup):
    message = State()

class SettingsState(StatesGroup):
    card_info, support_id = State(), State()

def main_menu(user_id):
    kb = [
        [KeyboardButton(text="🛒 خرید پنل / سرویس"), KeyboardButton(text="📦 سرویس‌های من")],
        [KeyboardButton(text="💰 کیف پول و افزایش موجودی"), KeyboardButton(text="👤 حساب کاربری")],
        [KeyboardButton(text="📞 پشتیبانی")]
    ]
    if user_id in config.ADMINS:
        kb.append([KeyboardButton(text="⚙️ پنل مدیریت (ادمین)")])
    return ReplyKeyboardMarkup(keyboard=kb, resize_keyboard=True)

def admin_menu():
    kb = [
        [InlineKeyboardButton(text="➕ افزودن پنل جدید", callback_data="admin_add_panel"),
         InlineKeyboardButton(text="🖥 لیست و مدیریت پنل‌ها", callback_data="admin_list_panels")],
        [InlineKeyboardButton(text="➕ افزودن پلن فروش", callback_data="admin_add_plan"),
         InlineKeyboardButton(text="📋 لیست پلن‌ها", callback_data="admin_list_plans")],
        [InlineKeyboardButton(text="👤 مدیریت کاربران", callback_data="admin_users"),
         InlineKeyboardButton(text="💳 تنظیم کارت و پشتیبانی", callback_data="admin_settings")],
        [InlineKeyboardButton(text="📊 آمار ربات", callback_data="admin_stats"),
         InlineKeyboardButton(text="📢 ارسال همگانی", callback_data="admin_broadcast")]
    ]
    return InlineKeyboardMarkup(inline_keyboard=kb)

@dp.message(CommandStart())
async def cmd_start(message: Message, state: FSMContext):
    await state.clear()
    user = message.from_user
    async with aiosqlite.connect(DB_NAME) as db:
        await db.execute("INSERT OR IGNORE INTO users (user_id, username, full_name) VALUES (?, ?, ?)", (user.id, user.username or "", user.full_name))
        await db.commit()
    await message.answer(f"سلام <b>{user.first_name}</b> عزیز 👋\nبه ربات فروش و مدیریت پنل خوش آمدید.", reply_markup=main_menu(user.id))

@dp.message(F.text == "⚙️ پنل مدیریت (ادمین)")
async def open_admin_panel(message: Message, state: FSMContext):
    if message.from_user.id not in config.ADMINS: return
    await state.clear()
    await message.answer("🛠 <b>بخش مدیریت کل ربات:</b>", reply_markup=admin_menu())

@dp.callback_query(F.data == "admin_settings")
async def set_card_start(call: CallbackQuery, state: FSMContext):
    if call.from_user.id not in config.ADMINS: return
    await call.message.edit_text("شماره کارت و نام صاحب حساب را در یک خط ارسال کنید:\nمثال: <code>6037997700000000 - علی رضایی</code>")
    await state.set_state(SettingsState.card_info)

@dp.message(SettingsState.card_info)
async def set_card_done(message: Message, state: FSMContext):
    await state.update_data(card=message.text)
    await message.answer("آیدی پشتیبانی را وارد کنید (مثال: @Support):")
    await state.set_state(SettingsState.support_id)

@dp.message(SettingsState.support_id)
async def set_support_done(message: Message, state: FSMContext):
    data = await state.get_data()
    with open(config.SETTINGS_FILE, "r", encoding="utf-8") as f:
        cfg = json.load(f)
    cfg["CARD_NUMBER"] = data["card"]
    cfg["SUPPORT_ID"] = message.text
    with open(config.SETTINGS_FILE, "w", encoding="utf-8") as f:
        json.dump(cfg, f, ensure_ascii=False, indent=4)
    config.CARD_NUMBER = data["card"]
    config.SUPPORT_ID = message.text
    await state.clear()
    await message.answer("✅ شماره کارت و آیدی پشتیبانی ذخیره شد.", reply_markup=admin_menu())

@dp.callback_query(F.data == "admin_add_panel")
async def start_add_panel(call: CallbackQuery, state: FSMContext):
    if call.from_user.id not in config.ADMINS: return
    await call.message.edit_text("1️⃣ یک <b>نام دلخواه</b> برای این پنل وارد کنید (مثلاً: سرور آلمان ۱):")
    await state.set_state(AddPanelState.name)

@dp.message(AddPanelState.name)
async def panel_name_step(message: Message, state: FSMContext):
    await state.update_data(name=message.text)
    kb = InlineKeyboardMarkup(inline_keyboard=[
        [InlineKeyboardButton(text="Marzban (مرزبان)", callback_data="ptype_marzban"),
         InlineKeyboardButton(text="3X-UI / Sanaei", callback_data="ptype_3xui")],
        [InlineKeyboardButton(text="PasarGuard / Rebecca", callback_data="ptype_pasargad"),
         InlineKeyboardButton(text="سایر پنل‌ها", callback_data="ptype_other")]
    ])
    await message.answer("2️⃣ نوع پنل را انتخاب کنید:", reply_markup=kb)
    await state.set_state(AddPanelState.panel_type)

@dp.callback_query(F.data.startswith("ptype_"), AddPanelState.panel_type)
async def panel_type_step(call: CallbackQuery, state: FSMContext):
    await state.update_data(panel_type=call.data.split("_")[1])
    await call.message.edit_text("3️⃣ <b>آدرس کامل پنل (URL)</b> را همراه با پورت ارسال کنید:\nمثال: <code>https://sub.domain.com:2053</code>")
    await state.set_state(AddPanelState.url)

@dp.message(AddPanelState.url)
async def panel_url_step(message: Message, state: FSMContext):
    await state.update_data(url=message.text.rstrip("/"))
    await message.answer("4️⃣ <b>نام کاربری (Username)</b> ادمین پنل را وارد کنید:")
    await state.set_state(AddPanelState.username)

@dp.message(AddPanelState.username)
async def panel_user_step(message: Message, state: FSMContext):
    await state.update_data(username=message.text)
    await message.answer("5️⃣ <b>رمز عبور (Password)</b> ادمین پنل را وارد کنید:")
    await state.set_state(AddPanelState.password)

@dp.message(AddPanelState.password)
async def panel_pass_step(message: Message, state: FSMContext):
    data = await state.get_data()
    pname, ptype, purl = data["name"], data["panel_type"], data["url"]
    async with aiosqlite.connect(DB_NAME) as db:
        await db.execute("INSERT INTO panels (name, panel_type, url, username, password) VALUES (?, ?, ?, ?, ?)", (pname, ptype, purl, data["username"], message.text))
        await db.commit()
    await state.clear()
    await message.answer(f"✅ <b>پنل جدید با موفقیت ثبت شد!</b>\n\n📌 نام: {pname}\n🔧 نوع: {ptype}\n🌐 آدرس: <code>{purl}</code>", reply_markup=admin_menu())

@dp.callback_query(F.data == "admin_list_panels")
async def list_panels(call: CallbackQuery):
    async with aiosqlite.connect(DB_NAME) as db:
        rows = await (await db.execute("SELECT id, name, panel_type, url FROM panels")).fetchall()
    if not rows:
        await call.answer("هیچ پنلی ثبت نشده است!", show_alert=True)
        return
    buttons = []
    text = "🖥 <b>لیست پنل‌های متصل به ربات:</b>\n\n"
    for r in rows:
        text += f"🔹 <b>{r[1]}</b> ({r[2]}) - <code>{r[3]}</code>\n"
        buttons.append([InlineKeyboardButton(text=f"❌ حذف پنل: {r[1]}", callback_data=f"delpanel_{r[0]}")])
    buttons.append([InlineKeyboardButton(text="🔙 بازگشت", callback_data="back_admin")])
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
    buttons = [[InlineKeyboardButton(text=p[1], callback_data=f"planpanel_{p[0]}")] for p in panels]
    await call.message.edit_text("این پلن فروش به کدام پنل متصل شود؟", reply_markup=InlineKeyboardMarkup(inline_keyboard=buttons))
    await state.set_state(AddPlanState.panel_id)

@dp.callback_query(F.data.startswith("planpanel_"), AddPlanState.panel_id)
async def plan_panel_step(call: CallbackQuery, state: FSMContext):
    await state.update_data(panel_id=call.data.split("_")[1])
    await call.message.edit_text("عنوان پلن را وارد کنید (مثلاً: پنل نمایندگی ۳۰ روزه - ۵۰ کاربر):")
    await state.set_state(AddPlanState.title)

@dp.message(AddPlanState.title)
async def plan_title_step(message: Message, state: FSMContext):
    await state.update_data(title=message.text)
    await message.answer("قیمت پلن را به <b>تومان</b> (فقط عدد) وارد کنید:")
    await state.set_state(AddPlanState.price)

@dp.message(AddPlanState.price)
async def plan_price_step(message: Message, state: FSMContext):
    if not message.text.isdigit():
        await message.answer("لطفاً فقط عدد وارد کنید:")
        return
    await state.update_data(price=int(message.text))
    await message.answer("مدت زمان اعتبار (به روز) را وارد کنید (مثلاً 30):")
    await state.set_state(AddPlanState.days)

@dp.message(AddPlanState.days)
async def plan_days_step(message: Message, state: FSMContext):
    if not message.text.isdigit():
        await message.answer("لطفاً فقط عدد وارد کنید:")
        return
    await state.update_data(days=int(message.text))
    await message.answer("محدودیت حجم یا تعداد کاربر را بنویسید (مثلاً: 100 گیگ یا 20 کاربر):")
    await state.set_state(AddPlanState.limit_info)

@dp.message(AddPlanState.limit_info)
async def plan_limit_step(message: Message, state: FSMContext):
    data = await state.get_data()
    async with aiosqlite.connect(DB_NAME) as db:
        await db.execute("INSERT INTO plans (panel_id, title, price, days, limit_info) VALUES (?, ?, ?, ?, ?)", (data["panel_id"], data["title"], data["price"], data["days"], message.text))
        await db.commit()
    await state.clear()
    await message.answer("✅ پلن فروش جدید با موفقیت ایجاد شد!", reply_markup=admin_menu())

@dp.callback_query(F.data == "admin_list_plans")
async def list_plans(call: CallbackQuery):
    async with aiosqlite.connect(DB_NAME) as db:
        rows = await (await db.execute("SELECT id, title, price, days FROM plans")).fetchall()
    if not rows:
        await call.answer("هیچ پلنی ثبت نشده است!", show_alert=True)
        return
    buttons = []
    text = "📋 <b>لیست پلن‌های فروش:</b>\n\n"
    for r in rows:
        text += f"🔹 <b>{r[1]}</b> - {r[2]:,} تومان ({r[3]} روز)\n"
        buttons.append([InlineKeyboardButton(text=f"❌ حذف پلن: {r[1]}", callback_data=f"delplan_{r[0]}")])
    buttons.append([InlineKeyboardButton(text="🔙 بازگشت", callback_data="back_admin")])
    await call.message.edit_text(text, reply_markup=InlineKeyboardMarkup(inline_keyboard=buttons))

@dp.callback_query(F.data.startswith("delplan_"))
async def delete_plan(call: CallbackQuery):
    async with aiosqlite.connect(DB_NAME) as db:
        await db.execute("DELETE FROM plans WHERE id = ?", (call.data.split("_")[1],))
        await db.commit()
    await call.answer("✅ پلن حذف شد.")
    await list_plans(call)

@dp.message(F.text == "🛒 خرید پنل / سرویس")
async def buy_service(message: Message):
    async with aiosqlite.connect(DB_NAME) as db:
        plans = await (await db.execute("SELECT id, title, price FROM plans")).fetchall()
    if not plans:
        await message.answer("در حال حاضر پلنی برای فروش موجود نیست.")
        return
    buttons = [[InlineKeyboardButton(text=f"{p[1]} | {p[2]:,} تومان", callback_data=f"buyplan_{p[0]}")] for p in plans]
    await message.answer("🛍 <b>لیست پلن‌های موجود:</b>\nجهت مشاهده جزئیات و خرید روی پلن کلیک کنید:", reply_markup=InlineKeyboardMarkup(inline_keyboard=buttons))

@dp.callback_query(F.data.startswith("buyplan_"))
async def confirm_buy_plan(call: CallbackQuery):
    plan_id = call.data.split("_")[1]
    async with aiosqlite.connect(DB_NAME) as db:
        plan = await (await db.execute("SELECT title, price, days, limit_info FROM plans WHERE id = ?", (plan_id,))).fetchone()
        user = await (await db.execute("SELECT balance FROM users WHERE user_id = ?", (call.from_user.id,))).fetchone()
    if not plan: return
    text = f"📦 <b>مشخصات سرویس:</b>\n\n🔹 نام پلن: {plan[0]}\n⏳ مدت زمان: {plan[2]} روز\n📊 حجم/ظرفیت: {plan[3]}\n💳 مبلغ قابل پرداخت: <b>{plan[1]:,} تومان</b>\n💰 موجودی فعلی شما: {user[0]:,} تومان"
    kb = InlineKeyboardMarkup(inline_keyboard=[[InlineKeyboardButton(text="✅ تایید و پرداخت از کیف پول", callback_data=f"payplan_{plan_id}")]])
    await call.message.edit_text(text, reply_markup=kb)

@dp.callback_query(F.data.startswith("payplan_"))
async def process_purchase(call: CallbackQuery):
    plan_id = call.data.split("_")[1]
    user_id = call.from_user.id
    async with aiosqlite.connect(DB_NAME) as db:
        plan = await (await db.execute("SELECT title, price, panel_id FROM plans WHERE id = ?", (plan_id,))).fetchone()
        user = await (await db.execute("SELECT balance FROM users WHERE user_id = ?", (user_id,))).fetchone()
        panel = await (await db.execute("SELECT name, url FROM panels WHERE id = ?", (plan[2],))).fetchone()
        if user[0] < plan[1]:
            await call.answer("❌ موجودی کیف پول شما کافی نیست! ابتدا حساب خود را شارژ کنید.", show_alert=True)
            return
        new_balance = user[0] - plan[1]
        await db.execute("UPDATE users SET balance = ? WHERE user_id = ?", (new_balance, user_id))
        order_details = f"پنل: {panel[0]} | آدرس: {panel[1]} | پلن: {plan[0]}"
        await db.execute("INSERT INTO orders (user_id, plan_id, details) VALUES (?, ?, ?)", (user_id, plan_id, order_details))
        await db.commit()
    await call.message.edit_text(f"🎉 <b>خرید شما با موفقیت انجام شد!</b>\n\n📄 جزئیات سفارش:\n{order_details}\n💰 موجودی باقیمانده: {new_balance:,} تومان")
    for admin in config.ADMINS:
        await bot.send_message(admin, f"🔔 <b>فروش جدید!</b>\nکاربر: <code>{user_id}</code>\nسفارش: {order_details}")

@dp.message(F.text == "💰 کیف پول و افزایش موجودی")
async def wallet_menu(message: Message):
    async with aiosqlite.connect(DB_NAME) as db:
        row = await (await db.execute("SELECT balance FROM users WHERE user_id = ?", (message.from_user.id,))).fetchone()
    kb = InlineKeyboardMarkup(inline_keyboard=[[InlineKeyboardButton(text="💳 شارژ حساب (کارت به کارت)", callback_data="deposit_card")]])
    await message.answer(f"💰 موجودی فعلی کیف پول شما: <b>{row[0]:,} تومان</b>", reply_markup=kb)

@dp.callback_query(F.data == "deposit_card")
async def deposit_start(call: CallbackQuery, state: FSMContext):
    await call.message.edit_text("مبلغ مورد نظر برای افزایش موجودی را به <b>تومان</b> وارد کنید:")
    await state.set_state(DepositState.amount)

@dp.message(DepositState.amount)
async def deposit_amount(message: Message, state: FSMContext):
    if not message.text.isdigit():
        await message.answer("لطفاً فقط عدد وارد کنید:")
        return
    await state.update_data(amount=int(message.text))
    await message.answer(f"لطفاً مبلغ <b>{int(message.text):,} تومان</b> را به شماره کارت زیر واریز کرده و <b>عکس رسید</b> را ارسال کنید:\n\n💳 <code>{config.CARD_NUMBER}</code>")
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
    await message.answer("✅ رسید شما دریافت شد و پس از بررسی ادمین موجودی شارژ خواهد شد.")
    kb = InlineKeyboardMarkup(inline_keyboard=[[
        InlineKeyboardButton(text="✅ تایید واریز", callback_data=f"apppay_{pay_id}_{user_id}_{amount}"),
        InlineKeyboardButton(text="❌ رد واریز", callback_data=f"rejpay_{pay_id}_{user_id}")
    ]])
    for admin in config.ADMINS:
        await bot.send_photo(admin, message.photo[-1].file_id, caption=f"🧾 <b>رسید جدید</b>\nکاربر: <code>{user_id}</code>\nمبلغ: <b>{amount:,} تومان</b>", reply_markup=kb)

@dp.callback_query(F.data.startswith("apppay_"))
async def approve_payment(call: CallbackQuery):
    _, pay_id, user_id, amount = call.data.split("_")
    async with aiosqlite.connect(DB_NAME) as db:
        await db.execute("UPDATE payments SET status = 'approved' WHERE id = ?", (pay_id,))
        await db.execute("UPDATE users SET balance = balance + ? WHERE user_id = ?", (int(amount), int(user_id)))
        await db.commit()
    await call.message.edit_caption(caption=call.message.caption + "\n\n✅ <b>تایید شد.</b>")
    await bot.send_message(int(user_id), f"✅ پرداخت شما به مبلغ <b>{int(amount):,} تومان</b> تایید و به کیف پول اضافه شد.")

@dp.callback_query(F.data.startswith("rejpay_"))
async def reject_payment(call: CallbackQuery):
    _, pay_id, user_id = call.data.split("_")
    async with aiosqlite.connect(DB_NAME) as db:
        await db.execute("UPDATE payments SET status = 'rejected' WHERE id = ?", (pay_id,))
        await db.commit()
    await call.message.edit_caption(caption=call.message.caption + "\n\n❌ <b>رد شد.</b>")
    await bot.send_message(int(user_id), "❌ رسید ارسالی شما توسط مدیریت رد شد.")

@dp.callback_query(F.data == "admin_stats")
async def show_stats(call: CallbackQuery):
    async with aiosqlite.connect(DB_NAME) as db:
        u_count = (await (await db.execute("SELECT COUNT(*) FROM users")).fetchone())[0]
        p_count = (await (await db.execute("SELECT COUNT(*) FROM panels")).fetchone())[0]
        o_count = (await (await db.execute("SELECT COUNT(*) FROM orders")).fetchone())[0]
    await call.answer(f"👥 کاربران: {u_count}\n🖥 پنل‌ها: {p_count}\n📦 سفارش‌ها: {o_count}", show_alert=True)

@dp.callback_query(F.data == "admin_users")
async def manage_users_start(call: CallbackQuery, state: FSMContext):
    await call.message.edit_text("آیدی عددی کاربر را ارسال کنید:")
    await state.set_state(UserManageState.user_id)

@dp.message(UserManageState.user_id)
async def manage_user_id(message: Message, state: FSMContext):
    if not message.text.isdigit():
        await message.answer("آیدی عددی نامعتبر است.")
        return
    await state.update_data(target_id=int(message.text))
    await message.answer("مبلغ تغییر موجودی را وارد کنید (مثلاً 50000 برای افزایش یا -50000 برای کسر):")
    await state.set_state(UserManageState.balance_change)

@dp.message(UserManageState.balance_change)
async def manage_user_balance(message: Message, state: FSMContext):
    data = await state.get_data()
    try: change = int(message.text)
    except ValueError:
        await message.answer("عدد معتبر وارد کنید.")
        return
    async with aiosqlite.connect(DB_NAME) as db:
        await db.execute("UPDATE users SET balance = balance + ? WHERE user_id = ?", (change, data["target_id"]))
        await db.commit()
    await state.clear()
    await message.answer("✅ موجودی کاربر با موفقیت به‌روزرسانی شد.", reply_markup=admin_menu())

@dp.callback_query(F.data == "admin_broadcast")
async def broadcast_start(call: CallbackQuery, state: FSMContext):
    await call.message.edit_text("پیام خود را برای ارسال به تمام کاربران بفرستید:")
    await state.set_state(BroadcastState.message)

@dp.message(BroadcastState.message)
async def broadcast_send(message: Message, state: FSMContext):
    await state.clear()
    async with aiosqlite.connect(DB_NAME) as db:
        users = await (await db.execute("SELECT user_id FROM users")).fetchall()
    sent = 0
    for u in users:
        try:
            await bot.copy_message(u[0], message.chat.id, message.message_id)
            sent += 1
        except Exception: pass
    await message.answer(f"✅ پیام به {sent} کاربر ارسال شد.", reply_markup=admin_menu())

@dp.callback_query(F.data == "back_admin")
async def back_to_admin(call: CallbackQuery):
    await call.message.edit_text("🛠 <b>بخش مدیریت کل ربات:</b>", reply_markup=admin_menu())

@dp.message(F.text == "📦 سرویس‌های من")
async def my_services(message: Message):
    async with aiosqlite.connect(DB_NAME) as db:
        orders = await (await db.execute("SELECT details, created_at FROM orders WHERE user_id = ?", (message.from_user.id,))).fetchall()
    if not orders:
        await message.answer("شما هنوز سرویسی خریداری نکرده‌اید.")
        return
    text = "📦 <b>سرویس‌های خریداری شده شما:</b>\n\n"
    for o in orders:
        text += f"🔹 {o[0]}\n📅 تاریخ: {o[1]}\n〰️〰️〰️\n"
    await message.answer(text)

@dp.message(F.text == "👤 حساب کاربری")
async def user_profile(message: Message):
    async with aiosqlite.connect(DB_NAME) as db:
        row = await (await db.execute("SELECT balance, joined_at FROM users WHERE user_id = ?", (message.from_user.id,))).fetchone()
    await message.answer(f"👤 <b>اطلاعات حساب کاربری:</b>\n\n🆔 آیدی عددی: <code>{message.from_user.id}</code>\n💰 موجودی کیف پول: <b>{row[0]:,} تومان</b>\n📅 تاریخ عضویت: {row[1]}")

@dp.message(F.text == "📞 پشتیبانی")
async def support_info(message: Message):
    await message.answer(f"جهت ارتباط با پشتیبانی به آیدی زیر پیام دهید:\n{config.SUPPORT_ID}")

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
systemctl start panel_shop_bot
echo "🎉 ربات با موفقیت نصب و در پس‌زمینه اجرا شد!"
