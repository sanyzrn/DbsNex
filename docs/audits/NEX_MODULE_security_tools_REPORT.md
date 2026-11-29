# Nex — `security_tools` Deep Module Audit, Creative Upgrade & Patch Delivery — Report

**Deliverables**

1. [NEX_MODULE_security_tools_FIXES.patch](NEX_MODULE_security_tools_FIXES.patch) — standard unified Git patch (18 files, 491 insertions, 63 deletions).
2. This report.

---

## 1. Audited commit and scope

- **Repository:** https://github.com/sanyzrn/DbsNex, branch `main`.
- **Audited commit (exact):** `888322821ca0de440df0cf2a3f2bd34f6d4d9ed9`
  ("Bump the dart-minor-patch group across 2 directories with 4 updates (#532)", 2026-11-28). The patch applies to exactly this commit.
- **Scope audited:** `apps/client/lib/modules/security_tools/` (all 16 Dart files, 2,362 lines, plus `README.md`, `PLATFORM_REQUEST.md`, `WORDLIST_NOTICE.md`, review renders) and `apps/client/test/modules/security_tools/` (7 files), together with every integration point: `module_registry.dart`, `module_rollout.dart`, `module_plans.dart`, the Module Kit contract (`docs/18-module-kit.md`), the design language (`docs/16-design-language.md`), UI-consistency register (`docs/26`), the Module Kit import gate (`test/module_kit_test.dart`), the shared-rules test (`test/module_shared_rules_test.dart`), the glance contract (`test/module_glance_test.dart`), the user-facing changelogs and the bundled guide. Related tests that touch the module from outside (`test/security_screen_test.dart`, `test/vault_security_hardening_test.dart`, `test/tools_for_assistant_test.dart`) were read for hidden coupling.
- **Method:** whole-module read of every file against the kit's rules; each documented invariant in the module README re-checked in code; live research on Iranian user needs (sources below); then implementation, formatting, static analysis, and test runs on the pinned SDK.

## 2. Confirmed bugs and weaknesses

Confirmed after code-level verification (not speculation):

1. **The converter's byte limit misled Persian input (UX/`codec_screen.dart`).** The input's `maxLength: TextConversion.maxBytes` counts **UTF-16 code units**, but the enforced limit is **8,192 UTF-8 bytes** — and every Persian letter is two bytes. A Persian user could legally type 8,192 characters (≈16 KB of bytes), see "Maximum 8192 UTF-8 bytes per input", and only learn the truth from a generic failed-conversion error after pressing Convert. No data was ever lost (validation is fail-closed), but the screen's own limit line could not explain what had happened.
2. **Empty input still offered Convert (`codec_screen.dart`).** With an empty field the button ran and produced an empty "Converted text" panel — a pointless state change, no error, no value.
3. **The quick-view's progress counted checks a service does not offer (`security_glance.dart`, account model).** An account with 3 of 5 checks marked `unavailable` showed a progress ring stuck at e.g. 1/5 forever, while the headline read "Every account is in order" — two controls contradicting each other. Same defect in each account's "x of 5" fact line and the home subtitle's now-parameterized total.
4. **"1 accounts" grammar on the pinned tile (`security_glance.dart`).** The tile's detail and headline used plural-only patterns, so the most common state — exactly one account — read "1 accounts have a step left" / "1 accounts" in English and used Persian plural agreement for one thing. The module already solved this pattern for `confirmedOne`/`findingOne`; the glance lines simply had not been given it.
5. **A fifth of the real Iranian attack surface was missing from the checklist (`account_model.dart`).** The four checks (unique password, MFA, recovery, sessions) do not ask about the recovery number itself — the channel that, in Iran, receives bank OTPs and is the documented dominant account-takeover vector (SIM ownership transfer). This is a product gap confirmed against Iranian sources, not a code defect; see §6.
6. **The incident guide had no case for a stolen number (`incident_screen.dart`).** "I entered a password / shared a code / opened a link" all begin with the *service*; a SIM moved to another person's name needs the *operator* and the *bank* first, and the guide offered no path for it.
7. **The final "official support" step named no route for Iranian readers (`security_strings.dart`).** "Contact your bank through a known official channel" stops exactly where an Iranian victim needs the next concrete step: where online fraud is reported nationally, and the 24-hour line that can freeze a fraudster's destination card in the first minutes.
8. **`summarize` was missing (Module Kit rule 4, `test/module_shared_rules_test.dart`).** `security_tools` sat on the `summaryPending` list; the kit's stated rule is that *upgrading a module is when it leaves the list*. This upgrade therefore had to carry it.

Items examined and **deliberately not changed** (checked, not bugs): the banner-handle overwrite on rapid deletes (the shared banner queue replaces the prior banner and a stale handle is inert — verified in `nex_banner_queue.dart`); `NexSecureWindow` acquire/release pairing in the generator; the link inspector's rejection sampling of percent-escapes and its userinfo/host separation (all re-verified against its tests); the repository's `jsonEncode` compare-and-swap and raw Undo collision guard; `link_math.dart`'s `Uri.decodeComponent(host)` call (host can never contain a stray `%` at that point because the escape check runs first); `dart format` quote-style variance in the glance strings (format does not enforce quotes; normalized in passing only where lines were already being edited).

## 3. Implemented fixes and UX/UI improvements

- **Live, honest byte counter under the converter input.** A line under the field now shows the real UTF-8 size as the person types ("8 of 8192 bytes so far" / «تا اینجا ۸ از ۸۱۹۲ بایت»), in Persian digits on the Persian side. Past the limit the line turns the theme's error colour, states the reason in the field's own words ("Over the 8192-byte limit. Shorten the text to convert it."), and the Convert button steps back (`onPressed: null`) instead of accepting a run that would only fail. The counter is recomputed on typing, on `Use output and reverse` (which writes the field directly, bypassing `onChanged`), and on Clear. Empty input also disables Convert — no more empty "Converted text" panels.
- **Counts that only measure what a service still offers.** New `SecurityAccount.reviewable` (checks whose state is not `unavailable`). The home subtitle's total, the quick view's per-account fact, and the glance progress bar now all use it, so an account that has done everything its services offer reads as complete in every control at once. When *nothing* is reviewable, the glance draws no bar and the fact line reads "Nothing left to review".
- **Singular/plural grammar on the tile.** `glanceOpenOne` / `glanceAccountOne` (EN + FA) with correct agreement: "1 account has a step left", "1 account" / «۱ حساب یک قدم مانده است».
- **Fifth checklist question: the recovery phone and its SIM** (`phone` key). Label "Recovery phone and SIM" / «شمارهٔ بازیابی و سیم‌کارت»; help text points at the SIM being registered in one's own name and the operator's transfer lock. Records: a pure field extension — old records simply have no `phone` answer and read as `unknown`; unknown raw fields and untouched states still survive edits; no migration, nothing rewritten (§5 of the module README updated accordingly).
- **Fourth incident case: "My number lost signal"** — first steps that match the actual event: regain the number through the operator's own official channels (app, service stores, support line, and the verified free "ownership-transfer block" service), then protect bank access at once (call the bank on the number printed on the card, reset the second password), then the shared review-sessions step, then official support. Step numbering re-flows automatically and keeps Persian digits.
- **The official reporting route for Iranian readers** in the final step: online reports to the FATA cyber police (csirc.policefata.ir) and the 096380 cyber emergency line, which can ask a bank to freeze a fraudster's destination card in the first minutes. Both verified (see §6); both stated as *where to report*, never as a promise of investigation or a scam-verification service.
- **Kit compliance:** `SecurityShared.summarize` added (alias-only, `null` for unreadable records, `private: false` — no amounts, no health data), and `security_tools` removed from `summaryPending` in `test/module_shared_rules_test.dart`, exactly as the kit's rule text prescribes.

All copy is hand-written for both languages, in the module's established voice (informal «خودت» Persian, typographic apostrophes in English, «» quotes in Persian), not machine-translated.

## 4. New features and capability notes

- Fifth check, SIM incident case, byte counter, singular tile lines, and `summarize` (above).
- **Nothing added that contradicts the owner's standing decisions:** no password strength rating, no breach-database lookups, no AES/hash work (still a platform request, `PLATFORM_REQUEST.md` untouched), no reputation or redirect checks, no network access, no new dependencies, no reminders or dues (the module keeps no dates — verified `duesPending` is unaffected), no rollout or registry changes, availability unchanged.

## 5. Architectural and performance notes

- **No new abstractions; one new shared file** (`security_shared.dart`, 21 lines) holding `summarize`, matching the parking/lent_borrowed reference shape so a later kit adoption can replace it in one move.
- **Byte counting is O(input) per keystroke on a bounded field** (≤8,192 code units) — microseconds; recomputed only on change/clear/swap, never in `build`.
- **`reviewable` is a getter recomputed on demand per account** (≤5 items, list-filtered like the existing `done` getter beside it — same cost class; no caching to keep the model immutable and honest).
- The incident screen's step list became a `switch` expression — same widget tree, one fewer conditional cascade.
- All state remains page-local and transient; the generator's secure-surface and focus-loss clearing behavior is untouched.

## 6. Iranian-user research findings (verified 2026-11-29, Asia/Tehran)

What the module's audience actually faces, and how it shaped the change:

- **SIM ownership transfer («انتقال مالکیت سیم‌کارت») is the dominant local account-takeover route.** MCI's official blog documents that a transfer requires the original national ID and the SIM's packaging (for the OTP it triggers), and — decisively for this patch — that MCI offers a **free "ممانعت از نقل و انتقال" (ownership-transfer block)** activated from the «همراه من» app, after which only the owner, in person, can transfer. Sources: mci.ir/blog/post/unauthorized-transfer-of-simcard and mci.ir/blog/post/transferring-sim-ownership. This grounded both the fifth check's help text (worded operator-neutrally) and the SIM case's first step.
- **Bank OTPs arrive by SMS on that number.** IBENA reported FATA ordering mobile apps to restrict second-password use after a number's ownership changed — i.e., the authorities themselves treat the number as the bank credential's carrier. A Zoomit security piece and iranicard's SIM-swap guidance give the same practical sequence (operator first, bank immediately). Source: ibena.ir/news/91285, zoomit.ir/security/442549-sim-card-ownership-security, iranicard.ir/blog/crypto/sim-card-swapping-attack.
- **Where Iranians report online fraud (verified):** the FATA cyber police portal is policefata.ir (its services menu lists «ثبت گزارش مردمی» and the 096380 «مرکز فوریت‌های سایبری»), the online report portal is **csirc.policefata.ir**, and the 24-hour emergency line **096380** can ask banks to freeze the destination card in the first minutes — per policefata.ir and zoomit.ir/tech-iran/404620-cyberpolice-submitting-complaint (updated 1405/07). Both the number and the portal were cross-checked against the official portal's own navigation before being written into any string.
- **Smishing is the everyday form of the problem** (fake «ثنا» judicial SMS, delivery-fee and lottery lures — policefata.ir's own warnings) — consistent with the module's existing link inspector; no behaviour change needed there beyond what a conservative textual inspector already does.
- **Localization depth kept honest:** the EFF Long Wordlist remains English-only by design (no reviewed Persian dicelist exists; inventing one would *reduce* real entropy), and the checklist/wording follows the app's Persian voice rather than translated-English phrasing. All new user-facing numbers render in Persian digits via the existing `nexDigits` path automatically.

## 7. Tests performed and actual results

Environment: pinned Flutter 3.47.9 / Dart 3.13.7 (matching `.fvmrc` exactly), Linux, system SQLite, commands from `apps/client` with `CI=true BOT=true FLUTTER_SUPPRESS_ANALYTICS=true`. **Everything below was actually executed in this session; nothing is claimed from CI logs or assumption.**

**Baseline (clean tree at the audited commit):** `flutter analyze` clean; `test/modules/security_tools` + kit + shared-rules + glance batch: 203 passed — the tree was green before any change.

**After the change (working tree):**

| Check | Command | Result |
| --- | --- | --- |
| Format | `dart format --output=none --set-exit-if-changed` on every touched module/test file | zero changes remaining |
| Analysis | `flutter analyze --no-pub --fatal-infos` | **No issues found** |
| Module suite | `flutter test --no-pub test/modules/security_tools` | **90 passed, 0 failed** |
| Kit contracts | module_kit + module_preview + modules_test + module_shared_rules + module_glance + module suite | **231 passed, 0 failed** |
| Content contracts | version_test + whats_new_test + app_guide_test (changelogs identical, guide parses) | **16 passed, 0 failed** |
| Full client suite | `flutter test --no-pub` over **every** `*_test.dart` under `test/` (the set CI's plain `flutter test` runs), executed in ten foreground chunks on a two-core runner (the sandbox's per-call limit) | **5,091 passed, 7 skipped, 0 failed** (skips are the budget-tagged performance files' default skip, matching CI's plain run) |

**Independent verification of the patch itself (the deliverable, not the working tree):** applied to a fresh clone of the audited commit — `git apply --check` clean; `git apply` succeeds; `git apply --reverse --check` clean; the resulting module tree is byte-identical to the audited working tree; then `flutter analyze --fatal-infos` → **no issues**, and the 231-test kit/module batch → **all passed** on that patched clone.

New/extended regression coverage: the fifth check on old and new records; `reviewable` and glance arithmetic incl. the all-`unavailable` and zero-progress boundaries; `summarize` (valid, unreadable, blank label); the SIM case's steps and the presence of the reporting route; the live byte counter (8 bytes for «سلام», over-limit button disabled, no output, no exception); the phone check saved as a fifth self-reported state; plus the existing 48 FA/EN × light/dark × 2×-text layout renders now covering the new chip and fifth panel.

**Not run (and honestly not claimed):** Android device/APK build, TalkBack session, performance traces (`--tags budget` runs), the merge-conformance and live-sync CI jobs.

## 8. Patch application instructions

```bash
git clone https://github.com/sanyzrn/DbsNex.git
cd DbsNex
git checkout 888322821ca0de440df0cf2a3f2bd34f6d4d9ed9   # the audited main commit
git apply --check path/to/NEX_MODULE_security_tools_FIXES.patch   # optional dry run
git apply path/to/NEX_MODULE_security_tools_FIXES.patch
```

Then, from `apps/client` (pinned SDK per `.fvmrc`):

```bash
CI=true BOT=true FLUTTER_SUPPRESS_ANALYTICS=true flutter pub get
CI=true BOT=true FLUTTER_SUPPRESS_ANALYTICS=true flutter analyze --no-pub --fatal-infos
CI=true BOT=true FLUTTER_SUPPRESS_ANALYTICS=true flutter test --no-pub
```

Expect: analyzer clean; the `security_tools` folder at 90 tests; the full suite green with the pre-existing budget-tagged skips. The patch contains **no dependency, lockfile, registry, rollout or version changes** — `pubspec.lock` is untouched by it.

## 9. Remaining limitations, risks and unverified areas

- **The fifth check surfaces as "not reviewed" on existing records.** Intended (it is a genuinely new question), but a release note should say so; that is why the changelog entries lead with it.
- **The reporting route is stated, not deep-linked.** No network access exists by design; the person types or searches the portal themselves. FATA page availability/URLs are outside the app's control; verified 2026-11-29.
- **Operator wording stays generic.** The transfer-lock service is real at MCI; other operators' equivalents were not individually verified, so the string says "if it offers one" rather than naming carriers.
- **The byte counter shows size but cannot block typing** past 8,192 bytes — the platform's `maxLength` counts code units, and only the platform could change that (a candidate note for the module's Platform requests; not added to that file to keep the patch reviewable).
- **SIM case is guidance, not detection.** The module cannot know why a number lost signal; it never claims to.
- **Unverified:** on-device behaviour (TalkBack, Android screenshots/recents for the generator), the budget-tagged performance runs, and the repo's other CI jobs (builds, merge conformance, live sync). None were run here.
- **Full-suite chunking:** the whole suite was run in ten sequential foreground invocations because this sandbox kills background processes and caps each call at ~10 minutes; coverage is identical to one `flutter test` run, but it was not a single invocation.
- **Local pub resolution note:** during development the sandbox's `flutter pub get` resolved transitive `test`/`test_api`/`test_core` slightly below the committed lock (1.31.1/0.7.12/0.6.18 vs 1.32.0/0.7.14/0.6.20). The lockfile itself is **not** modified by the patch; tests therefore ran against a marginally older `test` runner than CI will use.

## 10. Independent quality-gate reassessment

Re-read cold, as a reviewer who did not write it:

- **Correctness** — every behaviour change is covered by a test that failed or did not exist before it; all strict codecs, RNG fail-closed, link rejection and draft/conflict/undo invariants are untouched and re-verified. The one arithmetic change (`reviewable`) is tested at all four boundaries (0, mixed, done-only, all-unavailable).
- **Completeness** — all nine report sections present; changelogs (EN root + bundled, FA) and guide updated per repo policy, with the bundled changelog byte-identical to root (asserted by the passing `version_test`); module README rewritten where its contract changed (schema, decisions, research, guide, changelog, verification).
- **Maintainability** — no new abstraction; comments explain *why* in the codebase's own voice; the singular/plural and counting patterns reuse the module's existing conventions.
- **Compatibility** — record schema extended additively; old records open as `unknown` and are never rewritten; unknown fields and states still survive; no dependency, rollout or platform change; patch applies and reverses cleanly on the exact audited SHA.
- **Visual consistency** — only kit widgets (`NexPanel`, `NexAdaptiveSegments`, `Text`, `ChoiceChip` in an existing `Wrap`); spacing/radius tokens only; the 48 render tests (FA/EN, light/dark, 390×844 and 320×640, 2× text, reduced motion) all pass with the new chip and fifth panel.
- **Regression risk** — assessed as low and confined: the only string-signature changes beyond additions are `progress` (now parameterized; all call sites updated) and `contactBody` (extended); both verified by the suite. The residual risk is product-level (the new check changes what a "complete" checklist shows), documented above and in the changelog.

**Verdict: the patch is complete, verified and safe to apply to the audited commit.**

---

## Integration review

The original audit was performed on `888322821ca0de440df0cf2a3f2bd34f6d4d9ed9`. Integration starts from `58e7bf4f4f30414a8a992699513a5dfc7003e2b1`; the intervening changes affect CI and Gradle only. All original patch preimage blob prefixes and hunk contexts/counts were verified against this baseline. The Persian bundled changelog was synchronized as well. Account summaries are explicitly private and reject non-account records. Checklist completion no longer implies account safety; incident instructions avoid promising a specific outcome or delaying bank contact, and the converter action guards empty and oversized inputs internally. Tests were updated for these decisions. The original test results above are the submitting agent's results, not a rerun on this branch. Flutter/Dart and direct Git transport are unavailable in the integration environment; CI must validate the integrated changes.
