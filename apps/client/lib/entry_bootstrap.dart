import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'platform/crash_reporter.dart';
import 'platform/metrics.dart';
import 'platform/paragraph_input.dart';
import 'platform/share_window.dart';

/// The setup every Dart entry point (`main.dart`, `main_ai.dart` — ADR-031)
/// needs before binding its adapters and calling `runApp`. Factored out so
/// the two entry points differ only by which adapters they bind, not by
/// re-declaring this sequence.
Future<void> bootstrapEntry() async {
  // First, so a cold start is timed from as near the start as Dart can see.
  // Only a clock: nothing is kept unless the person has switched measuring
  // on (W3.4).
  NexMetrics.markLaunched();
  if (defaultTargetPlatform == TargetPlatform.android) {
    NexInputBinding();
  } else {
    WidgetsFlutterBinding.ensureInitialized();
  }
  // Independent platform calls. Both still finish before the first frame,
  // including the silent-share check that guards the orientation lock.
  final (_, crashLog) = await (
    lockNexPhoneOrientation(),
    NexCrashLog.open(),
  ).wait;
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks([
      'jalaali-js',
    ], await rootBundle.loadString('third_party/jalaali-js-LICENSE.txt'));
    // The bundled fonts. Pub packages' licences reach the licence page
    // through Flutter's NOTICES; fonts copied in by hand do not, and the SIL
    // OFL 1.1 asks for its text to travel with the font (REL-08).
    yield LicenseEntryWithLineBreaks([
      'Inter',
    ], await rootBundle.loadString('third_party/Inter-OFL.txt'));
    yield LicenseEntryWithLineBreaks([
      'Vazirmatn',
    ], await rootBundle.loadString('third_party/Vazirmatn-OFL.txt'));
    yield LicenseEntryWithLineBreaks([
      'Fraunces',
    ], await rootBundle.loadString('third_party/Fraunces-OFL.txt'));
    yield LicenseEntryWithLineBreaks([
      'Dastkhat',
    ], await rootBundle.loadString('third_party/Dastkhat-OFL.txt'));
    // The on-device model runtime, an Android library rather than a pub
    // package, so Flutter's NOTICES never carries it (REL-04).
    yield const LicenseEntryWithLineBreaks(
      ['LiteRT-LM'],
      '''
LiteRT-LM, Copyright Google LLC.

Licensed under the Apache License, Version 2.0 (the "License"); you may not
use this software except in compliance with the License. You may obtain a
copy of the License at https://www.apache.org/licenses/LICENSE-2.0

Unless required by applicable law or agreed to in writing, software
distributed under the License is distributed on an "AS IS" BASIS, WITHOUT
WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied. See the
License for the specific language governing permissions and limitations
under the License.

Its third-party notices are published with the library at
https://github.com/google-ai-edge/LiteRT-LM''',
    );
  });

  // As early as this can happen: an error during bootstrap is exactly the
  // kind this exists to catch. Local file only — see NexCrashLog's own doc
  // comment for why nothing here is a telemetry SDK in disguise.
  crashLog.install();

  // The app targets SDK 35, where Android draws edge to edge whether or not the
  // app asked. Declaring it is what makes the platform report the real inset
  // sizes, so a three-button navigation bar becomes padding the layout can
  // respect instead of a strip the content silently runs underneath.
  unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge));
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      systemNavigationBarColor: Colors.transparent,
      // Deprecated on 15 and ignored there, but this build still runs on
      // older releases, where a contrast scrim would sit over the bar.
      systemNavigationBarContrastEnforced: false,
    ),
  );
}

/// Temporary portrait policy shared by both app entry points.
///
/// A phone only. From Android 16, for an app targeting API 36, the system
/// ignores this on a large screen (smallest width 600dp and up: tablets,
/// unfolded foldables), and the app is laid out at whatever orientation the
/// device is held in — see `platform/large_screen.dart` for the code that
/// had assumed portrait.
///
/// Not for the share window: it is translucent and draws nothing, Android 8.0
/// refuses — and crashes — a fixed orientation on a translucent activity, and
/// on later versions it would turn the app being shared from.
Future<void> lockNexPhoneOrientation({
  Future<bool> Function() isShareWindow = NexShareWindow.rememberSilent,
}) async {
  if (kIsWeb ||
      (defaultTargetPlatform != TargetPlatform.android &&
          defaultTargetPlatform != TargetPlatform.iOS)) {
    return;
  }
  if (await isShareWindow()) return;
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
}
