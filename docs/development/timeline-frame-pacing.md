# Home latency and frame pacing

See the [follow-up comparison and phone procedure](timeline-profile-comparison.md) for the next round of search, scrolling and transition work.

The baseline is `510d13b2` on main. The three supplied audits used `ffe8ff8b`.
I repeated the measurements on the newer revision with Flutter 3.47.9 and
Dart 3.13.7 on Linux x64, two CPUs, debug JIT. The timings below are host
measurements. They cannot establish a phone's launch time, GPU frame time or
sustained refresh rate.

## Where the time went

Previous changes covered Android display selection and scroll work
(`2a24de89`), route setup and the extra Hero frame (`790e15cd`), detail
construction and blur reuse (`c90705e6`, `85bf63af`), and the native
Damavand frame (`903aad06`). I kept those changes. The remaining stalls
appeared at different points in the flow.

- **Library open.** The worker announced readiness, then finished an entire
  search repair before registering its request listener. Yielding between
  transactions did nothing for queued Home reads. Home and captures can now
  run between committed batches. Repair seeks by SQLite row ID and
  rebuilds 48 rows per transaction. Full-text readers, backup, archive operations and shutdown
  wait for completion. There is still a serial queue, so a search submitted
  during an upgrade can delay subsequent requests.
- **App startup.** The full historical time-zone database is prepared on
  another isolate while services open. Notification setup overlaps independent
  startup work. The app still waits for the launch notification before Home,
  preserves the lock and share ordering, and skips this work for silent shares.
- **Screen changes.** Idle note markers subscribed to route ticker changes.
  They now subscribe when a marker actually changes. Swipe controllers and
  their listeners are created on the first sideways movement toward an enabled
  action. A search result tap depends on focus and keyboard visibility.
  Intermediate keyboard heights no longer rebuild the timeline for that check.
- **Repeated reads.** SQLite was scanning live notes to count pins and sorting
  a large candidate set to suggest a thread. The queries now use existing
  expression and creation-time indexes and fetch only relevant memberships.
  The brief uses a new recency index and deduplicates row IDs before loading
  bodies. The index adds a one-time creation cost and ongoing write and storage
  costs. Shelf counts and Home tag counts reuse one snapshot each. Writes,
  external commits, clock reversal, scheduled arrivals and archive returns
  invalidate them. Transactions bypass the cache.
- **Summaries.** Formatting stopped too late, after building every urgent
  line. It now stops at the existing output budget and selects disclosure IDs
  with the text. Factual reports reuse classification and skip subject grouping.
  The nudge input hash runs off the UI isolate with the same serialized fields.

## Measurements

### Production database worker

The opt-in test seeds a mix of short notes, paragraphs and long documents,
then opens the same file eight times. The first open lacks the search-text version
marker and forces a complete rebuild. The next seven opens have a current index.
After the worker signals readiness, the test reads 200 notes and folders,
then tag and shelf counts, untagged status and commitments. It times a
keyword search separately. The upgrade rows are single samples. The healthy
rows show medians of seven reopens. Small differences are within run-to-run variation.

| Notes | Index | Home on main | Home on branch | Next search on main | Next search on branch |
| ---: | --- | ---: | ---: | ---: | ---: |
| 5,000 | upgrade | 1,828.56 ms | 72.94 ms | 32.76 ms | 1,358.48 ms |
| 5,000 | healthy | 30.84 ms | 33.06 ms | 31.21 ms | 33.95 ms |
| 20,000 | upgrade | 7,902.39 ms | 266.96 ms | 133.33 ms | 7,383.18 ms |
| 20,000 | healthy | 118.84 ms | 114.59 ms | 138.69 ms | 140.50 ms |

Home no longer waits for all the indexing work during an upgrade. At
20,000 notes the page and folder pair alone went from 7,848 ms to 125 ms.
A search made immediately afterward still pays for the remaining repair.
Healthy reopens are broadly similar. At 5,000 notes the median Home group
was about 2 ms slower. There is no evidence here of a comparable speedup
for ordinary launches. The seed already has the recency index, so these
figures exclude its one-time creation on an existing installation.

### Isolated costs

| Work | Main | Branch | Sample |
| --- | ---: | ---: | --- |
| Settings push, final two frames | 429 | 78 | Element rebuilds |
| Settings pop | 1,002 | 651 | Element rebuilds |
| Thread suggestion | 62.52 ms | 10.13 ms | 15 calls |
| Count five pins | 3.49 ms | 0.01 ms | 15 calls |
| Brief candidates, 200 returned | 10.53 ms | 1.41 ms | 9 calls |
| Brief candidates, all 20,000 recent | 306.84 ms | 234.65 ms | 9 calls |
| Repeated Home shelf counts | 47.75 ms | 0.08 ms | 30 worker requests |
| Repeated Home tag counts | 3.28 ms | 0.07 ms | 30 worker requests |
| Recap text, 2,000 dated notes | 84.79 ms | 3.12 ms | 11 calls |
| Brief facts, same input | 8.76 ms | 2.10 ms | 11 calls |

The database rows above use 20,000 notes. Times are medians. Query plans
confirmed the index changes. The 200-result fixture gives all notes the same
old update time. Repeated counts measure an unchanged library. The first
shelf read after a write still took about 44 ms in the worker probe.
The recap fixture used about 1,260 characters per note. The output length
and hash agreed across revisions.

The Settings probe used 40 notes at 1080 × 2340 logical pixels, 39 mounted
cards and a second navigation cycle with 8 ms steps. Removing idle marker
dependencies eliminated 351 rebuilds. The simulated viewport intentionally
magnifies per-card work.

### Visual and functional checks

The detail probe sampled a 412 × 880 scene with 30 notes and a target note.
All 33 software-rendered frames matched main byte for byte, including
idle, 18 opening steps and 14 closing steps. The 16 observed opacity layers
had alpha 255. Counting these layers alone does not demonstrate 16 offscreen
compositing passes. No changes were made
to blur, depth, resolution, refresh-rate policy, semantics or motion duration.

Static analysis with fatal infos passed in core, data, UI and the client.
The ordinary suites passed 414 core, 523 data (22 skipped) and 532 UI
tests. The targeted client run passed 753 tests, including the visual
goldens. Focused reruns passed 344 tests after the gesture and focus changes
and 136 after the database changes. These runs overlap. The entire client
suite was not run.

All eight timeline and mixed-content budget checks passed. Both scroll
tests recorded zero unnecessary card rebuilds during steady travel.
In the debug test VM, p90/p99 scroll steps were 17/32 ms for the 5,000-note
fixture and 22/39 ms for mixed content. These include test harness work.

The standard Android debug APK built successfully. The repository's
SQLite packaging check verified ARM64, ARMv7 and x86-64. The build warned
that some existing plugins will require migration to built-in Kotlin in
a future Flutter release.

## Reproduce

From `apps/client`, run the same worker test on both revisions by copying
the branch's test file into the baseline checkout. Run one suite at a time.

```sh
flutter test --no-pub -j 1 -r expanded --tags budget --run-skipped test/performance/home_worker_profile_test.dart
flutter test --no-pub -j 1 -r expanded --tags budget --run-skipped test/performance/timeline_budget_test.dart test/performance/content_budget_test.dart
flutter test --no-pub test/db_worker_spawn_test.dart test/timeline_rebuild_test.dart test/reminders_logic_test.dart test/goldens
```

For device verification, compare profile builds on the same Android phone
at fixed refresh settings, first with a healthy library and then with a copy
requiring an index upgrade. Record time to first usable Home separately
from first search. Trace the UI and raster threads during sustained scroll,
note open and close, Settings return and keyboard animation. Compare missed
frames and p95/p99 against the device's active frame interval, including
Damavand, glass and TalkBack. No Android device was attached for this run.
