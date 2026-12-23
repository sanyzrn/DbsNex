# Damavand under Home transitions

## Phone observation

The 2.13.6 Android Release run used a plain note, 120 Hz, 240/170 ms and
both depth and blur off. Enabling only Damavand increased median raster
time from 9.8 to 17.3 ms on open and from 15.9 to 27.0 ms on close. These
are the original user measurements. No phone was attached for this change.

## Reproduction and diagnosis

The baseline was 85bf63a, including the earlier detail changes. The Flutter
harness used Home, a text note, a separate Settings visit, a 1080 × 2340
view at DPR 2.75, clear summer noon, real 1024-wide relief plates and
8,333 µs pump steps. Both effects stayed off. The test explicitly installed
the decoded plates before counting so loading would not affect the results.

| Observation | Before | After |
| --- | ---: | ---: |
| Home rebuilds on either open or return | 0 | 0 |
| Scene updates during either opening, 42 steps | 0 | 0 |
| Scene updates during two seconds covered | 0 | 0 |
| Scene updates during detail exit, 21 steps | 5 | 0 |
| Scene updates during Settings exit, 27 steps | 7 | 0 |
| First recorded scene picture under either route, bytes | 17,720 | 272 |

On opening, motion already stopped. The repaint boundary retained the
complex scene picture with a continuous-change hint. Reusing the recording
can still require rasterizing it when composing a moving overlay. On pop,
Home became current at the **start** of the exit. The ambient timer and
tilt subscription resumed during the transition. The painter and decoded
plates kept their identity in both runs. We found no evidence of a full
Home rebuild or a second load of the relief assets on return.

Home now holds just the landscape at native resolution. The header text,
parallax transform, clipping and panel effects remain outside the snapshot.
A route completion signal keeps motion paused until the exit ends, even for
a sheet that does not drive the underlying page's secondary animation.
Changes in light or arriving relief invalidate the image. Memory pressure
can drop it. The scene resumes at the existing cadence without replaying
time spent hidden.

## Rendering check

The picture size above is Flutter's approximate recording size. It excludes
texture storage. The new path pays for a snapshot at entry and about
2.73 MiB of temporary RGBA pixels in this fixture. The test compared all
native-resolution RGBA channels immediately before and after the switch.
The maximum difference was one level out of 255.

For a separate replay check, run this from `apps/client` on Linux.

```sh
flutter test --no-pub -r expanded --dart-define=NEX_SCENE_REPLAY=true test/landscape_transition_test.dart
```

The optional probe times replay of the same header boundary with
`toImage` and `toByteData` before and after holding the frame. It discards
two warm-ups and reports nine sorted samples per state.

| Software replay including readback | Live picture median | Held picture median |
| --- | ---: | ---: |
| Detail fixture | 71.20 ms | 12.70 ms |
| Settings fixture | 51.46 ms | 8.07 ms |

This probe excludes initial snapshot creation and the rest of the page.
Host load affects it. It cannot predict Android frame times or establish
how much of the original phone delta has been recovered. CI checks the
work counts, pixel tolerance, resource reuse and eventual resumption
instead of timing. Additional cases cover cancelled drags, another page
opening mid-exit, scrolling out of view, changed light and memory pressure.

## Device follow-up

Repeat the original on/off pairs with the same note, fixed scene and
durations. Compare first raster latency as well as median, p95 and frame
counts from the [detail measurement](note-detail-transition-measurement.md).
Profile Settings separately through its exit and the first live frames
afterward. Include a long visit spanning a clock change, then a short visit
without an appearance change to separate light updates from normal resume.
