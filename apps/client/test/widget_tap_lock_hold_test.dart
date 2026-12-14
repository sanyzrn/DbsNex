import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:nex_client/l10n/app_localizations.dart';
import 'package:nex_client/platform/nex_preferences.dart';
import 'package:nex_client/platform/nex_services.dart';
import 'package:nex_client/platform/os_capture_bridge.dart';
import 'package:nex_client/screens/note_detail_sheet.dart';
import 'package:nex_client/screens/timeline_screen.dart';
import 'package:nex_client/widgets/capture_sheet.dart';
import 'package:nex_client/widgets/commitments_sheet.dart';
import 'package:nex_ui/nex_ui.dart';

import 'support/nex_harness.dart';

/// An OS-surface tap — a home-widget tile, a Timeline widget row, a Cycle
/// widget — that arrives while the app lock's gate is up.
///
/// The notification arrivals already waited for the unlock (see the
/// reminder cold-launch tests); the OS-surface ones used to run straight
/// under the opaque gate: the note's screen, the Cycle screen or the capture
/// sheet was pushed behind it, and the capture sheet could still take the
/// keyboard's focus — keys typed at the lock landing in a note nobody could
/// see. They now wait like everything else, and the capture commands refuse
/// to open at all behind the gate (which is also what the Ctrl+N shortcut
/// runs on).
void main() {
  late NexTestHarness harness;
  late NexServices services;
  late NexPreferences preferences;
  late OsCaptureBridge bridge;
  late ValueNotifier<bool> locked;

  setUp(() async {
    harness = await NexTestHarness.create(
      name: 'nex_widget_lock_',
      onboarded: true,
    );
    services = harness.services;
    preferences = harness.preferences;
    bridge = OsCaptureBridge(services);
    locked = ValueNotifier<bool>(true);
  });

  tearDown(() async {
    locked.dispose();
    bridge.dispose();
    await harness.dispose();
  });

  Future<void> pumpLocked(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: nexLightTheme(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: ValueListenableBuilder<bool>(
          valueListenable: locked,
          builder: (_, value, _) => TimelineScreen(
            services: services,
            preferences: preferences,
            osCapture: bridge,
            locked: value,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('a capture widget tap waits behind the lock', (tester) async {
    await pumpLocked(tester);

    await bridge.handle({'type': 'text_capture'});
    // Fixed pumps rather than `pumpAndSettle`: the capture sheet runs a
    // debounce timer while it is open, so a settled frame never comes.
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(
      find.byType(CaptureSheet),
      findsNothing,
      reason:
          'the gate is opaque; a capture sheet under it would take the '
          'keyboard anyway',
    );

    locked.value = false;
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(find.byType(CaptureSheet), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a note widget tap waits behind the lock', (tester) async {
    final note = (await harness.db.captureText('the note the widget shows'))!;
    await services.refreshTimeline();
    await pumpLocked(tester);

    await bridge.handle({'type': 'open_note', 'id': note.id});
    await tester.pumpAndSettle();

    // The note's detail sheet is not pushed behind the gate. (The timeline
    // card itself is in the tree in this harness; the opaque gate that
    // covers it lives in the app shell above, in NexApp.)
    expect(find.byType(NoteDetailSheet), findsNothing);

    locked.value = false;
    await tester.pumpAndSettle();

    expect(find.byType(NoteDetailSheet), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a cold Plan row waits for unlock and opens scheduled controls', (
    tester,
  ) async {
    final now = DateTime.now();
    final note = (await services.captureText('Still waiting'))!;
    final scheduled = (await services.scheduleNote(
      note.id,
      DateTime(now.year, now.month, now.day, 23, 59, 59),
    ))!;
    await bridge.handle({
      'type': 'open_plan',
      'id': 'scheduled:${scheduled.id}',
    });
    await pumpLocked(tester);
    expect(find.byType(RecurringScreen), findsNothing);

    locked.value = false;
    await tester.pumpAndSettle();

    expect(find.byType(RecurringScreen), findsOneWidget);
    expect(find.text('Deliver now'), findsOneWidget);
    expect((await services.scheduledNotes()).single.id, scheduled.id);
    await tester.pumpWidget(const SizedBox());
    await services.discardScheduled(scheduled.id);
  });

  testWidgets('a capture keyboard shortcut does nothing behind the lock', (
    tester,
  ) async {
    await pumpLocked(tester);

    // What Ctrl+N routes to — the command itself, so the test holds without
    // rebuilding the whole app shell the shortcut lives in. Not awaited:
    // the sheet's own future completes when it closes, and blocking on it
    // would stop the frames that build it.
    final state =
        tester.state(find.byType(TimelineScreen)) as TimelineScreenState;
    unawaited(state.openCapture());
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(find.byType(CaptureSheet), findsNothing);

    locked.value = false;
    await tester.pump();
    unawaited(state.openCapture());
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(find.byType(CaptureSheet), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.pumpWidget(const SizedBox());
  });
}
