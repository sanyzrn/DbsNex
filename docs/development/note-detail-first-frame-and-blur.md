# Note detail opening first frame & cached depth blur (post-2.14.0)

Baseline commit `4188b5c7` (`main`, v2.14.0), Flutter 3.47.9 (Dart 3.13.7).
Measurements below were taken in the Flutter test harness at `1080 × 2340`
(`2.75x` DPR, Persian locale, immediate content display, no deferred loading).
GPU rasterization and Android Release 120 Hz timings require a device run; the
software test rasterizer and UI build/layout/paint/semantics timings below
isolate the exact work removed on both the UI and raster paths.

## 1. Opening first frame (depth OFF, blur OFF, Damavand OFF)

### Exact root causes found via profiling

1. **Heavy Material `RawChip` (`ActionChip` / `InputChip`) + `LayoutBuilder` deferral**:
   - `_EmptyDetailActions` mounted 3 `ActionChip`s (`Caption`, `Tag`, `Attach`)
     inside an unconditional `LayoutBuilder`, and `TagChip` mounted `InputChip`.
   - Every `RawChip` creates 4 `AnimationController`s, 4 `CurvedAnimation`s, a
     `WidgetStatesController`, `Material` / `RenderPhysicalShape`, `InkWell`,
     and `Tooltip` (~35 widgets per chip). Mounting 3 `ActionChip`s added
     `+15.7 ms` and `+94` widgets; adding 3 `TagChip`s added `+28.7 ms` and
     `+98` widgets, and `LayoutBuilder` deferred inflation into `flushLayout()`.
   - **Fix**: Introduced lightweight M3 `NexChip` (`packages/ui/lib/widgets/nex_chip.dart`)
     with zero eager `AnimationController`s and zero `RenderPhysicalShape`,
     used by `TagChip` and `NoteDetailSheet` action/thread/suggestion chips.
     Skipped `LayoutBuilder` in `_EmptyDetailActions` on standard phone widths
     (`>= 320 dp`) and in `_ActionRow` when `!largeText || actions.length <= 2`.

2. **Home `RepaintBoundary` still repainted and relaid out on Frame 1 and Frame 2**:
   - Flutter's `AppBar.build()` calls `ModalRoute.of(context)`. Rebuilds inside
     `NexAppBar` (and `LayoutBuilder`s inside `_homeTitle` and `NexSearchPill`)
     marked `_ScaffoldLayout` dirty and invalidated Home's `NexNoteDepthSurface`
     `RepaintBoundary` (`asymDelta = 1`) on Frame 1.
   - `NexHomeTip` called `ModalRoute.isCurrentOf(context)` inside Home's
     `CustomScrollView`, rebuilding on every sheet open/close and re-running
     `NexTipSchedule.pick`.
   - Every `SwipeableNoteCard` wrapped its card in a `LayoutBuilder` (each owning
     a `BuildScope`). When the modal shifted focus on Frame 2, `Focus`
     notifications inside cards called `_LayoutBuilderElement._scheduleRebuild`
     -> `scheduleLayoutCallback`, marking Home's entire `RenderViewport` dirty
     for layout and repainting Home again on Frame 2 (`42` `markNeedsPaint` calls).
   - **Fix**: Made `NexAppBar` a tight-sized `RepaintBoundary` (both repaint
     and relayout boundary), removed `LayoutBuilder` from phone `_homeTitle`
     and `SwipeableNoteCard` (reading card width lazily from its `RenderBox`
     during gestures), and migrated `NexHomeTip` to `NexRouteProbe` +
     `nexRouteObserver` (`RouteAware`).

3. **Eager animation controllers, `Theme.copyWith` clone, and spurious Frame-2 highlight repaint**:
   - `NexTappable` mounted `AnimatedScale` (`AnimationController` on mount), and
     `_AiToolChip` mounted `AnimatedContainer` (`AnimationController` on mount)
     plus unused `Stack` / `IconTheme.merge`.
   - `_noteTextCard` cloned the entire `ThemeData` via `Theme(data: theme.copyWith(...))`
     just to bump `bodyLarge` by `+1 pt`.
   - `NexSelectionHighlight` forwarded `SelectionArea`'s post-mount empty-to-empty
     `SelectionGeometry` notification directly to `_HighlightPainter`, forcing
     a full-body repaint on Frame 2.
   - `NexSheetHandle` wrapped a redundant `Material`, `NoteDetailSheet` nested a
     duplicate `NexDismissOnOverscroll`, `_againFor` re-ran `_aiTools`, and
     `configFor` allocated `const AiProviderConfig().toMap()` on every read.
   - **Fix**: Replaced `AnimatedScale` in `NexTappable` with lazy `NexPress`,
     simplified `_AiToolChip`, passed `fontSizeDelta: 1` directly to `FoldedNote`,
     filtered empty-to-empty selection notifications in `NexSelectionHighlight`,
     deduplicated `Material` / `NexDismissOnOverscroll`, hoisted `_aiTools`
     lookups, and used a constant key list in `configFor`.

### Before vs After (Opening Frame 1 & Frame 2, depth=OFF, blur=OFF, Damavand=OFF)

| Scenario (`1080 × 2340 @ 2.75x`, Persian) | Before F1 | After F1 | F1 Delta | Before Layout | After Layout | Before F2 | After F2 | Widgets |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Plain text (AI ON) | 45.5 ms | 28.0 ms | -38.5% | 23.4 ms | 4.9 ms (-79%) | 13.0 ms | 5.5 ms (-58%) | 405 -> 345 |
| 3 tags (AI ON) | 74.2 ms | 26.3 ms | -64.6% | 18.9 ms | 3.9 ms (-79%) | 16.7 ms | 4.1 ms (-75%) | 503 -> 352 |
| With AI summary | 41.3 ms | 30.5 ms | -26.2% | 20.0 ms | 8.1 ms (-60%) | 8.3 ms | 5.0 ms (-40%) | 535 -> 471 |
| Plain text (AI OFF) | 25.4 ms | 18.5 ms | -27.1% | 11.2 ms | 2.5 ms (-78%) | 5.4 ms | 3.7 ms (-31%) | 405 -> 345 |
| Home `RepaintBoundary` repaints (F1 / F2) | 1 / 1 | 0 / 0 | -100% | — | — | 42 paint calls | 4 paint calls (-90%) | — |
| Home `RenderViewport` / `_ScaffoldLayout` relayouts | Yes / Yes | 0 / 0 | -100% | — | — | — | — | — |
| `NexHomeTip` rebuilds (open + close) | 2 | 0 | -100% | — | — | — | — | — |

In `test/perf/note_detail_transition_bench_test.dart` (warm `cycle=1`, depth=ON, blur=ON):
- Text note `firstFrame`: `79.0 ms -> 45.9 ms` (`-42%`)
- Text note rise `median`: `5.90 ms -> 3.22 ms` (`-45%`)
- Text note close `maxFrame`: `21.67 ms -> 9.07 ms` (`-58%`)
- Text note close `median`: `4.52 ms -> 3.06 ms` (`-32%`)
- Photo note `firstFrame`: `81.8 ms -> 35.3–45.9 ms` (`-44%` to `-57%`)

---

## 2. Blur strategy comparison & cached `1.0x` pre-blurred backdrop

Measured on a `1080 × 2340 @ 2.75x` Home screen (`392.7 × 850.9` logical dp,
`450 dp` exposed = `1080 × 1238` physical px) against ground-truth native
`BackdropFilter(sigma = 2.5 * focus)`.

| Strategy | Buffer Size & RAM | Initial Capture (snap / snap+blur, SW) | Per-Frame Work | Settled Fidelity vs Live | Mid (`focus=0.5` + scrim) vs Live | Notes |
| --- | --- | --- | --- | --- | --- | --- |
| **Live `BackdropFilter` (previous)** | Transient GPU FBOs every frame | `0 ms` | Full render-pass split + full-res readback + 2-pass Gaussian blur every frame (`~10.2 ms`/frame SW blur delta; `40.1 ms` full frame) | Reference | Reference | Highest per-frame GPU cost across 50–60 blurred frames at 120 Hz |
| Pre-blurred `0.35x` logical | `138 × 298` (`161 KiB`) | `1.30 ms` / `3.47 ms` | Single textured quad alpha blend | PSNR `24.0 dB`, MAE `6.72`, max `110` | PSNR `30.1 dB`, MAE `3.38` | Rejected: visible aliasing on thin lines & text |
| Pre-blurred `0.50x` logical | `197 × 426` (`328 KiB`) | `2.61 ms` / `7.84 ms` | Single textured quad alpha blend | PSNR `27.8 dB`, MAE `4.34`, max `77` | PSNR `31.7 dB`, MAE `2.86` | Rejected: stair-stepping on 1 px borders |
| Pre-blurred `0.75x` logical | `295 × 639` (`736 KiB`) | `4.16 ms` / `20.50 ms` | Single textured quad alpha blend | PSNR `34.3 dB`, MAE `2.23`, max `36` | PSNR `32.8 dB`, MAE `2.54` | Slower than `1.0x` in SW due to fractional scaling |
| **Pre-blurred `1.0x` logical (chosen)** | `393 × 851` (`1.28 MiB`, `7.5×` < native) | `1.4–4.8 ms` / `5.6–11.1 ms` (`0 ms` on Frame 1; runs once on Frame 2+) | Single textured quad (`drawImageRect`, `FilterQuality.medium`, alpha = `focus`) inside `ClipRectLayer`; **0 `BackdropFilter`, 0 `saveLayer`, 0 readback** (`~0.5 ms`/frame SW delta; `30.4 ms` full frame) | **`classic`: `38.9–67.8 dB`, MAE `0.01–0.88`; `paper`: `39.4–49.7 dB`, MAE `0.13–0.89`** | PSNR `33.1 dB`, MAE `2.44` | Nyquist-accurate for `sigma = 2.5`; visually indistinguishable; breaks even on frame 1 of visible blur |
| Pre-blurred `2.75x` native | `1080 × 2340` (`9.64 MiB`) | `18.32 ms` / `64.65 ms` | Single textured quad alpha blend | PSNR `63.2 dB`, MAE `0.01` | PSNR `33.4 dB`, MAE `2.29` | Rejected: `7.5×` more RAM and `5.8×` slower initial capture |
| Unblurred `1.0x` snap + live blur | `393 × 851` (`1.28 MiB`) | `4.76 ms` / `4.76 ms` | Still runs blur shader every frame | ~`40 dB` | PSNR `37.3 dB`, MAE `1.17` | Rejected: still pays per-frame blur shader |

### Implementation safeguards in `NexNoteDepthSurface`

- **Zero Frame-1 capture cost**: `follow()` does not capture on Frame 1; capture
  is scheduled once on Frame 2+ (while `sigma < 0.1` and blur is not yet drawn),
  using `toImageSync(pixelRatio: min(dpr, 1.0))` + single-pass blur `Picture.toImageSync`
  so the GPU rasterizes the `1.0x` texture once off the UI thread.
- **Exact clip bounds preserved**: The cached overlay stays wrapped in
  `ClipRect(clipper: _ExposedArea(...))` + `RepaintBoundary`, preserving the
  exact `ClipRectLayer` bounds verified at 120 Hz.
- **Live updates & lifecycle**:
  - Ignores source surface repaints during active rise/close transitions (such
    as the tapped card's `InkRipple`) so an entire open -> drag -> cancel -> close
    reuses exactly **1** cached texture.
  - Detects settled live background updates (e.g., edits, sync, theme changes)
    via `_PaintEpochObserver` + theme-key checks (coalescing bursts with a
    `120 ms` trailing refresh so rapid updates never go stale), and invalidates
    on viewport resize or DPR change.
  - Releases prior cached textures on every new `follow()` call and guards
    against out-of-order post-frame callbacks during rapid open/close.
  - Clips the receding source surface behind full-width opaque sheets
    (`_opaqueContent != null && retreat > 0`) outside its `RepaintBoundary` so
    depth transitions do not overdraw occluded timeline cards (software raster
    with `depth=ON, blur=OFF` at `2.75x`: `14.37 ms -> 11.01 ms`, `-23.4%`),
    without changing visible pixels or clipping translucent glass sheets.
  - Disposes immediately on `route.completed`, forced `Navigator.removeRoute`,
    widget `dispose()`, high-contrast / reduce-motion toggles, and
    `didHaveMemoryPressure()` (seamlessly falling back to bounded `BackdropFilter`
    under low memory).

## 3. Regression tests

- `packages/ui/test/nex_chip_test.dart`: `NexChip` M3 action/input/compact/soft/RTL
  fidelity, `NexTappable` zero eager tickers, `NexSelectionHighlight` zero
  empty-to-empty Frame-2 repaints.
- `apps/client/test/detail_first_frame_and_blur_regression_test.dart`:
  - Immediate Frame-1 content visibility (no placeholder/deferred loading), zero
    `RawChip` in `NoteDetailSheet`, zero `LayoutBuilder` deferral at normal scale.
  - Zero Home `RepaintBoundary` repaints on Frame 1 & Frame 2, zero `TimelineScreen` /
    `NoteCard` / `NexHomeTip` rebuilds across open and close.
  - Zero blur capture on Frame 1, exactly 1 capture reused across 120 Hz
    open/settle/drag/cancel/close (both standalone and real `TimelineScreen` card
    tap), disposal on route completion & forced removal, live background & resize
    invalidation, memory-pressure disposal + `BackdropFilter` fallback, skip when
    blur is off, and pixel fidelity (`PSNR > 36 dB`, `MAE < 2.5`) vs live
    `BackdropFilter` on `classic` and `paper` at `2.75x` DPR.
- Existing suites verified: `detail_blur_bounds_test.dart`,
  `timeline_note_depth_test.dart`, `timeline_route_rebuild_test.dart`,
  `smoothness_lab_test.dart`, `smoothness_measurement_test.dart`,
  `note_detail_text_card_test.dart`, `note_detail_metadata_matrix_test.dart`,
  `note_caption_urgent_actions_test.dart`, `note_detail_ux_polish_test.dart`,
  `note_detail_close_timing_test.dart`, `home_today_test.dart`,
  `file_size_test.dart`, `ui_consistency_test.dart`, `motion_test.dart`.
