# Prompt studio / کارگاه پرامپت

## 1. Screens

An offline personal library, reusable blocks, deliberate double-brace variables,
live filled preview, favorites, category/text search and ten earlier text versions.
Typed blanks support optional values, longer text, numbers, choices and defaults.
The workbench supports saved values and sharing. The library groups duplicate
text, and the version history can preview changes before loading an older version.
Starters create editable drafts only; no sample records are silently saved.
The home separates prompts, favorites and blocks. Prompt use opens the workbench;
blocks open their editor. The editor can insert a snapshot of another block and
load a historical version for review before saving.
The editor also has a focus mode (only the text and the actions that act on it),
find & replace, and an undo of structural changes — Replace all, an inserted
block, an inserted blank, a loaded version — where each action is exactly one
undo step and typing never is. The library sorts by last change, title, use
count or last use, and narrows by tag; tags are edited from a row's menu and
fold with the rest of the search. A prompt lab per entry shows the versions
the record already keeps, compares any two of them, and holds results recorded
by hand — a pasted answer, a note and a verdict, with the wording it tested —
without contacting any service.

## 2. Records

Namespace `prompt_studio`, kind `entry`, schema `v:1`, store-generated ID.
Fields: title (1–100 characters), body (1–50000), category (0–40), notes (0–2000),
block/favorite booleans, updatedAt ISO timestamp, optional history (last ten
snapshots of text fields and flags, with `at`). Unknown top-level fields survive
fresh edits. Invalid records remain visible for repair or confirmed deletion.
An edit plus its prior version is one record write, not a multi-write transaction.

Optional workbench fields on the entry are `uses` (int), `lastUsedAt` (ISO timestamp)
and `presets` (a map of IDs to names and saved values). They follow the entry in
backup, confirmed deletion and Undo. Copy and Share update the usage counters.
Optional library field `tags` (list of strings, at most twelve, each 1–40
characters after trimming, first-appearance order) narrows the list and joins the
search text. Optional lab field `runs` (list, newest last, at most twenty) holds
recorded results — `output` (1–50000 characters, what a model answered, pasted
by hand), `note` (0–2000), `verdict` (`untested`/`good`/`flawed`), `at` (ISO
timestamp) and `version` (the stable ID of the tested version). The ID follows
that version into history when the prompt changes. The lab asks the user to
make room when all twenty result slots are in use. Results and tags follow the
entry through backup, deletion and Undo. Updating either creates no revision.
Updating results also leaves an open editor's saved-content check valid.

Kind `draft`: shared `NexModuleFormDraft` v1 envelope. `entry:<creation-key>:new` / `entry:<id>`
checkpoint editors separately for prompts, blocks, each starter and each duplicate source; `fill:<entry-id>` checkpoints unfinished values independently of the
saved prompt. Copying successfully clears that checkpoint for the next visit.
Baseline fingerprints reject stale checkpoints. Back waits for
writes; saved input is cleared only after successful final save. Failed reads
block editing and offer Retry. Drafts travel through existing local backups.

## 3. Decisions

- `{{name}}` / `{{موضوع}}` are variables; JSON `{}`, Markdown links and checkboxes
  are ordinary text. Up to 24 distinct variables, names up to 40 characters.
  Names are case-sensitive; repeated trimmed names share one value. Values are
  literal, single-pass replacements, never executed or recursively expanded.
- Blank specs: `?` optional, `*` longer text, `#` number, `=default`
  pre-filled, `=[a|b]` one choice, `+=[a|b]` several joined with ", ". Markers
  combine (`{{notes?*}}`). Conflicting specs for one name keep the first and
  are reported in the editor; unreadable specs stay literal and are diagnosed.
  Plain v1 blanks keep the same syntax. Number validation reads Persian and
  Arabic-Indic digits and leaves the original formatting in the filled text.
- Required blanks block Copy. Filled values never rewrite the saved source.
  Clearing values asks explicitly. A copy uses the platform clipboard API only
  from a tap; no automatic transmission or clipboard reading.
- Prompt/block text and notes preserve whitespace; only titles/categories are trimmed.
- Blocks are inserted as copies at the selection/caret, never live references.
- Shared write queue, fresh raw-body optimistic checks, guarded raw Undo and
  bounded history protect against accidental overwrites. A conflicting editor
  offers saving as a new copy, leaving newer data intact. The store has no
  cross-process compare-and-swap; simultaneous independent writers are a limit.
- Find & replace is literal, case-sensitive and direction-blind: no regex, no
  folding, so Persian, English and mixed text behave the same and the match
  count is what it says. Replace one starts at the caret and wraps round;
  Replace all records a single undo step. A later edit to the same text clears
  that snapshot so Undo cannot discard the new writing. The undo stack holds
  whole editor states (text, flags, caret) for structural actions only —
  Replace all, Replace, inserted blocks and blanks, a loaded version — bounded
  at thirty steps; typing never lands on it, so IME composition is never cut.
  Undo restores the caret and keeps the keyboard on the text.
- Tags fold exactly like search text when written, so «Work» and «work» are
  one tag. A tag-only save updates tags, refreshes `updatedAt`, and creates no
  text revision; tags are still content, so the conflict check sees them.
- Library sorts: last change (default, the store's own order), title (folded),
  most used, and last use. Every comparator ends in a unique id so the order is
  stable across frames; ties never flicker.
- The lab records results by hand only. There is no model call, no fetch, no
  telemetry: the output is pasted, the verdict is typed, both stay on the
  device with the prompt. A recorded result names the wording it tested
  (`current` or a snapshot's `at`) and never creates or masks a text version.
  The comparison page reuses the module's one diff implementation — the same
  whole-line comparison the editor's version sheet shows.
- Search folds Persian/Arabic kaf/yeh, Arabic-Indic and Persian digits,
  zero-width joiners, tatweel, harakat, case and whitespace, once per record
  when it is loaded, not per keystroke. All personal fields use NexTextField,
  direction handling and theme tokens. No new dependency.

## 4. Research / inspiration (2026-11-16)

[PromptPad](https://github.com/raminturne/promptpad), reviewed at commit
`d819ab41e0fbd75e53c34d7fab51deabdf6faa5a` (MIT, ©2026 raminturne).
Read README plus renderer's findPlaceholderTokens, block insertion and seedBlocks.
Its library, reusable blocks and quick-fill workflow inspired this independently
written Dart module. No JavaScript, assets, starter text or theme code was copied.
Unlike its broad single-brace/bracket matching, Nex uses explicit double braces
to avoid interpreting ordinary JSON and Markdown as blanks. Desktop floating
windows, Discover/community sharing, chat and media editing are not transplanted.
No unsupported claims about token counts, AI quality or secure encryption.

## 5. Guide / راهنما

**FA:** یک پرامپت تازه بنویس یا از نقطه‌های شروع استفاده کن. جای خالی را با
`{{موضوع}}` مشخص کن. دستورهای تکراری را به‌صورت قطعه نگه دار و در ویرایشگر
درج کن. برای استفاده، پرامپت را باز کن، مقدارها را پر کن، پیش‌نمایش را بخوان و
خروجی را کپی کن. متن اصلی تغییر نمی‌کند. علاقه‌مندی، دسته‌بندی و یادداشت شخصی
برای یافتن موارد مفید است. نسخهٔ قبلی را می‌توان به ویرایشگر آورد؛ فقط ذخیره،
نسخهٔ جاری را عوض می‌کند. حذف تأیید و بازگردانی دارد؛ فرم ناتمام محلی می‌ماند.

**EN:** Create a prompt or choose an editable starter. Mark blanks with `{{topic}}`.
Keep repeated instructions as blocks and insert them into your prompt. Open a
saved prompt, fill its blanks, inspect the live preview, then copy. Your source
stays unchanged. Use favorites, categories and personal notes to find useful
prompts. Load an earlier version into the editor; Save makes it current. Deletion
has confirmation and Undo. Unfinished inputs remain on this device.

## 6. Changelog

FA: کارگاه پرامپت: کتابخانهٔ شخصی، قطعه‌های آماده، جای‌خالی‌های قابل‌پرکردن،
پیش‌نمایش زنده، علاقه‌مندی و نسخه‌های قبلی؛ آفلاین و با حفظ پیش‌نویس.

EN: Prompt studio: a personal prompt library, reusable blocks, quick-fill blanks,
live preview, favorites and earlier versions, with offline drafts.

## 7. Platform requests / rollout

The module is available through the normal rollout.
The current module API has no AI provider/generation interface: AI improvement,
execution and comparison need a separately reviewed consent-aware platform API.
No fake Improve button, network workaround or direct provider access is added.
No media, imports/exports to files, community sharing, OS overlay or encryption
claim. Existing app backups carry records; clipboard output follows OS behavior.
The shared list API reads retained records together; no pagination API is exposed.

## 8. Validation

Pinned **Flutter 3.47.9 / Dart 3.13.7**. Commands from `apps/client`:

```sh
CI=true BOT=true FLUTTER_SUPPRESS_ANALYTICS=true flutter pub get --enforce-lockfile
CI=true BOT=true FLUTTER_SUPPRESS_ANALYTICS=true flutter analyze --no-pub --fatal-infos
CI=true BOT=true FLUTTER_SUPPRESS_ANALYTICS=true flutter test --no-pub test/module_kit_test.dart test/ui_consistency_test.dart test/modules/prompt_studio --reporter expanded
CI=true BOT=true FLUTTER_SUPPRESS_ANALYTICS=true flutter test --no-pub test/module_preview_test.dart test/modules_test.dart test/module_kit_test.dart test/ui_consistency_test.dart test/modules/prompt_studio --reporter expanded
CI=true BOT=true FLUTTER_SUPPRESS_ANALYTICS=true flutter test --no-pub --reporter expanded
CI=true BOT=true FLUTTER_SUPPRESS_ANALYTICS=true flutter test --no-pub test/modules/prompt_studio/studio_review_test.dart --dart-define=NEX_CAPTURE=/tmp/nex-prompt-review
```

The Linux host uses `LD_LIBRARY_PATH=/tmp/nex-prompt-libs`, a local build from
this repository's existing vendored SQLite source; no dependency or binary is
added to the module. Only changed Dart files are formatted.

- Module, Module Kit and UI consistency tests: **103 passed**.
- Render matrix: 24 cases (FA/EN × light/dark × 390×844 normal text or
  320×640 with 2× text/reduced motion × home/editor/workbench).
- Covers literal/single-pass variables, Persian search, malformed data, bounded
  revisions, stale edit/delete/Undo, isolation, failed reads/writes, restored
  drafts, copy-source separation, block selection insertion, version restoration,
  conflict-to-copy recovery, and confirmed deletion Undo.
- Stage 2 (focus mode, find & replace, structural undo, sorting, tags, lab),
  focused run: **81 module tests passed** and the full Module Kit gate
  (**61 passed**, including both-languages words); analyzer on the module
  folder reports no errors or warnings beyond the repository-wide
  `flutter/material.dart` deprecation infos that every module file carries.
- Full client analyzer: **clean**, `--fatal-infos`.
- Full client suite: **3808 passed, 4 existing skips**, all passed.
- Latest focused module/catalog/Modules-page/Module Kit/UI run: **121 passed**,
  including whitespace preservation after IO failure and retry.
- Full client analyzer clean; changed-file formatting, diff and scope checks clean.
- No real Android device, APK build, screen-reader session or performance trace
  was available. Rollout remains Soon pending that review.

Widget renders are synthetic-data previews, not Android device tests.


| Persian dark: library | English light: ready to copy |
| --- | --- |
| ![Library](review/prompt_home_fa_dark.png) | ![Filled preview](review/prompt_fill_en_light.png) |

| Persian dark: workbench | English light: editor |
| --- | --- |
| ![Workbench](review/prompt_fill_fa_dark.png) | ![Editor](review/prompt_editor_en_light.png) |
