# Search, paging and transitions on the performance branch

The comparison starts at `90a656b2`, after the [first audit and fixes](timeline-frame-pacing.md).
The candidate app is `c527bdbc`. Commit `07e55e40` adds a host tool for making phone test data.
Flutter 3.47.9 and Dart 3.13.7 ran on Linux x64 with two CPUs. **No physical device was attached.**
Host timings measure elapsed work in a debug test VM. They cannot establish display FPS,
GPU cost, thermal stability or time to the first presented phone frame.

## Measurements

| Workload | Baseline | Candidate |
| --- | ---: | ---: |
| 5,000 notes, version upgrade, keyword search | 1,386 ms | 106 ms |
| 5,000 notes, healthy search, median of three opens | 35.8 ms | 44.0 ms |
| Same healthy search, simultaneous save, median | 37.4 ms | 2.61 ms |
| 20,000 notes, version upgrade, keyword search | 6,449 ms | 333 ms |
| Same 20,000-note search, simultaneous save | 6,450 ms | 5.46 ms |
| 20,000 notes, healthy search, median of three opens | 145 ms | 141 ms |
| Same healthy search, simultaneous save, median | 147 ms | 2.84 ms |
| 20,000 notes, entire index missing, keyword search | 6,067 ms | 2,367 ms |
| Same missing index, simultaneous save | 6,068 ms | 24 ms |
| Existing elements rebuilt during 22 page arrivals | 17,050 | 4,642 |
| Steady-scroll rebuilds outside the sticky date | 0 | 0 |
| Cupertino transition widget builds, three round trips | 108 | 9 |
| All widget builds in the same page test | 1,620 | 1,356 |
| Blur paint widgets, two opens and closes with Landscape and depth | 50 | 2 |
| Backdrop captures during those two opens | 2 | 2 |

The worker tests run one upgrade and one total-loss case per size. They seed text of
varying lengths, including large bodies, and tags with a fixed random seed. After the Home
requests, they submit the query and save together. One matching title had stale text
and the other had no posting. Both hits were required. A separate 50,000-note repository
test measured p95 keyword 36 ms, semantic 20 ms and fused 68 ms over 40 queries.
It excludes provider latency.

The separate reader has a cost on short queries. The healthy 5,000-note search
took about 8 ms longer in this small sample. On healthy 20,000-note opens the
median time from worker readiness through all Home requests was 124 vs 112 ms.
On the single upgrade open it was 143 vs 158 ms. These timings exclude platform
setup and rendering. First-frame latency still needs the phone test below.

The 5,000-note scroll test dragged 80 logical pixels per step for 1,500 steps, reaching
1,300 loaded notes, with checklists, tagged notes and long bilingual Markdown. The
median page step went from 62 to 33 ms. The early baseline timing used a strong set of
elements. The final probe uses weak keys to avoid keeping disposed elements alive.
A repeat of the baseline with weak keys confirmed the same 17,050 rebuilds. The
steady p99 varied from 33 ms in the early baseline to 37 ms in the candidate run.
No sustained frame-time gain is established. The shorter heavy-content test had one
173 ms outlier in a combined run. Its separate CI invocation passed at 42 ms p99
against the existing 45 ms limit. No limits were loosened.

## What changed and what remains

- **Search.** A queued keyword request used to hold up the next write while repair
  regenerated every posting. Compare folded text and membership, rewrite only stale
  rows and release the writer between batches. Filter-only requests skip repair.
  Typed searches run serially on separate read-only WAL snapshots. After 48 actual
  repairs a query can rank the complete canonical library using a temporary contentless
  FTS5 index with identical tokenization and BM25 statistics. The scan records literal
  substring matches separately. It includes attachment text. On a small repair, a
  typed search waits for validation. On full loss it still pays for a full scan.
  Temporary SQLite pages are limited to 32 MiB, excluding engine and Dart working
  memory. If the temporary query fails, search waits for the durable index.
  The semantic pass also waits for repair. Repeated typing during total loss can
  queue further scans. A second connection's commits invalidate the keyword cache.
- **Home.** Independent platform and directory requests overlap before opening the
  library. The silent-share, lock, restore and notification gates remain in place.
  Paging reuses stable headers, updates the tip and rows, and extends only verified
  identical date runs. Tag controls listen for changes to their inputs. Pin and
  filter preparation stays at the screen level so it can animate the surrounding grid.
- **Navigation.** Flutter supplies a new focus and gesture wrapper on every route
  tick. Forward it to the content inside stable transition widgets. The page and
  dialog animations still use the same curves, shield and swipe behavior.
- **Landscape and blur.** Home and preview use independent handles on six shared
  decoded images. Memory pressure releases the baked relief. Blur opacity follows
  the existing animation directly at paint time. Opaque sheets can clip hidden
  source pixels with blur alone. No resolution, timing, effects or detail were
  reduced. Across six scene combinations, blur still required a capture per open.
  Total all-on builds stayed at 1,274. These measurements do not show a GPU speedup.
  A separate software readback of idle, 18 opening and 14 closing frames at
  412 × 880 matched byte for byte. Coverage is limited to one detail flow.

## Verification

- Static analysis with fatal infos passed for the client and the data and UI packages.
- The data suite passed 526 tests, with 22 skipped. All four separate 50,000-note
  retrieval budgets and 532 shared UI tests passed.
- The 64 search and worker tests passed. A comparison against an intact index
  checked exact order, the existing 200-result cap, prefixes, multiple terms,
  literal fragments, Persian spelling, checklist and attachment text, and filters.
- The timeline run first caught seven grid notification failures. Preparing pin
  animations during the parent build fixed them. Reruns of all affected files
  passed, including grid, viewport, filter reversal, Persian alignment and folders.
  Separate desktop and filter tests passed.
- The 342 selected navigation, detail, settings, visual, motion and related tests
  passed. The shared-image lifetime test and seven scene/navigation probes passed.
  Test groups overlap. Client verification covered selected suites.

## Reproduce the host comparison

Use two checkouts at the app revisions above. Copy only the candidate's four
performance test files named below into the baseline. Run the same pinned SDK
and one benchmark at a time on an otherwise idle host. The baseline intentionally
exceeds the new work-count assertions. Compare its printed counts before the assertion.

```sh
cd apps/client
flutter pub get
for name in home_worker_profile long_mixed_scroll scene_layers navigation_work
do
  flutter test --no-pub -j1 -r expanded --tags budget --run-skipped "test/performance/${name}_test.dart"
done
flutter test --tags budget --run-skipped test/performance/timeline_budget_test.dart
flutter test --tags budget --run-skipped test/performance/content_budget_test.dart
cd ../../packages/data
dart pub get
dart test --tags budget --run-skipped test/retrieval_budget_test.dart
```

## Android comparison files

Both standard ARM64 profile APKs passed archive, signing and bundled SQLite
checks. They have the same signing certificate, package and version (2.14.4,
214040000), and distinct compiled app libraries. The three synthetic backups
passed a host restore and search check. Installation on hardware remains untested.

| Supplied file | SHA-256 |
| --- | --- |
| `DbsNex-90a656b2-standard-arm64-profile.apk` | `bb9a24dfc172cd880c07911d497f555ee2f24fb88e3a703c2d32e707fdedaa05` |
| `DbsNex-c527bdbc-standard-arm64-profile.apk` | `5a0106c6c7c3ee350eee0e2dcb7710703a6c77b94d896335982fb6bf26750844` |
| `DbsNex-profile-fixtures.zip` | `ac2b150c0a2041807cd95350caab9724b862e3eaf005830a62acaadf59716fb3` |

## Phone protocol

Use a **disposable Android 12+ ARM64 device**. Both APKs use `com.sanyzrn.nex`.
Keep personal installations off the entire device, including other profiles. Restoring a fixture
replaces that installation's library. Use only synthetic data and keep sync off.
Allow several GB for restore staging and safety copies. After testing, remove the
test profile and its backups.

1. For a fresh build, run `flutter pub get` then
   `flutter build apk --profile --flavor standard --target-platform android-arm64`
   in each checkout's `apps/client` with the same SDK and signing key. Keep the two
   APKs separate. For fixtures, unzip the supplied archive or run
   `dart run tool/frame_pacing_fixtures.dart /tmp/nex-phone` from the candidate
   branch's `packages/data` after `dart pub get`. Use a new output directory.
2. Run `adb devices`, pick one serial with `export ANDROID_SERIAL=...`, then
   `adb install -r DbsNex-90a656b2-standard-arm64-profile.apk`.
   Push the extracted files with `adb push healthy.nexbak upgrade.nexbak empty-index.nexbak /sdcard/Download/`.
   Finish onboarding. In Settings open **Backup & restore → Restore or import from a file**
   and select **healthy.nexbak**. Use the same files on both builds. They contain
   identical 20,000-note timelines with checklists, tags and long bilingual Markdown.
   The worker microbenchmark above uses a separate random text distribution.
3. Record device, OS, rendering backend, battery, thermal state, orientation, font
   scale and active display mode. Use normal contrast and animation settings,
   fixed brightness, Battery Saver off, and the same theme, density and list/grid
   layout. Start at 60 Hz and repeat at the highest supported mode. Confirm the
   actual refresh rate during animation. Cool to the same starting temperature
   between blocks. Alternate baseline, candidate, candidate, baseline using
   `adb install -r` with the corresponding APK. Restore the same fixture before
   each block. Exclude onboarding and the first version intro.
4. For ten process-cold starts per build and display mode, run the following
   commands one trial at a time after the library has settled. Record Android
   TotalTime and separately measure launch to first readable, interactive Home
   using a high-speed external camera or synchronized system trace. Keep the
   one-time intro in a separate fresh-install series.

   ```sh
   pkg=com.sanyzrn.nex
   adb shell am force-stop "$pkg"
   adb shell am start -W -a android.intent.action.MAIN -c android.intent.category.LAUNCHER -p "$pkg"
   adb shell dumpsys meminfo "$pkg"
   adb shell dumpsys thermalservice
   ```

5. For search, restore **upgrade.nexbak** and paste `tailneedle` immediately
   on returning to Home. Repeat with **empty-index.nexbak** and **healthy.nexbak**.
   Restore anew for every trial. Measure from final input to both results
   (`tailneedle 19998` and `tailneedle 19999`). In separate trials leave search
   immediately, save a unique nonmatching text note, time submit to visible receipt,
   and reopen it after a process restart. Repeat ten times. Record input delay
   from Home appearance. If repair already finished, label the trial warm.
   The worker test forces simultaneous requests independently of human timing.
6. On Home scroll to the top. In **Settings → About**, open the app details
   and tap the **Made by** credit five times with gaps under two seconds.
   In **Developer Lab**, run **Measure lag** three times each with Landscape
   off and on. Leave the app foregrounded and untouched until the report appears.
   Save each report. The lab tests all four depth/blur combinations, warms up
   once and measures four open/close pairs per combination. Run **Measure scrolling**
   and **Measure page transitions** three times each. These compare Landscape
   off and on over matched distances and visits to Settings, Library and Plan.
7. For sustained work, use the healthy library. Perform five minutes of steady
   vertical swipes, reversing direction every minute. Use the same gesture script
   in both builds. For example, on a 1080 × 2340 screen use
   `adb shell input swipe 540 1755 540 585 450` every 600 ms, swapping the
   y coordinates on reversal. Repeat for list and grid with all three effects
   enabled, then with each effect disabled individually. Also do 20 detail and
   panel open/close cycles, five cancelled drags and five fast reopenings.
   Repeat the visual check in RTL. Check focus, selection, clipping at rounded
   edges, sky continuity, pin positions and content on return. Include a second
   run with local test photos and audio for decode and playback paths.

### Presentation and resource checks

For each action record a trace using Android Studio System Trace or the following
Perfetto configuration from a second terminal. Start the action five seconds into
the trace. For sustained scrolling, sample minutes one and five separately.
Use unique output names for each build, display mode and action.

```sh
adb shell perfetto --txt -c - -o /data/misc/perfetto-traces/nex.pftrace <<'TRACE'
buffers { size_kb: 65536 fill_policy: RING_BUFFER }
duration_ms: 65000
data_sources { config { name: "android.surfaceflinger.frametimeline" } }
data_sources { config {
  name: "linux.ftrace"
  ftrace_config {
    ftrace_events: "sched/sched_switch"
    ftrace_events: "power/cpu_frequency"
    atrace_categories: "gfx"
    atrace_categories: "view"
    atrace_apps: "com.sanyzrn.nex"
  }
} }
TRACE
adb pull /data/misc/perfetto-traces/nex.pftrace .
```

In Perfetto select the Flutter surface for this app. Compare actual and expected
FrameTimeline presentation timestamps during active motion, excluding idle gaps.
Report presented intervals, late frames and longest consecutive misses. Check for
dropped trace packets and shorten traces if necessary. If the device lacks surface
data, report presentation as unknown. Collect UI and raster times separately
from Developer Lab or a profile DevTools trace. Include the first two frames,
median, p95 and p99 and the share exceeding 1000 / active Hz (16.67, 11.11 or
8.33 ms at 60, 90 or 120 Hz). Record PSS, native heap and graphics memory at
rest, after one and five minutes, and 30 seconds after returning Home. Compare
thermal status alongside each sample. Flag regressions in capture, missing results,
visible differences or retained memory before considering a merge.
