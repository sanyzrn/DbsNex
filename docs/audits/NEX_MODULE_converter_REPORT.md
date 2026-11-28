# NEX — Deep Module Audit, Creative Upgrade & Patch Delivery
## Module: `converter`

- **Repository:** <https://github.com/sanyzrn/DbsNex>
- **Audited commit (main):** `9bc92e223395455bb488d52292ef95d8955f0b2b` ("Release/2.9.5 (#523)", 2026-11-28)
- **Scope:** `apps/client/lib/modules/converter/` (19 source files, ~4.2 k lines) and
  `apps/client/test/modules/converter/` (7 test files, ~1.4 k lines), plus two directly
  tied platform touch-points and the user-facing changelogs. The module is registered
  (`module_registry.dart`) and **available** (`module_rollout.dart`) — it is live, not Soon.
- **Patch:** `NEX_MODULE_converter_FIXES.patch` — standard unified Git patch, 19 files,
  +694/−92, generated with `git diff` against the audited commit.

---

## 1. Confirmed bugs and weaknesses discovered

1. **Comma-as-decimal-separator silently misread by 10×.** The module README promises
   "Numbers are typed … with `.` or `٫` or `,` as the separator", but
   `converterParseNumber` stripped every ASCII `,` and every Arabic comma `،` as a
   thousands separator: «۲,۵» read as **25**, not 2.5. On Persian/Arabic keyboards the
   decimal key emits a comma (ISO/IEC 9995 behavior), so this is a real, silent
   tenfold data-entry error for the module's own audience.
2. **Out-of-range dates got the "mistyped" message.** A well-formed day outside the
   module's 1900–2100 window (e.g. `1850/01/01`) produced the same
   *"Write the date as year/month/day."* error as `1405/13/01`. The string
   `dateOutOfRange` existed in both languages but was **never referenced by any code**
   — an unfinished feature.
3. **Five dead string keys — five unfinished features:** `dateOutOfRange`,
   `daysBetweenFrom`, `daysBetweenTo`, `addDaysStart`, `restore` were all defined in
   `converter_strings.dart` and all unused: the Days-between sheet's two fields were
   both labelled "Date (year/month/day)", the Add-days start field likewise, and the
   history row menu had no "Show again" action.
4. **The hero rendered in the wrong colour.** `NexModuleHero` looks the module up in
   `_moduleHues` (`module_hero.dart`); `converter` had no entry, so the hero fell back
   to the theme's primary instead of the teal the module declares
   (`NexHue.teal`, hue 176) — a documented-but-unapplied platform request in the
   module's own README.
5. **English singular grammar:** the Days-between result said *"1 days"* /
   *"1 days earlier"* for a count of one (`daysBetweenResult`/`daysEarlier` templates
   had no singular form).
6. **Inconsistent empty-field error behavior:** the Add-days sheet suppressed its
   error while a field was empty, but the main screen and the Days-between sheet did
   not — clearing a field there immediately scolded the user.
7. **README drift:** the module README claimed it "ships as Soon" (it is available
   since 2.7.0), claimed a 900 ms keep-pause (the code uses 1500 ms), and its
   Platform-requests section described a preview-test failure that the current suite
   no longer has.

Non-bugs audited and deliberately left as-is (spec-encoded by tests/design): the
Today button does not keep a Recent (a tap-through of the 2.7.1 "only what was
converted is kept" rule), temperature's "1 °F = −17.2 °C" factor line (a true
statement), and the tabular lunar calendar itself (measured at 20/32 exact, ±1 day
otherwise).

## 2. Implemented fixes

- **Comma rule (`converter_number.dart`):** a comma is a decimal separator — in Latin,
  Persian or Arabic digits, and the Arabic comma `،` — unless it is plainly the
  grouping form `1,234,567`, or a point/slash has already appeared, in which cases it
  still reads as grouping. «۲,۵» → 2.5; `1,234` → 1234; `1,234.5` → 1234.5;
  `12,34` → 12.34. The README's promise is now true.
- **Out-of-range vs mistyped (`converter_date.dart`, screen, both sheets):** new
  `converterParseDate` result — the day, or `ConverterDateProblem.notADate` /
  `.outOfRange` (backed by a new `existsInOwnCalendar` getter). A shared
  `converterDateErrorText` now gives all three date fields the right message, and an
  empty field no longer shows an error anywhere. `ConverterDate.parse` is unchanged
  in signature and behavior for every existing caller.
- **English singulars:** "One day." / "One day earlier." for counts of one.
- **Hero colour (`module_hero.dart`):** `'converter': 176` added to `_moduleHues`, and
  `'converter'` added to the V-06 3:1 contrast guard in
  `test/visual_audit_guards_test.dart` so the new hue is guarded like the other
  eighteen.
- **README corrected:** Soon→available, 900→1500 ms, stale platform requests
  rewritten as applied/settled; the module changelog records this audit's changes in
   both languages.

## 3. New features and creative enhancements

- **Exact age (محاسبهٔ سن) in the Days-between sheet.** New `converterAgeBetween`
  gives the span as whole years, months and days **counted in the calendar the dates
  are in** — a Persian birthdate reads a Persian age (39y 8m 25d for
  1365/11/27 → 1405/08/22; the same pair in the Gregorian calendar reads 39y 8m 28d —
  both are correct in their own calendar). It uses the clamped add-months algorithm
  the mature libraries use (a 29 Feb birthdate lands on the 28th a year it cannot
  keep), never produces negative days, and treats the pair symmetrically. Shown only
  when the span has reached a month (a 3-day span is not "0 years, 0 months, 3 days")
  and not for a reversed pair. Persian renders «۳۹ سال و ۸ ماه و ۲۵ روز» with the
  « و » joiner; zero parts are omitted.
- **Dead strings made real:** the two ends of the Days-between sheet are labelled
  **From / To** («از تاریخ / تا تاریخ»), the Add-days start field says **Start
  date**, the three-calendar block in the Add-days sheet is headed **All three
  calendars**, and a history row's menu gains **Show again** — the same thing tapping
  the row does, for discoverability and screen readers.
- **The way-back chip on every units answer:** the hero for `70 kg = 154.3236 lb`
  now also shows `1 lb = 0.4536 kg` — the number the person going the other way next
  will want.
- **Keyboard Done dismisses:** every field (date, value, sheet fields) now closes the
  keyboard on Done — the answer has been on screen since the first keystroke, and the
  keyboard was covering it.
- **Hero semantics:** `semanticsLabel: '<eyebrow>: <headline>'` so TalkBack/VoiceOver
  hears "Solar Hijri: 22 Aban 1405" rather than a bare date.
- **Tab-height easing:** `NexSegmentSwap(…, resize: true)` — the Dates/Units/Sizes
  panels are of very different heights; the change now eases instead of jumping.

## 4. Architectural and performance notes

- **No architectural change:** no new imports beyond the module API, no new files, no
  record-format change (drafts and history remain `v: 1`), backward compatible with
  every stored record — unknown fields are still skipped, never thrown over.
- The heavier `converterParseDate` is one pass over ~30 characters per keystroke;
  `parse` is now a thin wrapper, so all existing call sites keep their cost.
- The age computation is O(1) month arithmetic over JDN day numbers already used by
  days-between; nothing iterates.
- `resize: true` reuses the kit's `NexAnimatedSize`; the hero card continues to be
  built once, outside the entrance tween.

## 5. Research findings relevant to Iranian users

- **Exact age is a headline feature of the most popular Iranian date apps** —
  Cafe Bazaar / Myket list dedicated "محاسبه سن" apps (سن‌یار, محاسبه سن, "تبدیل تاریخ و
  سن دقیق") for newborn age (vaccination schedules), legal age (سن قانونی — the
  18-year military-service threshold at the first of the birth month, per
  heyvagroup.com and university قواعد نظام وظیفه pages), school enrolment and
  marriage age. The module had day counts but no years/months/days breakdown — now it
  does, in the calendar the user is actually working in.
- **Persian keyboards and the decimal comma:** ISO/IEC 9995 keyboards put the
  decimal-separator key where the point is on an English layout, and Persian writers
  commonly use `,` or `،` for decimals («۲,۵») while the official separator ٫ is often
  unavailable — the parse rule above follows the same convention calculators use
  (grouping only in the strict `1,234,567` shape).
- Verified against the module's own standards sources (README research section):
  the unit factors, size tables and the tabular lunar calendar were audited and left
  untouched; the lunar ±1-day caveat line stays on screen.

## 6. Tests performed — actual results

**Environment limitation (transparent):** this sandbox has **no Flutter/Dart SDK**,
so `flutter analyze`, `flutter test` and `dart format` were **not** run; nothing below
should be read as a substitute for them. What was actually performed:

| Check | Tool | Result |
| --- | --- | --- |
| Patch applies to the audited commit | fresh clone @ `9bc92e2`, `git apply --check` | **clean** (19/19 files) |
| Patch applies for real, identical result | `git apply`, then `cmp` every changed file vs the authoring tree | **byte-identical**, no differences |
| Patch hygiene | `git diff --check` | no whitespace errors |
| Age algorithm, comma rule, problem classification | exact Python replication of the new algorithms (`scripts/verify_converter_logic.py`), incl. every number the new tests assert | all cases as designed, including the pre-fix regression catch (`1,234` would have read `1.234` — fixed before delivery) |
| en/fa string parity (module gate) | key-set comparison | 178 = 178 keys, none missing, none empty |
| Structural sanity | brace/paren/bracket balance after comment/string stripping on all 19 changed files | all balanced |
| Line width (dart format, 80 col) | character-length audit | no new line over 80 (pre-existing Persian literals untouched) |
| Golden tests capturing the converter | search of `test/goldens` | none |

**Tests added to the suite (to be run in a Flutter environment):**
`converter_date_test.dart` — problem classification (out-of-range × 4, not-a-date × 4,
ok × 1) and the age function × 5 (Persian birthdate with the 14515-day cross-check,
30-day-month carry, symmetry, Gregorian end-of-month clamping × 4, lunar × 2);
`converter_number_test.dart` — comma-decimal × 7 inputs, grouping preservation × 6;
`converter_widget_test.dart` — the out-of-range message on screen, the age line in
English and in Persian, "One day."/"One day earlier.", no age row under a month,
From/To labels, "All three calendars" heading, "Show again" restoring a conversion,
and the way-back chip × 2 assertions inside an existing test. **All 70 pre-existing
module tests were preserved assertion-for-assertion.**

## 7. Patch application instructions

```bash
git clone https://github.com/sanyzrn/DbsNex.git
cd DbsNex
git checkout 9bc92e223395455bb488d52292ef95d8955f0b2b   # the audited main commit
git apply --check NEX_MODULE_converter_FIXES.patch       # must print nothing
git apply NEX_MODULE_converter_FIXES.patch

# Then, in apps/client (Flutter 3.47.9, needs a real libsqlite3 — see module README):
flutter pub get
dart format lib/modules/converter test/modules/converter
flutter analyze --fatal-infos
flutter test test/module_kit_test.dart test/modules/converter
flutter test
```

No remote repository, branch, commit or PR was created; the patch is a working-tree
diff. Files it touches: 12 in `lib/modules/converter/` + its README, 3 test files under
`test/modules/converter/`, `lib/modules/module_hero.dart` (hue entry),
`test/visual_audit_guards_test.dart` (contrast guard), and the three user-facing
changelogs per repo convention (`CHANGELOG.md`,
`apps/client/assets/CHANGELOG.md` — kept identical — and `CHANGELOG.fa.md`, all under
*Unreleased*).

## 8. Remaining limitations, risks, and unverified areas

- **Not verified in this environment:** `flutter analyze`, the 3,622-test suite, and
  `dart format`. The logic-level checks above are strong but not a substitute; the
  module README's Checks section now says plainly that this audit's changes were
  authored outside a Flutter environment and must be run before merging.
- **`2,500`-style ambiguity:** a comma followed by exactly three digits reads as
  grouping (2500), matching calculator convention; a user who meant 2.5 must type
  `2,5` or `2٫5`. Deliberate rule, documented here and in the README.
- **Age for a reversed pair** shows the symmetric span, not a negative age — by
  design (a span has no sign).
- **Lunar dates remain tabular** (measured 20/32 exact against official Iranian month
  starts, ±1 day otherwise); the on-screen caveat is unchanged. Lunar *age* counts
  tabular months, so a month boundary off by a day shifts the age by that day at
  most.
- **Platform touch-points** (`module_hero.dart`, `visual_audit_guards_test.dart`)
  were modified only because the module's own README requests them; the hue (176)
  shares `NexHue.teal`'s value with `smoke_free`, exactly as requested, and passes
  through the same 3:1 readability walk as every other entry.
- Considered and **not** built, to keep the patch focused: number-to-Persian-words
  (cheque territory), next-birthday countdown (Occasions territory), and currency
  conversion (rejected by module design: no network, no rates).

## Integration review

- Applied to the audited main commit, with both shipped changelogs synchronized.
- Reject malformed comma/grouping input; preserve explicit Arabic thousands and support leading-zero and leading-comma decimals.
- Guard calendar conversion against extreme years and normalize mixed-calendar age calculations to the first date's calendar.
- Add singular age units and fix the out-of-range widget test to select Gregorian explicitly. Extend regression coverage.
- Flutter/Dart unavailable in the integration environment; CI must validate the resulting changes before merge.
