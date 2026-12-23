# Note detail transitions on 2.13.6

Baseline commit `cf6570d`, Flutter 3.47.9. The original Android Release
report at 120 Hz had a 58.7 ms closing UI p95 even with both effects off.
The aggregate percentiles cannot identify the expensive frame or reconstruct
the number of frames presented. A nominal refresh interval is 8.33 ms.

## What the regression tests isolate

| Widget test | Baseline | With changes |
| --- | ---: | ---: |
| Home builds from the first detail build through the results dialog, including warm-ups | 41 | 0 |
| Detail builds for 20 unchanged opens | 20 | 20 |
| Mean local clip area as a share of the source during 16 active reverse-blur samples | 88.17% | 57.04% |

Run from `apps/client` with `flutter test test/smoothness_measurement_test.dart test/timeline_route_rebuild_test.dart test/detail_blur_bounds_test.dart`.
The build counters use the debug widget harness. The blur fixture uses a
400 × 800 logical viewport, a 460-high body and 8,333 µs pump steps during
a 170 ms exit. Both fixtures use a 240 ms entry. The clip measurement is
a work estimate from the painted Flutter layer. GPU cost and Release frame
times require a device.

## Cause and scope

Opening Settings and starting the diagnostic each called `ModalRoute.of`
on the timeline's own element. Either call registered a dependency for the
lifetime of that element. Pushing and popping a detail then rebuilt Home,
including in the no-effects control. The delete animation could register
the same dependency. All three now use the route already held by the small
route probe. The regression test also opens notes before and after an ordinary
Settings visit. This finding explains extra work in 2.13.6. It cannot date
the original slowdown to a particular earlier release.

The note still opens immediately from the card. The three parallel database
reads still reconcile it, and an unchanged result leaves the body intact.
A normal read-only close still waits for route completion before checking
for edits and marking the last viewed item. The diagnostic deliberately
omits that bookkeeping and suppresses reminder retirement. It exercises
a programmatic pop, with interactive dismissal covered separately in tests.

The source now listens through a stable animation proxy. A normal dismissal
already paints identity. Detaching at zero no longer requests a redundant
surface rebuild. Forced removal at nonzero progress still restores identity.
The existing repaint boundary keeps the source subtree reusable. A frozen
screenshot could miss changes to the timeline and cannot represent a changing
Gaussian radius throughout a drag. A full-resolution RGBA copy alone would
take about 10 MiB at 1080 × 2340. No extra image is retained.

The old reverse estimate left a large area blurred under an opaque sheet.
After layout the reverse clip can use the sheet content's actual position,
including after a cancelled swipe. It keeps the handle and corner overlap.
Glass retains the existing clip because it samples the scene behind it.
The filter, sigma curve, scale, lift, scrim and durations are unchanged.

## Reading a new Release run

Use the same Home layout, text note, theme, glass setting and refresh mode.
Keep the landscape off, immediate loading on, and durations at 240/170 ms.
Repeat the four-case run and keep the full copied report. Compare several
runs, recording the frame counts and any low-count warnings.

- A frame belongs to the half-open interval containing its UI build start.
  A late raster finish still counts. A vsync inside the interval whose UI
  work starts after the interval ends no longer contaminates it.
- First and last UI maxima separate boundary work from interior UI p95.
  First raster latency includes waiting for the first frame from the request.
- Raster output divides the sum of within-run completion intervals counted
  by their total duration in seconds. A run with one frame supplies no
  interval. Idle time between repetitions is excluded. Compare the largest
  raster completion gap separately from the gap between vsync timestamps.
- Screen presentation requires independent compositor evidence, such as a
  matching Android FrameTimeline trace. Neither Flutter raster completions
  nor a single 83 ms gap establishes the display frame rate.
