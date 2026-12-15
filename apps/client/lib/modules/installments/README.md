# My Installments / اقساط من

## 1. What it does

A local, offline dashboard for Iranian **credit purchases** and the
**purchase statements** they produce: SnappPay, DigiPay, TorobPay and manual
providers. One screen says what is overdue, what is left this month and what
is owed in total; the next payment, its provider and its due date are one tap
away. The same records read two ways: **by date** as one schedule of payments,
and **by purchase** as plans with their own progress, paid amount, next row
and last payment date. Both views share the provider, status and month filters. A purchase can carry an editable schedule or be entered as a statement
alone, without reconstructing the original price or the instalments already
paid.

The module records payments; it never signs in to a provider, scrapes an
account, initiates a payment or reads SMS notifications. Nex is not the
official record of the debt: the person checks the provider's own app for the
official balance and pays there.

**Scope boundary (review 2).** This module is for credit purchases and their
purchase statements only. **Bank loans, bank financing for goods, cheques and
their instalment plans stay in Cheques & instalments**, even when the same
brand offers both products. "Other" means another credit-purchase service or
shop, never a bank loan. Existing records are not migrated, duplicated or
reclassified.

## 2. Record shapes

Namespace `installments`, version `v: 1`.

### `purchase`

| Field | Meaning |
| --- | --- |
| `provider` | `snappay`, `digipay`, `torobpay`, `other` |
| `providerName` | the person-given name of an "other" provider, kept on the record so history survives the entry being renamed or removed |
| `providerId` | the stable id of the managed provider entry this was saved with, when it was |
| `title` | the person's own name for the purchase |
| `totalRial`, `unit` | whole rials, said in `toman` or `rial` |
| `purchaseDate`, `orderNumber`, `note`, `receiptRef` | optional civil `YYYY-MM-DD` / text |
| `rows` | stable `id`, positive `amountRial`, civil `due`, optional `deadline` |
| `downPaymentRial` | a down payment **outside** the table; rows total `total - downPayment` |
| `firstPaid` | the first row stays in the table and is marked paid at purchase |
| `scheduleMode` | `monthly` (Jalali anchor), `monthEnd`, `manual` |
| `events` | dated payments and adjustments, below |
| `remind`, `reminderDays`, `remindDeadline`, `privateAlert` | reminder settings |
| `archived` | hidden from the default list, open debt stays active |

A row's amount is never rewritten by a payment. Its balance is derived:
`amount - confirmed payments - confirmed adjustments`, clamped at zero. A
pending payment is kept apart and never closes the row.

### `statement`

| Field | Meaning |
| --- | --- |
| `provider`, `title`, `totalRial`, `unit` | the statement as the provider shows it |
| `statementDate` | civil `YYYY-MM-DD` |
| `rows` | the open rows entered from the statement |
| `mode` | `debt` (the statement is the debt) or `reconcile` (the purchases are the debt; the statement is for matching) |
| `linkedPurchaseIds` | purchases that are details of a `debt` statement |

A `debt` statement's rows are the debt; its linked purchases are details and
are not counted again. A `reconcile` statement is never counted; its linked
purchases keep their own schedules. A purchase can be a detail of only one
counted statement. The dashboard, shared calendar and reminders agree on
which record owns the debt. Archiving never removes an open balance.

### `events`

Every event has its own `id`, a `rowId`, a civil `day`, a `kind`, `pending`
and `voided` flags, a `note` and a `receiptRef`:

- `payment`: `amountRial`; full or partial; `pending` means "recorded, not yet
  settled by the provider" and does not change the balance until confirmed.
- `unmatchedPayment`: preserves the entered amount, note and receipt reference
  off the ledger. Match it explicitly to the selected row when the entire
  amount fits, or discard it before recording a corrected allocation.
- `refund`, `reduction`: `amountRial`; a pending request changes nothing.
- `fee`: `amountRial`; a confirmed late fee or penalty increases the balance.
- `cancel`: closes the row; reversing it restores the balance.
- `reschedule`: `newDue` and/or `newDeadline`; the original row dates stay and
  the latest confirmed change wins; reversing it restores the previous date.
- `reversal`: `targetId`; keeps the reversed entry and marks it `voided`.

Nothing is silently rewritten. A reversal is a new dated event. A **corrected
payment** is exactly this pair written together: the old `payment` is reversed
and a new dated `payment` carries the corrected amount, date, note or receipt,
so a typo never erases what was recorded first and the balance never sees a
half-applied correction. Only a `payment` may be corrected; a payment that
needs matching is matched or discarded.

## 3. Dates and money

- Money is whole rials; no floating point. The display unit is the record's
  `unit`. Equal splits put the remainder on the last row.
- The schedule anchors on the Jalali day of the first due date. A day that
  does not exist in a short month clamps to that month's end; the following
  month returns to the original day (Esfand 30 → Esfand 29 → the original 30).
- A separate payment `deadline` is optional. A due date in the past is
  `inGrace` until the deadline and `overdue` after it. Without a deadline, the
  day after the due date is Nex's internal overdue marker, not an official
  penalty.
- Statuses: `future`, `dueToday`, `inGrace`, `overdue`, `paid`, `cancelled`.
  `paid` only when the confirmed balance is zero. The day a dashboard or
  detail screen is showing facts for turns at local midnight and on a
  resume — one armed midnight timer, no polling, no re-arming because the
  date merely changed — while the person's filters stay exactly as chosen.
  A screen pinned to a fixed day (tests, previews) keeps that day.

## 4. Shared across modules

1. **Shared calendar.** Dashboard, calendar and reminders all use
   `InstallmentDues.counted` to select debt sources. The calendar receives
   one `ModuleDue` per open row, with a stable row id, the
   record kind/id, the due date and a negative remaining amount; a payment
   deadline is never a second due date. Paid and cancelled rows leave the
   calendar.
2. **Money.** Whole rials in fields ending `Rial`; the reference money
   formatter/parser is copied from Lent & Borrowed under the same file names
   and calls. No `double` rials.
3. **People.** Not applicable: a provider is not a person. No card, IBAN, CVV2
   or password is stored.
4. **Summary.** `summarize(ModuleRecord)` returns a title and the first due
   date, `private: true`.
5. **Unknown fields** are kept on read and written back untouched.
6. **Drafts.** Both editors keep a draft through `NexModuleFormDraft`;
   the schedule rows are part of the draft snapshot. Opening "New credit
   purchase" with a restorable draft offers **Continue draft** or **Start
   with an empty form**; discarding is confirmed and touches only the draft
   — never a purchase, payment or reminder — and a discarded draft never
   comes back. There is no drafts screen.
7. **Reminders.** Only through `NexModuleStore.setReminder` /
   `clearReminder` / `withdrawReminder`, with keys
   `instalment:<kind>:<recordId>:<rowId>:<due|deadline>:<days>`. The default
   is the due day and two days before, at 09:00 local time. Deadline reminders
   are optional and do not repeat a due reminder on the same day. Record
   changes and startup/resume reconcile all installment debt sources. A failed alarm never deletes the
   record; the screen says the reminder could not be updated. Lock-screen text
   is generic by default; the person can opt in to amount and provider.
   A detail screen saves each reminder change as only the changed fields,
   rebased onto the record as it exists right then: rapid edits keep the
   newest choice (one save in the air at a time, the rest coalesced behind
   it), concurrent payments and settings are never overwritten, and a
   real external edit of the same reminder fields is refused and said so,
   not guessed over.
8. **Look.** Shared sheets, routes, spacing, corners, segments, panels, hero,
   menus and text fields from the module kit and `nex_ui`. Persian RTL and
   English LTR, light and dark.

## 5. Boundaries and platform requests

- **Receipts.** The Module Kit exposes no attachment, photo, note or file
  API. `receiptRef` is therefore a text reference (a note title, an attachment
  name or an order reference). This is reported as a platform request, not
  bypassed: the module does not import the note store, the file system or a
  platform channel. A future authorized attachment path can replace the text
  reference without changing the records.
- **Provider links.** No sign-in, OTP, card data, SMS/notification reading,
  scraping or payment initiation. No guessed payment links. The provider
  marks in the picker and Settings are local monograms of the provider's own
  name — never a remote logo.
- **Module settings.** One Settings sheet on the dashboard holds the unit a
  new entry and the summary say money in (whole rials are always what is
  stored) and the managed providers: add, rename, remove when unused; a
  provider with history stays in its records' history instead of being
  removed.
- **Bank loans.** Out of scope; they remain in Cheques & instalments.
- **OCR / CSV / API.** Future work, explicitly out of 2.9.14.

## 6. Guide / راهنما

FA: خرید اعتباری را با سرویس، عنوان و مبلغ ثبت کن؛ جدول پیشنهادی پیش از
ذخیره قابل ویرایش است. پیش‌پرداخت جداگانه با قسط اولِ پرداخت‌شده یکی
نیست؛ فرم هر دو را جدا نشان می‌دهد. سررسید و آخرین مهلت را جدا ثبت کن.
پرداخت کامل یا جزئی را ثبت کن؛ پرداخت در انتظار تأیید، قسط را نمی‌بندد.
مرجوعی، کاهش مبلغ، لغو و تغییر موعد تاریخ‌دار و برگشت‌پذیرند. صورتحساب
ماهانه را می‌توانی به‌تنهایی ثبت کنی و تصمیم بگیری صورتحساب بدهی باشد یا
فقط برای تطبیق. یادآورها با تقویم و یادآور خود نکس هماهنگ‌اند. نکس به هیچ
سرویسی وارد نمی‌شود و پرداختی انجام نمی‌دهد.

EN: Record a credit purchase with its provider, title and amount; edit the
suggested rows before saving. A separate upfront payment is not the same
as the first instalment being paid; the form keeps the two apart. Keep the
due date and the payment deadline separate. Record full or partial
payments; a pending payment does not close the instalment. Switch to «By
purchase» to see each plan's progress and pay its next row, or pay any row
from the schedule. Correct a recorded payment when the amount or date was
wrong; its old entry stays in the history. The notice after a payment offers
Undo. Refunds, amount reductions, cancellations and reschedules are dated and
reversible. A monthly statement can be entered on its own, and you decide
whether it is the debt or only for matching; its detail purchases open from
the statement. Reminders use Nex's own calendar and reminder scheduler.
An open balance prevents archiving. A previously archived record that becomes
counted debt again is restored automatically, along with its reminder settings.
Nex does not sign in to any provider and never pays anything.

## 7. Changelog

FA: اقساط من: داشبورد یکپارچهٔ خریدهای اعتباری اسنپ‌پی، دیجی‌پی، ترب‌پی و
سایر سرویس‌ها؛ جدول قابل‌ویرایش، سررسید و مهلت جدا، پرداخت کامل/جزئی،
تعدیل برگشت‌پذیر، صورتحساب ماهانه، تقویم و یادآور مشترک؛ بدون ورود به
سرویس یا انجام پرداخت.

FA (به‌روزرسانی): نمای «بر اساس خرید» پیشرفت هر خرید، مبلغ پرداخت‌شده و
تاریخ آخرین قسط را نشان می‌دهد و قسط بعدی را همان‌جا ثبت می‌کند. هر ردیف
دکمهٔ پرداخت دارد و قدیمی‌ترین قسط عقب‌افتاده از بالای صفحه در دسترس است.
پرداخت ثبت‌شده بدون پاک‌شدن سابقه اصلاح می‌شود، اعلان پرداخت «برگردان» دارد
و خریدهای داخل هر صورتحساب از همان صفحه باز می‌شوند.

EN: My Installments: one dashboard for SnappPay, DigiPay, TorobPay and other
credit purchases; editable schedules, separate due dates and payment
deadlines, full and partial payments, reversible adjustments, monthly
statements, and the shared calendar and reminders; no provider sign-in or
payment.

EN (upgrade): The dashboard opens on the next payment and can switch to the
purchases themselves: each plan shows how far it has come, what was paid, the
next due date and the last one, and pays its next row in place. Every row also
has its own payment action, and the oldest late payment sits in the hero.
A recorded payment can be corrected without losing the old entry, a payment
notice offers Undo, and a statement lists the purchases it includes so their
details stay reachable.

## 8. Verification

The module ships with unit and widget tests under
`apps/client/test/modules/installments/` (model, schedule, dues, plans, totals,
repository, reminders, backup and the home/editor/detail widget flows), run on
the pinned Flutter toolchain with `flutter analyze --fatal-infos` clean. The
upgrade adds `plans_test.dart` for the purchase read model and
`upgrade_test.dart` for the purchase view, a dashboard payment, a corrected
payment and a statement's linked purchases. The baseline SHA
and the exact commands live in the 2.9.14 audit report that accompanies the
patch, not in this repository. This README does not claim a device test.
