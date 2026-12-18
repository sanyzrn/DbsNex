# Converter

Dates between the three calendars Iranians live by, units, and the sizes on a
clothing label — all of it on the phone, none of it over the network.

Module id `converter`, hue `NexHue.teal`, icon `Icons.swap_horiz_rounded`.
Available since 2.7.0: registered in `nexModules` and in
`nexAvailableModuleIds`.

## What it does

**Dates.** Type a date in any of the three calendars and read it in the other
two at once, with the weekday. The calendar chips switch which one the field is
written in without losing the day. Two sums live behind their own buttons:
the days between two dates — now with the span as years, months and days,
the age a form asks for, counted in the calendar the dates are in — and a
date plus or minus a number of days. The date picker opens in the calendar you
are on.

- Solar Hijri and Gregorian come from the app (`nexPersianDate`,
  `nexGregorianDate`), so the converter can never disagree with the rest of Nex
  about a Jalali date.
- Lunar Hijri is computed in the module (see *Decisions*). Every lunar line is
  followed by one line of caveat: a calculated lunar date can differ from the
  announced date in Iran by a day.

**Units.** Length, mass, volume, temperature, area, speed. Pick a category, a
unit on each side, type a number, read the answer. Swap flips the pair. On a
phone the two unit fields stack with Swap beside them, so names like Kilogram
and Pound are never cut short; a wide page keeps them side by side. Every
answer carries the factor it came from, so it can be checked by hand. Nothing
converts between categories, and nothing converts money.

- Standard units are exact: the 1959 international yard, the international
  pound, the US and imperial gallons, the SI prefixes.
- Seven Iranian units are offered (zar, shah gaz, mesghal, sir, man-e Tabriz,
  kharvar) and marked approximate with their assumed value, because they were
  never one number across Iran.

**Sizes.** Eight static charts: women's tops and trousers, men's tops and
trousers, women's, men's and children's shoes, and rings. Choose a chart, the
system you know, and the size; read every other system and the body
measurement the size stands for. Iran is shown as its own system: the European
number for clothes (+1 on shoes, as shops quote it), the metric ISO number for
rings.

Numbers are typed in Latin, Persian or Arabic digits, with `.` or `٫` or `,` as
the separator — a comma is the decimal separator when it is not plainly the
grouping form `1,234`, because that is the key a Persian or Arabic keyboard
puts where an English one has the point — and are answered in the digits of
the language the app is in. A well-formed day the module does not cover
(1900–2100) is told so in its own words, rather than that it was mistyped.

## Records

Two kinds of records live under `converter` in the module store, and one draft:

| kind | id | what it holds |
| --- | --- | --- |
| `recent` | random | `tab`, `label`, `payload`, `at`. The last 20 conversions, newest first, kept once per payload signature. |
| `favorite` | random | the same, for starred conversions. |
| `draft` | `state` | the tab, calendar, typed date, category, unit pair, value, chart, system and size row. One per person. |

`payload` is what the conversion *was*, not what it was called: a units record
keeps `{cat, from, to, value}`, a date record keeps the calendar and the three
parts, a size record keeps `{chart, sys, row}`. The label is rebuilt in the
current language from that payload, so a conversion made in English reads in
Persian after a language change. A record that has lost a field it needs is
skipped when the list is read, never thrown over: one malformed row cannot take
the history with it.

Deleting a record shows a banner with Undo, which writes the same record back
with its original id and time. A delete that arrives while a conversion is
still waiting to be kept cancels that wait, so the row does not come back by
itself.

## Decisions

**The lunar calendar is calculated, not observed.** The module uses the
tabular Islamic calendar: epoch 19 July 622 in the proleptic Gregorian calendar
(JD 1948440), months alternating 30 and 29 days, and a leap year when
`(11 × year + 14) mod 30 < 11`, which adds a day to Dhu al-Hijjah. It is pure
arithmetic: the same input gives the same answer in 2030 as in 2026, and it
needs no table and no network. Measured against 32 announced Iranian month
starts from 1440 to 1447 AH, 20 land on the same day, 8 a day earlier and 4 a
day later, never more than a day. That is why the caveat line is not a footnote
but part of the screen.

**A range, not the whole of time.** Civil years 1900–2100
(`converterFirstCivilYear`/`converterLastCivilYear`). Outside it the field says
so instead of guessing.

**Standard factors are exact, traditional ones are named assumptions.** The
length and mass factors come from the 1959 yard and pound and the SI; the
volumes from the definitions of the two gallons; temperature goes through
Celsius with absolute zero as a floor (below it the answer says so rather than
showing a negative kelvin). The Iranian units are the ones a shop or a recipe
still uses, at the value the README names, marked approximate with the
assumption in the note: mesghal 4.608 g, sir 75 g, man-e Tabriz 3 kg, kharvar
300 kg, zar 104 cm, shah gaz 112 cm.

**Size charts are printed facts, not formulas.** Clothes follow EN 13402 body
measurements at the European sizes sold in Iran (women 34–52, men 44–58), with
UK and US numbers derived from the same body. Iran is the European number.
Shoes follow ISO 19407 adult and children's tables by foot length in
millimetres, with Iran quoted as EU + 1. Rings are generated from BS 6820
(A = 37.5 mm, +1.25 mm per letter and half letter), with the US number from
`(c − 36.54) / 2.55` rounded to the quarter size, the Iranian shop number from
`round(c − 5)`, and the ISO circumference and diameter beside them. The screen
says charts differ between brands, because they do.

**Nothing leaves the phone.** No network call, no currency rate, no clock
service, no analytics. The only clock read is `DateTime.now()` for "today" and
the record times.

**One screen, three tabs, one hero.** The answer is always the hero at the top;
the fields below it only choose what to answer. A conversion is kept as a
recent once typing pauses for 1500 ms, not per keystroke — and never on a tab
switch, because a tab is not a conversion. The hero carries the module's own
teal (`_moduleHues['converter']`), the same hue every other module has.

## Research

Checked 13 November 2026.

Lunar and civil dates:
- Institute of Geophysics, University of Tehran, calendar centre — the announced
  lunar month starts used to measure the arithmetic calendar:
  <https://calendar.ut.ac.ir>
- Time and Date, Islamic calendar (the tabular rules and the 622 epoch):
  <https://www.timeanddate.com/calendar/islamic-calendar.html>
- The app's own Jalali conversion (`nexPersianDate`, `nexGregorianDate`) as the
  authority for solar dates, not a second implementation.

Units:
- NIST SP 811, *Guide for the Use of the International System of Units*,
  Appendix B (all the exact conversion factors): <https://www.nist.gov/pubs/sp/811/final>
- BIPM, *SI Brochure*, 9th edition: <https://www.bipm.org/en/publications/si-brochure>
- UK *Weights and Measures Act 1985*, Schedule 1 (the imperial gallon, the
  pound): <https://www.legislation.gov.uk/ukpga/1985/72/schedule/1>
- Encyclopaedia Iranica, *Weights and Measures*: <https://iranicaonline.org/articles/weights-and-measures>
- Dehkhoda dictionary, entries for mesghal, sir, man and kharvar (the values
  and their variation by city).

Sizes:
- EN 13402-3:2017, *Size designation of clothes — Body measurements and
  intervals*.
- ISO 19407:2023, *Footwear sizing — Mondopoint system* (adult and children's
  tables by foot length).
- ISO 8653:2016, *Jewellery — Ring-sizes* (circumference and diameter).
- BS 6820:1987, *Ring sizes* (the letter scale at 1.25 mm a step).
- Iranian shop practice for the +1 shoe offset and the ring number, which is
  the circumference in millimetres less five.

## Guide

### English

1. Open **Converter**. It opens on **Dates** with today's date in the calendar
   the app is set to.
2. Type a date — `1405/08/22`, `2026-11-13`, `13.11.2026`: any separator, in
   Persian, Arabic or Latin digits. The other two calendars appear above with
   the weekday. The chips switch the field to another calendar.
3. **Days between** opens two dates and gives the count — and the same span
   as years, months and days, the age a form asks for, counted in the calendar
   the dates are in; **A date, plus or minus days** shifts a date and shows
   the result in all three calendars. A minus sign goes before the number of
   days.
4. **Units**: pick a category, a unit on each side, type a number — the
   decimal separator can be `.` or `٫` or `,` (`2,5` is two and a half;
   `1,234` is a thousand). **Swap** turns the pair around, and the chip under
   the answer says what one of the other unit is worth. Units marked
   *approximate* show the value they assume.
5. **Sizes**: pick a chart, the system you know, and the size. Every other
   system and the body measurement follow.
6. Everything you convert is kept under **Recent**; the star at the top keeps
   the current conversion under **Starred**. Tapping a kept conversion puts it
   back — **Show again** in the row's menu does the same — and the menu stars
   it or removes it, with **Undo** to bring it back. The copy button copies
   the whole conversion, answer included.

### فارسی

۱. **تبدیل‌گر** را باز کنید. روی **تاریخ** و با تاریخ امروز در تقویمی که برنامه
   روی آن است باز می‌شود.
۲. تاریخ را بنویسید — `۱۴۰۵/۰۸/۲۲` یا `2026-11-13` — با هر جداکننده‌ای و با
   رقم فارسی، عربی یا لاتین. دو تقویم دیگر با روز هفته بالای صفحه می‌آیند و
   نشانه‌ها تقویم نوشتن را عوض می‌کنند.
۳. **روزهای میان دو تاریخ** فاصله را می‌دهد و همان فاصله را به سال، ماه و روز —
   سن به شکل فرم‌ها — در تقویمی که دو تاریخ در آن‌اند می‌گوید؛ **یک تاریخ،
   به‌اضافه یا منهای روز** تاریخ را جابه‌جا می‌کند و نتیجه را در هر سه تقویم
   نشان می‌دهد. علامت منفی پیش از شمار روزها می‌آید.
۴. **واحدها**: دسته، واحد هر دو سو و یک عدد — جداکنندهٔ اعشار می‌تواند `.` یا
   `٫` یا `,` باشد (`۲,۵` یعنی دو و نیم؛ `1,234` یعنی هزار و دویست و سی‌وچهار).
   **جابه‌جایی** دو سو را عوض می‌کند و زیر پاسخ نوشته می‌شود که یک واحدِ سوی
   دیگر چند می‌ارزد. واحدهای *تقریبی* مقداری را که فرض شده نشان می‌دهند.
۵. **اندازه‌ها**: جدول، دستگاهی که می‌شناسید و اندازه را انتخاب کنید؛ بقیهٔ
   دستگاه‌ها و اندازهٔ بدن می‌آید.
۶. هر چه تبدیل کنید در **اخیر** می‌ماند و ستارهٔ بالای صفحه تبدیل جاری را در
   **ستاره‌دار** نگه می‌دارد. با زدن روی هر ردیف، تبدیل به خانه‌ها برمی‌گردد —
   **نمایش دوباره** در منوی ردیف همین کار را می‌کند — و منو آن را ستاره می‌کند
   یا برمی‌دارد، با **واگرد** برای برگرداندن. دکمهٔ رونوشت کل تبدیل را با پاسخ
   رونوشت می‌کند.

## Changelog

### English

- **Review: the answer and Copy always match the fields.** Clearing or
  breaking a date or number removes the old answer and disables Copy, and an
  erased value is no longer kept as a stale recent. A quiet waiting card says
  what to enter when a field is empty, Copy confirms with a check mark, and
  unit names stay whole on narrow screens.
- **2.9.5 audit: the age a form asks for.** The days between two dates are
  also read as years, months and days, counted in the calendar the dates are
  in — a Persian birthdate reads a Persian age. The two ends of the sum are
  labelled, and one day says "One day", not "1 days".
- **2.9.5 audit: the comma is a decimal separator.** «۲,۵» reads two and a
  half — the key a Persian or Arabic keyboard puts where the point is —
  where it is not plainly the grouping form `1,234`, which still reads as one
  number.
- **2.9.5 audit: the years this module does not cover, said so.** A
  well-formed day outside 1900–2100 now says that, instead of being told it
  was mistyped; the empty field is no longer told anything.
- **2.9.5 audit: the hero wears its teal.** The hero, badge and marks use the
  teal the module declares, like every other module, instead of the theme's
  primary; the pair read the other way sits under a units answer; Done puts
  the keyboard away on every field; a screen reader hears what the hero is;
  the tab change eases its height; **Show again** in a row's menu puts the
  conversion back.
- **New module.** Dates across the solar, Gregorian and lunar calendars, with
  days between and date arithmetic; units in six categories, Iranian units
  included; eight size charts for clothes, shoes and rings.
- All three tabs work offline; records and the draft are kept in the module
  store, so the screen comes back as it was left.
- Lunar dates are calculated and say so; Iranian units are approximate and show
  their assumed value.

### فارسی

- **بازبینی: پاسخ و رونوشت همیشه با خانه‌ها یکسان‌اند.** با پاک‌شدن یا
  نامعتبرشدن تاریخ یا عدد، پاسخ قبلی پاک و رونوشت غیرفعال می‌شود و مقدار
  پاک‌شده دیگر در اخیر نمی‌ماند. وقتی خانه خالی است، کاشی آرام راهنمای نوشتن
  نشان می‌دهد، رونوشت با علامت تأیید پاسخ می‌دهد و نام واحدها روی صفحه‌های
  باریک کامل دیده می‌شود.
- **بازبینی ۲.۹.۵: سن به شکل فرم‌ها.** فاصلهٔ دو تاریخ به سال، ماه و روز هم
  گفته می‌شود، در همان تقویمی که دو تاریخ در آن‌اند — تاریخ تولد فارسی، سن
  فارسی می‌دهد. دو سرِ فاصله نام دارند و «یک روز» دیگر به شکل «۱ روزها» نوشته
  نمی‌شود.
- **بازبینی ۲.۹.۵: ویرگول، جداکنندهٔ اعشار.** «۲,۵» دو و نیم خوانده می‌شود —
  همان کلیدی که کیبورد فارسی و عربی جای نقطه می‌گذارد — هر جا که به شکل
  گروه‌بندیِ آشکارِ `1,234` نباشد، که همچنان یک عدد خوانده می‌شود.
- **بازبینی ۲.۹.۵: سال‌های بیرون از پوشش، با نام خودش.** تاریخ درستِ بیرون از
  ۱۹۰۰ تا ۲۱۰۰ حالا همین را می‌گوید، نه اینکه گفته شود اشتباه تایپ شده؛
  فیلد خالی هم دیگر تذکری نمی‌گیرد.
- **بازبینی ۲.۹.۵: سبزآبیِ خود ماژول.** هرو، نشان و نشانه‌ها از سبزآبیِ خودِ
  ماژول پیروی می‌کنند، مثل بقیهٔ ماژول‌ها، نه رنگ اصلی پوسته؛ زیر پاسخ واحدها
  نوشته می‌شود که یک واحدِ سوی دیگر چند می‌ارزد؛ کلید Done کیبورد را می‌بندد؛
  صفحه‌خوان می‌شنود که هرو چیست؛ جابه‌جایی زبانه‌ها با نرمی انجام می‌شود؛ و
  **نمایش دوباره** در منوی ردیف، تبدیل را به خانه‌ها برمی‌گرداند.
- **ماژول تازه.** تاریخ در تقویم‌های شمسی، میلادی و قمری، با فاصلهٔ دو تاریخ و
  جمع و تفریق روز؛ واحدها در شش دسته، با واحدهای ایرانی؛ هشت جدول اندازه برای
  پوشاک، کفش و انگشتر.
- هر سه زبانه بی‌اینترنت کار می‌کنند؛ تبدیل‌ها و پیش‌نویس در انبار ماژول می‌مانند،
  پس صفحه همان‌گونه که رها شده برمی‌گردد.
- تاریخ قمری محاسبه می‌شود و همین را می‌گوید؛ واحدهای ایرانی تقریبی‌اند و مقدار
  فرض‌شده را نشان می‌دهند.

## Platform requests

1. **Applied at the 2.9.5 audit.** `'converter': 176` now sits in
   `_moduleHues` in `lib/modules/module_hero.dart`, so the hero wears the
   teal the module declares (`NexHue.teal`) instead of the theme's primary,
   and `converter` joined the V-06 contrast guard in
   `test/visual_audit_guards_test.dart` with the other eighteen.
2. **Settled before this audit.** `test/module_preview_test.dart` now counts
   the stored add-ons as eighteen, Converter among them; the two failures
   this README used to name are gone.
3. **Nothing else.** The module needs no new service, no table, no permission
   and no network. It reads and writes only its own records through
   `NexModuleStore`.

## Checks

Run in `apps/client`, Flutter 3.47.9:

```
flutter pub get
dart format lib/modules/converter test/modules/converter
flutter analyze --fatal-infos
flutter test test/module_kit_test.dart test/modules/converter
flutter test
```

`flutter analyze --fatal-infos` reports no issues. `test/modules/converter`
holds 70 tests: every calculation, parser and chart generator, the malformed
records, and the screen in both languages, light and dark, at twice the text
size and on a 360 dp-wide phone. The module gate
(`test/module_kit_test.dart`) passes, with the converter tests: 116 tests, all
passing.

Full suite: 3,622 tests in 10m43s, 2 failures, both the stale
`test/module_preview_test.dart` counts named under *Platform requests*, which
that suite has since corrected to eighteen. No other test fails.

The 2.9.5 audit's changes (the age line, the comma rule, the out-of-range
message, the hue, and the rest of its changelog) were authored outside a
Flutter environment: their arithmetic was verified by an exact replication of
the algorithms, and the patch verified with `git apply --check`, but the
commands above were **not re-run for them** — run them before merging.

The tests that touch records and the screen need a real `libsqlite3`; on a
machine whose only copy is `libsqlite3.so.0`, point `LD_LIBRARY_PATH` at a
directory holding a `libsqlite3.so` symlink to it.
