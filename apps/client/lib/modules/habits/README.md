# Habits 2.13

Available from Tools → Add modules. Existing habits and check-ins are preserved.

Plans: daily, selected weekdays, N times per week, or every N days from the
creation date. Goals can be ticks or numeric amounts. Legacy check-ins without
an amount represent a completed goal. Partial logs never count as complete
in streaks, totals or weekly completion rates.

Today shows pending, completed and resting habits. Detail includes the current
and best streak, consistency, completion rate, a 16-week heatmap, a calendar
with done/partial/missed/off states, and exact history. Calendar dates use the
chosen calendar; arithmetic uses civil dates and the saved first weekday.

Reminder preferences live in `remind/<habit-id>`. Legacy daily alarms migrate
before replacement. Reminders are one-shot alarms for the next due unfinished
day; app start/resume, logging and edits rearm them. They do not guarantee
recurrence while the app remains unopened. Archiving cancels the alarm but
keeps the preference. Delete and Undo preserve history, drafts, day notes,
badges and settings. Since 2.13 a habit may have up to three reminder times
and a personal message; see “The app upgrade” below.

The optional module brief hook calculates remaining habits locally. The
presentation widget joins it to the daily brief only at display time; no
module records enter the AI request, cache or fingerprint.

## 2. Records

Kind `habit`, store-generated stable ID:

```json
{"name":"Morning stretch","note":"5 minutes","schedule":"weekly","target":3,"archived":false,"createdAt":"2026-10-12T08:00:00.000"}
```

`name`/`note`: string; `schedule`: daily/weekly/days/every; `target`: integer 1–7
(1 for daily); `archived`: boolean; `createdAt`: ISO timestamp. Legacy/default
values are empty text, daily, target 3 (weekly) / 1 (daily), false, epoch.
Editing preserves identity/history and archive state. Version 2 adds `days`
(weekday integers), `every` (2–30 days), `goal` (1–9999), `unit`, `icon` and
`hue` (0–7). Old records need no destructive migration. A check's optional
`amount` records partial progress; absent means a full goal, including after
an old tick habit is edited into an amount habit.

Kind `check`, deterministic ID `<habit-id>:<YYYY-MM-DD>`:

```json
{"habit":"h1","date":"2026-10-12","at":"2026-10-12T08:30:00.000"}
```

`habit`: parent ID string; `date`: local civil date; `at`: ISO timestamp.
An invalid date reads as unknown (`""`), never today. Full ISO historical date
strings are normalized to their civil-date prefix; impossible dates are ignored.
Invalid `at` reads as epoch. Future checks are kept but excluded from every
count and the displayed recent history. Duplicate civil dates count only once.

Kind `settings`, stable ID `week`:

```json
{"v":1,"firstDay":1}
```

`firstDay`: Dart weekday 1 Monday … 7 Sunday, default **6 Saturday**.
The default preserves old summaries in both languages. It is explicitly chosen
inside this module and does not read/change any Nex preference.

A habit may also carry `pauses`: an array of `{"from":"YYYY-MM-DD","to":"YYYY-MM-DD"}`
inclusive rest stretches, at most 40 (older ones fold away). A rest day is not
due, not missed and not in any rate; a weekly target's week that holds a rest
day is left out of its streak and rate; the reminder waits for the first day
after the rest. A check-in made during a rest still counts. Fields this
version does not know are kept in the record and written back on edit,
archive, pause and amount changes (2.8.14).

Drafts are stored under kind `draft`, IDs `<editor>:<record-id>` or
`<editor>:new`, with `{v: 1, base: <JSON string of original body>, fields: {...}}`.
Field values are strings from the editors plus typed choices described below.
`fields.recordId` is an optional stable target ID for new records: if that record
already exists, a leftover checkpoint is not reopened as a new unsaved record.
A cleanup failure may replace the draft with `{v: 1, discarded: true}`; this
marker has no fields/base and is ignored on read.
Serial, coalesced writes keep the latest snapshot; back/swipe keeps it, explicit
Cancel discards it, successful Save clears it. A baseline fingerprint rejects
stale drafts after a final record changes. These records stay in this module's
store/backups and never count toward progress or balances.

Habit draft fields include `name`, `note`, `unit`, `plan`, `weekly`, `target`,
`days`, `every`, `counted`, `goal`, `icon` and `hue`.

Compound deletion uses kind `operation`, ID `<parent-kind>:<parent-id>`, body
`{v: 1, records: [{kind: string, id: string, body: JSON object}, ...]}`.
A complete raw snapshot (children, related edit draft, then parent) is written
before deletion. After success the journal is removed. A failed/interrupted
deletion is restored on the next read. Undo restores raw bodies including
unknown historical fields. The store supplies new `updatedAt` values; original
record IDs and all body data are retained. Atomic transactions are not exposed
by the kit: the recovery journal is the bounded offline fallback.

## 3. Decisions

- Civil-day arithmetic uses UTC calendar midnights after extracting local
  year/month/day. A late-night and early-morning check are distinct days;
  DST never changes a day/week count. No 24-hour subtraction defines a check.
- A streak is the most recent run of completed intervals with **at most one
  missed interval in the entire run**, not one per gap. A completed interval
  is one checked day (daily) or a week meeting its target (weekly).
- Today/current week may remain pending. Latest completion in this interval
  or the previous one keeps the run; two intervals back uses the single grace
  now. Three intervals back ends the displayed streak. Walking back stops at
  a second missed interval, even when the misses are separated by completions.
- Grace counts zero completed intervals. `graceNow` is the current allowance;
  `graceInside` identifies a forgiven gap between completions. A pending grace
  cannot additionally forgive a historical gap. Old history is never erased.
- Changing week start recalculates all weekly groupings/streaks while preserving
  every check-in. Language changes do not change this persisted boundary.
- Malformed checks cannot fabricate progress; a zero current streak with earlier
  history says “A fresh start today”, rather than “No check-ins yet”.
- Every date a person reads is drawn by the platform calendar formatter
  (`nexModuleDateLabel`): each check-in history row, the two-week window's
  range and the habit's start day (`createdAt`). Relative words stay where
  they read best — today, yesterday, N days ago — with the absolute day
  beside them. Storage never changes: keys stay civil, timestamps stay
  ISO 8601, and a UTC key is rebuilt as a local civil day before it is
  labelled, so a western time zone never prints the day before. An unknown
  (epoch) creation date shows nothing rather than a wrong day.
- Forms checkpoint locally as typed; errors leave input intact and permit retry.
  Writes use stable IDs and double taps are guarded. No data leaves the module.
- Taking a check-in back is the one delete an accidental tap can cause. Its
  snackbar Undo writes the exact original record — same id, same day, same
  original moment — so an accidental removal never rewrites when it happened.
  Habits and check-ins order newest-first with an id/timestamp tiebreak, so
  equal or legacy records keep one stable order instead of shuffling per load.

## Rest days and everyday ideas (2.8.14)

A habit can rest: **Take a rest…** on its page offers today, 3, 7, 14 or 30
days, or a chosen last day. The rest is stored on the habit as inclusive
civil dates, so it is part of its history rather than a setting that moves.
While it lasts the habit leaves Today's to-do list for a visible **Rest days**
section, its reminder is silent, and its streak, best streak, consistency and
rates walk past those days. Ending early trims the rest to yesterday, so
today is a habit day again; ending one that began today removes it.

The editor's ideas open with the everyday Iranian ones — the five daily
prayers (an amount of 5), a few pages of the Quran (3) and a weekly charity —
beside water, reading, walking, exercise, language, sleep, screen time,
tidying and journaling. A habit's page also shows how often it was kept over
the last 7, 30 and 90 days (12 finished weeks for a weekly target), and a day
with many habits draws every arc of its ring instead of folding the gaps
inside out.

## The app upgrade (2.13)

The module keeps its own folder and uses only `module_api.dart`. The one
shared addition is `module_photo.dart` — `NexModulePhotoField` and
`NexModulePhotoThumb`, exported through the module API — so a module photo
goes through the platform camera sheet, media store and viewer without a
module touching `dart:io` or the camera itself.

Habits now opens on three inner tabs in the same screen: **Today**,
**Insights** and **Manage**.

- **Tags, pinning and arrangement.** A habit can carry `tags` (array of
  strings: trimmed, ≤ 30 characters each, at most 8, no case/spacing
  duplicates) and `pinned` (boolean). Both are optional and unknown fields
  still round-trip. Presentation choices live in kind `settings`, id `ui`:
  `{v: 1, sort: 'newest'|'name'|'streak'|'manual', order: [habit ids]}`.
  Pinned habits always lead; Today and Manage share search, tag filters and
  sort. Search folds Persian spelling and Latin case over name, note, unit
  and tags.
- **Day notes and photos.** Kind `dayNote`, deterministic id
  `<habit-id>:<YYYY-MM-DD>`, body `{habit, date, note, photo?, at}`. It is a
  separate record from the check-in, so ticking, amount logging and their
  Undo never touch it. An empty note and photo removes the record; a photo is
  only a media reference from `NexModulePhotoField` (paths and web addresses
  are dropped). Deleting gives Undo with the exact body restored. The detail
  page shows today’s note card and includes notes and photo thumbnails in the
  history.
- **Badges.** Kind `badge`, id `<habit-id>:<key>` or `all:<key>`, body
  `{key, habit?, at}`. Earned from the same honest standings the screens
  show: per habit `first`, `streak3`, `streak7`, `streak30`, `century`
  (streak targets adapt for weekly habits: 2/4/12) and app-wide `allToday`,
  `checks10`, `checks50`, `checks100`, `checks365`. An unlocked badge stays
  earned with the day it opened. Badge writes are isolated in try/catch so a
  failed write never blocks a check-in. The first full day after opening
  shows a small, timer-free celebration card; a fresh badge shows a card
  that can be dismissed.
- **Insights and export.** Everything is computed locally from the same
  standings: today’s progress, days kept, average consistency, best weekday,
  14-day bar rhythm, per-habit consistency, most-consistent and needs-a-nudge
  callouts. Summary text uses `nexModuleShareText`/`nexModuleCopyText`. The
  export sheet offers the summary, check-ins CSV (UTF-8 BOM, escaped cells)
  and complete JSON (habits, checks, dayNotes, badges; no reminder alarms).
- **Advanced reminders.** `remind/<habit-id>` is
  `{v: 2, on, minutes, times, message}` with up to three sorted distinct
  times and an optional personal message (140 characters). `minutes` stays
  the first time for older readers; a record without `times` reads as its
  one `minutes` time. Platform keys are `habit:<id>`, `habit:<id>:1` and
  `habit:<id>:2`. Arming, keep-up, archiving, deleting and turning the switch
  off clear every slot. A personal message replaces the default alert body;
  otherwise the existing named/progress wording is used.
- **Deletion.** `captureHabitBundle` now also captures the habit’s `dayNote`
  and `badge` records beside checks, draft and reminder preference, so Undo
  restores everything. Daily-note delete in its sheet offers its own Undo.

## 4. Guide

**English:** Add one small habit, daily or with a weekly target, then check it
off with one tap. Your streak counts what you completed and can forgive one
missed day or week, clearly labelled. Choose your week start in the module's
settings. Take a rest for a day or a chosen stretch — travel, illness, a hard
week — and those days neither count nor break a streak, and the reminder
waits. Archive to take a break without losing history. Delete has Undo;
leaving an unfinished editor keeps a local draft. Habits now has three tabs —
Today, Insights and Manage. Search, filter by tags, pin, sort or arrange habits
by hand; add a note and photo to any day on its page; set up to three reminder
times with a personal message; see your two-week rhythm, consistency, badges
and a shareable summary in Insights; and export check-ins as CSV or JSON from
Manage.

**فارسی:** یک عادت کوچک با برنامهٔ روزانه یا هدف هفتگی بسازید و با یک لمس
انجامش را ثبت کنید. آمار تداوم فقط کارهای انجام‌شده را می‌شمارد و برای یک
روز یا هفتهٔ جاافتاده، فرصت جبران مشخصی دارد. روز شروع هفته را از تنظیمات
ماژول انتخاب کنید. برای یک روز یا چند روز — سفر، بیماری، هفته‌ای سخت —
استراحت بگذارید؛ آن روزها نه در تداوم شمرده می‌شوند نه آن را می‌شکنند و
یادآور هم تا پایان استراحت ساکت می‌ماند. بایگانی، تاریخچه را نگه می‌دارد؛
حذف با بازگردانی همراه است و ورودیِ فرم ناتمام به‌صورت پیش‌نویس محلی می‌ماند.
عادت‌ها حالا سه زبانه دارد — امروز، بینش‌ها و مدیریت. با جست‌وجو، برچسب،
سنجاق و مرتب‌سازی سریع عادت را پیدا کنید؛ در صفحهٔ هر عادت برای هر روز
یادداشت و عکس بگذارید؛ تا سه ساعت یادآور و پیام شخصی تنظیم کنید؛ و در
بینش‌ها ریتم دو هفته، پیوستگی، نشان‌ها و خلاصه‌ای برای هم‌رسانی را ببینید یا
در مدیریت ترتیب را بچینید و خروجی CSV یا JSON بگیرید.

## 5. Changelog

- EN: Habits: configurable week start, deterministic single-grace streaks,
  honest historical checks, recoverable drafts and accessible compact forms.
- FA: عادت‌ها: تنظیم روز شروع هفته، فرصت جبران دقیق، اصلاح ثبت‌های تاریخی،
  پیش‌نویس قابل‌بازیابی و فرم‌های مناسب صفحهٔ کوچک و متن بزرگ.
- EN: Habits: calendar-true dates — each check-in day, the two-week range and
  the habit's start day now shown in the platform's own calendar, Jalali
  included.
- FA: عادت‌ها: تاریخ‌ها حالا با تقویم خود پلتفرم — از جمله جلالی — دیده
  می‌شوند؛ روزِ هر ثبت، بازهٔ دوهفته و روز شروع عادت.
- EN: Habits: removing a day's check-in now offers Undo, restoring the exact
  original record — the day and the moment it was first made.
- FA: عادت‌ها: برداشتن ثبتِ روز حالا با «بازگردانی» همراه است و همان ثبتِ
  اصلی — با همان روز و همان لحظهٔ نخست — برمی‌گردد.
- EN: Habits 2.8.14: rest days (today, a few days, or until a chosen day) that
  neither count nor break a streak, everyday ideas for prayers, the Quran and
  charity, rates over 7/30/90 days, and a ring that draws every habit.
- FA: عادت‌ها ۲٫۸٫۱۴: روزهای استراحت (امروز، چند روز یا تا روزی مشخص) که نه در
  تداوم شمرده می‌شوند نه آن را می‌شکنند، ایده‌های نماز و قرآن و صدقه، درصد
  هفت‌روزه و ماهانه و سه‌ماهه، و حلقه‌ای که همهٔ عادت‌ها را می‌کشد.
- EN: Habits 2.13: three tabs (Today, Insights, Manage), search, tags, pinning,
  manual arrangement, daily notes and photos, badges and a full-day
  celebration, insights with a 14-day chart and consistency, shareable summary,
  CSV/JSON export and up to three reminder times with a personal message.
- FA: عادت‌ها ۲٫۱۳: سه زبانهٔ امروز، بینش‌ها و مدیریت، جست‌وجو، برچسب،
  سنجاق‌کردن و چیدمان دستی، یادداشت روزانه و عکس، نشان‌ها و جشن روز کامل،
  بینش‌ها با نمودار ۱۴ روز و پیوستگی، خلاصهٔ قابل‌هم‌رسانی، خروجی CSV/JSON و
  تا سه ساعت یادآور با پیام شخصی.

## 6. Platform requests

1. ~~Shared Jalali date picker/formatter through `module_api.dart`.~~
   **Fulfilled:** the kit exports `NexModuleDateEntry`, `nexPickModuleDate`
   and `nexModuleDateLabel`. Every date this module shows — each history
   row, the two-week window, the habit's start day — goes through
   `nexModuleDateLabel`, so Jalali reads as Jalali. The module has no date
   a person types (the one-tap check-in is always today), so there is no
   field to wrap in `NexModuleDateEntry`; relative wording stays where it
   reads best. Civil storage keys and ISO timestamps are unchanged.
2. ~~`NexTextField` exported through the module API.~~ **Fulfilled:** the
   note field uses the exported `NexTextField`; the name stays one line
   inside `NexAutoDirection`; the stored note reads through
   `NexTextDirection`.
3. Optional atomic batch storage for parent/child changes. The local recovery
   journal currently protects interrupted compound deletion without bypassing
   `NexModuleStore`.

## 7. Checks

Current pass (this repository, this folder only), run from `apps/client`
with the repository's pinned Flutter **3.35.5** / Dart **3.9.2**:

```text
dart format lib/modules/habits test/modules/habits        # no diff
flutter analyze --fatal-infos                             # clean
flutter test test/module_kit_test.dart -j 2                # gate green
flutter test test/modules/habits -j 2                       # all green
```

The module's two folders are the only changes; no core source, ARB,
dependency, registry or rollout edits are involved. Exact counts are in
the shared worklog entry for this pass.

Tests cover Persian RTL and English LTR, light/dark, text scale 2.0 at
320x640, reduced motion, reopening, store isolation, failed writes with
retry, draft coalescing, back waiting for the latest durable checkpoint,
retry after a failed flush, interrupted compound deletion with exact-body
recovery, check-in removal with exact-record Undo from both the Today list
and the detail page, the archive screen's empty-state action, the
Jalali/Gregorian display of every absolute date, and
meaningful user journeys. Persian strings carry no bidi control
characters; every icon-only button has a tooltip; the progress rows carry
Semantics labels.

## 2.1.11 changes

- 2.1.11: optional daily reminder per habit (switch + time on the habit's page); one primary action on an empty page.

## Calendar and how often (2.1.13)

The detail page has a month calendar in the calendar the person reads (Jalali
or Gregorian, weeks starting on the chosen first day). A tap on any day up to
today makes that day's check-in — the same record, `<habit-id>:<YYYY-MM-DD>`,
as the Today button — and a tap on a marked day takes it back, with Undo. A
day to come cannot be marked; a day before the habit began can. **How often**
counts days checked of the days since the habit began (7, 30 and 90 days, the
window cut to the habit's life) for a daily habit, and weeks that met the
target among the last twelve *finished* weeks for a weekly one; the week in
progress and a first week that began mid-week are never counted against it.
Streaks and the forgiven interval are unchanged. Version 2.4.1 adds specific weekdays and every-N-days plans; only scheduled
days count towards those streaks.

