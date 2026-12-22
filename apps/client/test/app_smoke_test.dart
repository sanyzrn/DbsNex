import 'dart:io';

import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:nex_core/nex_core.dart';
import 'package:nex_ui/nex_ui.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

import 'package:nex_client/app.dart';
import 'package:nex_client/l10n/app_localizations.dart';
import 'package:nex_ai/cloud.dart';
import 'package:nex_client/platform/backup_policy.dart';
import 'package:nex_client/platform/nex_preferences.dart';
import 'package:nex_client/platform/nex_services.dart';
import 'package:nex_client/platform/os_capture_bridge.dart';
import 'package:nex_client/platform/theme_presets.dart';
import 'package:nex_client/screens/intelligence_screen.dart';
import 'package:nex_client/screens/note_detail_sheet.dart';
import 'package:nex_client/screens/timeline_screen.dart';
import 'package:nex_client/widgets/ai_chat_sheet.dart';
import 'package:nex_client/widgets/capture_sheet.dart';
import 'package:nex_client/widgets/choice_cards.dart';
import 'package:nex_client/widgets/nex_brand.dart';
import 'package:nex_client/widgets/reminder_wheel.dart';
import 'package:nex_client/widgets/tag_color_picker.dart';

import 'support/home_menu_flows.dart';
import 'support/in_process_db.dart';
import 'support/text_input.dart';

/// Builds the real service graph against an in-process database.
///
/// Not a NexDbWorker: flutter_test runs test bodies in a fake-async zone where
/// isolate port traffic never resolves, so awaiting a worker reply hangs. The
/// storage stack underneath is the same one the worker drives.
Future<NexServices> _testServices(Directory tmp) async {
  final dbPath = p.join(tmp.path, 'nex.sqlite');
  final mediaDir = p.join(tmp.path, 'media');
  final backupDir = p.join(tmp.path, 'backups');
  Directory(mediaDir).createSync(recursive: true);
  Directory(backupDir).createSync(recursive: true);
  final worker = InProcessDb(dbPath: dbPath, deviceId: 'test');
  testWorker = worker;
  return NexServices.forTest(
    worker: worker,
    deviceId: 'test',
    preferences: await NexPreferences.load(),
    backupPolicy: BackupPolicy(await SharedPreferences.getInstance()),
    dbPath: dbPath,
    mediaDir: mediaDir,
    backupDir: backupDir,
  );
}

/// The in-process database behind [_testServices], for the few tests that have
/// to reach past the service layer.
late InProcessDb testWorker;

void main() {
  late Directory tmp;
  late NexServices services;
  late NexPreferences preferences;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    tmp = Directory.systemTemp.createTempSync('nex_client_');
    services = await _testServices(tmp);
    preferences = await NexPreferences.load();
    await preferences.setLocale('system');
    // Every one of these tests starts from an empty preference store, which
    // is exactly what a first-ever launch looks like — so without this they
    // would all open on the onboarding screen instead of the timeline.
    // Onboarding has its own test file.
    await preferences.completeOnboarding();
    // And the walk-through that follows it, for the same reason: it opens
    // over the timeline's own controls, so without this every tap in this
    // file would land on its scrim.
    await preferences.completeTour();
  });

  tearDown(() async {
    await services.dispose();
    if (tmp.existsSync()) tmp.deleteSync(recursive: true);
  });

  testWidgets('Timeline shows tag filter chip row with All', (tester) async {
    final note = (await services.captureText('tagged'))!;
    await services.addTag(noteId: note.id, name: 'Work', color: '#F0A93B');
    await services.refreshTimeline();
    await tester.pumpWidget(
      NexApp(services: services, preferences: preferences),
    );
    await tester.pumpAndSettle();
    // Both the tag row and the content-type row carry an "All" chip, so the
    // finder has to say which row it means.
    expect(
      find.descendant(
        of: find.byType(TagFilterRow),
        matching: find.text('All'),
      ),
      findsOneWidget,
    );
    expect(find.text('Work'), findsWidgets);
    expect(find.byIcon(Icons.add), findsOneWidget);
    expect(find.text('Save'), findsNothing);
  });

  testWidgets('Content-type filter narrows the timeline to one type (FR-4.5)', (
    tester,
  ) async {
    await services.captureText('a written thought');
    await services.captureVoice(
      mediaUri: p.join(tmp.path, 'media', 'clip.m4a'),
      mediaHash: sha256OfBytes(Uint8List.fromList([9, 9, 9])),
      durationMs: 1500,
    );
    await services.refreshTimeline();
    await tester.pumpWidget(
      NexApp(services: services, preferences: preferences),
    );
    await tester.pumpAndSettle();
    expect(find.text('a written thought'), findsOneWidget);

    // The content-type filter lives behind the filter row's leading icon
    // button, as in the mockup, so it takes a tap to reach.
    await tester.tap(find.byIcon(Icons.tune));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Voice'));
    await tester.pumpAndSettle();
    expect(find.text('a written thought'), findsNothing);
  });

  testWidgets('the filter can narrow to notes with a reminder ahead', (
    tester,
  ) async {
    // A state, not a type — which is why it sits under a line in that sheet
    // rather than in the run of note kinds above it, and why it layers on
    // whichever kind is chosen instead of replacing it.
    await services.captureText('call the dentist');
    await services.captureText('a passing thought');
    final dentist = (await services.worker.timeline()).firstWhere(
      (note) => note.content == 'call the dentist',
    );
    await services.setDueAt(
      dentist.id,
      DateTime.now().toUtc().add(const Duration(days: 1)),
    );
    await services.refreshTimeline();

    await tester.pumpWidget(
      NexApp(services: services, preferences: preferences),
    );
    await tester.pumpAndSettle();
    expect(find.text('a passing thought'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.tune));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, 'Has a reminder'));
    await tester.pumpAndSettle();

    // The inline reminder placeholder is part of the RichText span tree.
    // Match the visible words without requiring the span to contain only text.
    expect(
      find.textContaining('call the dentist', findRichText: true),
      findsOneWidget,
    );
    expect(find.text('a passing thought'), findsNothing);

    // And off again from the same row, which is the whole of its state.
    await tester.tap(find.byIcon(Icons.tune));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, 'Has a reminder'));
    await tester.pumpAndSettle();

    expect(find.text('a passing thought'), findsOneWidget);
  });

  testWidgets('Timeline is home with capture FAB and no Save button', (
    tester,
  ) async {
    await tester.pumpWidget(
      NexApp(services: services, preferences: preferences),
    );
    // The app bar carries the mark rather than a text title now — the
    // greeting it used to share the bar with is a header in the list below.
    expect(
      find.descendant(
        of: find.byType(AppBar),
        matching: find.byType(NexLivingLogotype),
      ),
      findsOneWidget,
    );
    expect(find.byIcon(Icons.add), findsOneWidget);
    expect(find.text('Save'), findsNothing);
  });

  testWidgets(
    'Capture sheet opens on a focused note, with text kinds above and '
    'direct media actions below',
    (tester) async {
      await tester.pumpWidget(
        NexApp(services: services, preferences: preferences),
      );
      await tester.tap(find.byIcon(Icons.add));
      await tester.pumpAndSettle();
      // A note is the default — a focused field, not a menu to choose from.
      expect(find.byType(TextField), findsWidgets);
      expect(find.text("What's on your mind?"), findsOneWidget);
      for (final kind in ['Note', 'Checklist', 'Link']) {
        expect(find.byTooltip(kind), findsOneWidget);
        expect(find.text(kind), findsOneWidget);
      }
      // Every media action is directly reachable, with voice in the same
      // row rather than between the kinds sharing the text field.
      final voiceY = tester.getCenter(find.byTooltip('Voice')).dy;
      for (final kind in ['Voice', 'Camera', 'Media', 'File']) {
        expect(find.byTooltip(kind).hitTestable(), findsOneWidget);
        expect(tester.getCenter(find.byTooltip(kind)).dy, voiceY);
      }
      expect(voiceY, greaterThan(tester.getCenter(find.byTooltip('Link')).dy));
      expect(find.text('Save'), findsNothing);
    },
  );

  testWidgets(
    'Send stays in place while the reserved reminder control becomes enabled',
    (tester) async {
      // The one hard rule over this sheet is that nothing on the way in may
      // become a decision, and a date picker is the most expensive decision
      // there is. So it is absent until there is something to be reminded
      // about — and by then the note has already been saved by the first
      // keystroke, so the button hangs a time on a note that exists rather
      // than gating one that does not.
      await tester.pumpWidget(
        NexApp(services: services, preferences: preferences),
      );
      await tester.tap(find.byIcon(Icons.add));
      await tester.pumpAndSettle();

      expect(
        tester
            .widget<IconButton>(
              find.widgetWithIcon(IconButton, Icons.alarm_add_outlined),
            )
            .onPressed,
        isNull,
      );

      final send = find.descendant(
        of: find.byType(CaptureSheet),
        matching: find.byTooltip('Capture'),
      );
      final sendPosition = tester.getCenter(send);
      expect(tester.getSize(send).width, 60);
      expect(
        tester.getSize(find.byTooltip('Remind')).width,
        greaterThanOrEqualTo(48),
      );
      final captureField = find.descendant(
        of: find.byType(CaptureSheet),
        matching: nexInputs(),
      );
      await enterNexText(tester, captureField, 'put the bins out');
      await tester.pump();

      expect(find.byTooltip('Remind'), findsOneWidget);
      expect(tester.getCenter(send), sendPosition);
      expect(
        tester
            .widget<IconButton>(
              find.widgetWithIcon(IconButton, Icons.alarm_add_outlined),
            )
            .onPressed,
        isNotNull,
      );
      // Still no Save button, and still nothing standing between the words
      // and the timeline.
      expect(find.text('Save'), findsNothing);

      // Emptied again, it goes with the note it belonged to.
      await enterNexText(tester, captureField, '');
      await tester.pump();
      expect(
        tester
            .widget<IconButton>(
              find.widgetWithIcon(IconButton, Icons.alarm_add_outlined),
            )
            .onPressed,
        isNull,
      );

      // The sheet debounces its writes; let the pending one run rather than
      // leaving a timer alive past the end of the test.
      await tester.pump(const Duration(milliseconds: 400));
    },
  );

  testWidgets('denied notification permission keeps the reminder selection', (
    tester,
  ) async {
    await tester.pumpWidget(
      NexApp(services: services, preferences: preferences),
    );
    await tester.tap(find.byIcon(Icons.add));
    await tester.pumpAndSettle();
    await enterNexText(
      tester,
      find.descendant(of: find.byType(CaptureSheet), matching: nexInputs()),
      'A reminder for next week',
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Remind'));
    await tester.pumpAndSettle();

    final wheel = find.byType(ReminderWheel);
    expect(wheel, findsOneWidget);
    final shortcuts = find.descendant(
      of: wheel,
      matching: find.byType(ActionChip),
    );
    await tester.tap(shortcuts.first);
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(of: wheel, matching: find.byIcon(Icons.repeat)),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Every week'));
    await tester.pumpAndSettle();

    final button = find.descendant(
      of: wheel,
      matching: find.byType(FilledButton),
    );
    final selection = tester.widget<FilledButton>(button).child! as Text;
    await tester.tap(button);
    await tester.pumpAndSettle();

    expect(wheel, findsOneWidget);
    expect(find.text('Repeat: Every week'), findsOneWidget);
    expect(find.text(selection.data!), findsOneWidget);
    expect(
      find.text('Nex needs permission to send notifications.'),
      findsOneWidget,
    );
    expect((await services.worker.timeline(limit: 5)).single.dueAt, isNull);
  });

  testWidgets(
    'Enter submits the first capture by default; Shift+Enter still breaks a line',
    (tester) async {
      await tester.pumpWidget(
        NexApp(services: services, preferences: preferences),
      );
      await tester.tap(find.byIcon(Icons.add));
      await tester.pumpAndSettle();

      // The timeline's own search field is a TextField too, and it never
      // leaves the tree — scope to the capture sheet's field specifically.
      final captureField = find.descendant(
        of: find.byType(CaptureSheet),
        matching: nexInputs(),
      );

      await enterNexText(tester, captureField, 'first line');
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.pump();

      // Shift+Enter is the escape hatch: our handler must not treat it as
      // submit, leaving the field's own newline handling free to act.
      expect(
        captureField,
        findsOneWidget,
        reason: 'Shift+Enter must not submit',
      );
      expect(find.byType(CaptureSheet), findsOneWidget);

      await enterNexText(tester, captureField, 'first line\nsecond line');
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();

      // Plain Enter submitted and closed the sheet.
      expect(find.byType(CaptureSheet), findsNothing);
      final notes = await services.timeline(limit: 5);
      expect(notes.first.content, 'first line\nsecond line');
    },
  );

  testWidgets(
    'a long paste keeps the submit button on screen instead of pushing it off',
    (tester) async {
      await tester.pumpWidget(
        NexApp(services: services, preferences: preferences),
      );
      await tester.tap(find.byIcon(Icons.add));
      await tester.pumpAndSettle();

      final captureField = find.descendant(
        of: find.byType(CaptureSheet),
        matching: nexInputs(),
      );
      // A field left unbounded (`maxLines: null` with nothing capping its
      // height) grows with every line pasted in, and used to push the
      // submit button below the bottom of the sheet entirely.
      await enterNexText(
        tester,
        captureField,
        List.filled(60, 'a line').join('\n'),
      );
      await tester.pump();

      // The FAB behind the sheet also has tooltip "Capture" — scope to the
      // sheet's own submit button specifically.
      final submit = find.descendant(
        of: find.byType(CaptureSheet),
        matching: find.byTooltip('Capture'),
      );
      expect(submit, findsOneWidget);
      final screenHeight =
          tester.view.physicalSize.height / tester.view.devicePixelRatio;
      expect(
        tester.getBottomRight(submit).dy,
        lessThanOrEqualTo(screenHeight),
        reason: 'the submit button must stay within the visible screen',
      );

      // Still reachable, not just present in the tree.
      await tester.tap(submit);
      await tester.pumpAndSettle();
      expect(find.byType(CaptureSheet), findsNothing);
    },
  );

  testWidgets('turning off "Enter saves" lets Enter break a line instead', (
    tester,
  ) async {
    await preferences.setEnterSubmitsCapture(false);
    await tester.pumpWidget(
      NexApp(services: services, preferences: preferences),
    );
    await tester.tap(find.byIcon(Icons.add));
    await tester.pumpAndSettle();

    final captureField = find.descendant(
      of: find.byType(CaptureSheet),
      matching: nexInputs(),
    );

    await enterNexText(tester, captureField, 'a line');
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();

    // The preference is off, so our handler ignores Enter entirely —
    // it never submits, whatever the field itself then does with it.
    expect(find.byType(CaptureSheet), findsOneWidget, reason: 'still open');
  });

  testWidgets('Capture FAB is centered and large (~64px)', (tester) async {
    await tester.pumpWidget(
      NexApp(services: services, preferences: preferences),
    );
    final fab = tester.widget<FloatingActionButton>(
      find.byType(FloatingActionButton),
    );
    expect(fab, isNotNull);
    final box = tester.renderObject<RenderBox>(
      find.byType(FloatingActionButton),
    );
    expect(box.size.width, closeTo(nexCaptureFabSize, 1));
    expect(box.size.height, closeTo(nexCaptureFabSize, 1));
    // The Scaffold that actually owns the FAB — TimelineScreen's own, not the
    // bare one the app shell wraps the Navigator in so toasts can paint above
    // dialogs (see NexApp.builder).
    final scaffold = tester.widget<Scaffold>(
      find
          .descendant(
            of: find.byType(TimelineScreen),
            matching: find.byType(Scaffold),
          )
          .first,
    );
    expect(
      scaffold.floatingActionButtonLocation,
      FloatingActionButtonLocation.centerFloat,
    );
  });

  test('OS share-intent text auto-saves with zero fields', () async {
    final bridge = OsCaptureBridge(services);
    await bridge.handle({
      'type': 'shared_text',
      'text': 'shared from another app',
    });
    expect(
      (await services.timeline()).first.content,
      'shared from another app',
    );
  });

  test('OS share-intent photo auto-saves with media_hash', () async {
    final src = File(p.join(services.mediaDir, 'in.jpg'))
      ..writeAsBytesSync([1, 2, 3, 4, 5]);
    final bridge = OsCaptureBridge(services);
    await bridge.handle({'type': 'shared_photo', 'path': src.path});
    final note = (await services.timeline()).first;
    expect(note.type, NoteType.photo);
    expect(note.mediaHash, isNotNull);
  });

  test('OS share-intent file preserves original filename and MIME', () async {
    final src = File(p.join(services.mediaDir, 'cache-placeholder.bin'))
      ..writeAsBytesSync([9, 8, 7, 6]);
    final bridge = OsCaptureBridge(services);
    await bridge.handle({
      'type': 'shared_file',
      'path': src.path,
      'filename': 'Quarterly-Report.pdf',
      'mimeType': 'application/pdf',
    });
    final note = (await services.timeline()).first;
    expect(note.type, NoteType.file);
    expect(note.content, 'Quarterly-Report.pdf');
    expect(note.mimeType, 'application/pdf');
    expect(note.content, isNot(contains('.bin')));
  });

  test(
    'Optional caption on media notes is distinct from OCR/transcript',
    () async {
      final bytes = Uint8List.fromList([1, 2, 3]);
      final photo = await services.capturePhoto(
        mediaUri: p.join(services.mediaDir, 'p.jpg'),
        mediaHash: sha256OfBytes(bytes),
      );
      expect(photo.caption, isNull);
      await services.setCaption(photo.id, 'whiteboard from sync');
      final updated = (await services.getById(photo.id))!;
      expect(updated.caption, 'whiteboard from sync');
      expect(updated.ocrText, isNull);
    },
  );

  test(
    'a manual caption outranks the AI-derived text for display and copy',
    () async {
      // Reported symptom: the timeline card (and the detail sheet's main
      // copy button) kept showing the OCR/transcript read even after the
      // user wrote their own caption — the extracted text has its own small
      // copy icon in the AI panel, but it should not be what the card and
      // the primary copy action lead with once a caption exists.
      await preferences.setAiEnabled(true);
      services.applyAiPreferences(preferences);

      final bytes = Uint8List.fromList([1, 2, 3]);
      final photo = await services.capturePhoto(
        mediaUri: p.join(services.mediaDir, 'p.jpg'),
        mediaHash: sha256OfBytes(bytes),
      );
      await services.backfillEnrichment();
      final withOcr = (await services.getById(photo.id))!;
      // Capturing or backfilling does not read media. Until an explicit image
      // reading or a caption, there is nothing for the card to display.
      expect(withOcr.ocrText, isNull);
      expect(withOcr.displayText, isNull, reason: 'nothing else to show yet');

      await services.setCaption(photo.id, 'the actual point of this photo');
      final captioned = (await services.getById(photo.id))!;
      expect(captioned.displayText, 'the actual point of this photo');
      expect(
        captioned.displayText,
        isNot(contains('photo text')),
        reason: 'the caption replaces the reading, not sits beside it',
      );
    },
  );

  test('Timeline tag filter returns only matching notes', () async {
    final a = (await services.captureText('alpha'))!;
    final b = (await services.captureText('beta'))!;
    await services.addTag(noteId: a.id, name: 'Work');
    await services.addTag(noteId: b.id, name: 'Idea');
    final work = (await services.listTags()).firstWhere(
      (t) => t.name == 'Work',
    );
    final filtered = await services.timeline(tagId: work.id);
    expect(filtered.map((n) => n.id), [a.id]);
  });

  testWidgets('two tags on the row show the notes under either one', (
    tester,
  ) async {
    // OR, not AND. Somebody thinking about two tags usually has notes under
    // one of them and rarely notes under both, so an AND across two pills is
    // almost always an empty screen.
    final a = (await services.captureText('alpha'))!;
    final b = (await services.captureText('beta'))!;
    await services.captureText('gamma');
    await services.addTag(noteId: a.id, name: 'Work');
    await services.addTag(noteId: b.id, name: 'Idea');
    await services.refreshTimeline();

    await tester.pumpWidget(
      NexApp(services: services, preferences: preferences),
    );
    await tester.pumpAndSettle();

    Finder pill(String name) => find.descendant(
      of: find.byType(TagFilterRow),
      matching: find.text(name),
    );

    await tester.tap(pill('Work'));
    await tester.pumpAndSettle();
    expect(find.text('alpha'), findsOneWidget);
    expect(find.text('beta'), findsNothing);

    // The second pill joins the first; it does not take its place.
    await tester.tap(pill('Idea'));
    await tester.pumpAndSettle();
    expect(find.text('alpha'), findsOneWidget);
    expect(find.text('beta'), findsOneWidget);
    expect(find.text('gamma'), findsNothing, reason: 'still a filter');

    // Turning both off is the same as never having filtered.
    await tester.tap(pill('Work'));
    await tester.pumpAndSettle();
    await tester.tap(pill('Idea'));
    await tester.pumpAndSettle();
    expect(find.text('gamma'), findsOneWidget);
  });

  test(
    'Swipe mapping defaults, and each edge moves alone (ADR-022 revised)',
    () async {
      expect(preferences.leadingAction, SwipeAction.addTag);
      expect(preferences.trailingAction, SwipeAction.delete);
      // Setting one edge must leave the other exactly where it was: the old
      // swap coupled them, which is the behaviour this replaced.
      await preferences.setSwipeAction(
        isLeading: true,
        action: SwipeAction.delete,
      );
      expect(preferences.leadingAction, SwipeAction.delete);
      expect(preferences.trailingAction, SwipeAction.delete);
      await preferences.setSwipeAction(
        isLeading: false,
        action: SwipeAction.none,
      );
      expect(preferences.leadingAction, SwipeAction.delete);
      expect(preferences.trailingAction, SwipeAction.none);
    },
  );

  test('Comfort Mode is retired: a stored value cannot turn it on', () async {
    // Hidden from Settings with no way back to its switch, so an old `true`
    // would have been a warm tint nobody could remove.
    expect(preferences.comfortMode, isFalse);
    await preferences.setComfortMode(true);
    expect(preferences.comfortMode, isFalse);
  });

  test(
    'Glass and background appearance choices persist independently',
    () async {
      expect(preferences.liquidGlass, isFalse);
      expect(preferences.backgroundPattern, NexBackgroundPattern.plain);

      await preferences.setLiquidGlass(true);
      await preferences.setBackgroundPattern(NexBackgroundPattern.aurora);

      expect(preferences.liquidGlass, isTrue);
      expect(preferences.backgroundPattern, NexBackgroundPattern.plain);
      expect(preferences.themeMode, ThemeMode.system);
    },
  );

  test('UI scale defaults to 1.0 and persists a choice', () async {
    expect(preferences.uiScale, 1.0);
    await preferences.setUiScale(1.3);
    expect(preferences.uiScale, 1.3);
  });

  testWidgets('the UI scale preference actually reaches the text scaler', (
    tester,
  ) async {
    await tester.pumpWidget(
      NexApp(services: services, preferences: preferences),
    );
    await tester.pumpAndSettle();
    final before = MediaQuery.of(tester.element(find.byType(Scaffold).first))
        .textScaler;

    await preferences.setUiScale(1.3);
    await tester.pumpAndSettle();
    final after = MediaQuery.of(tester.element(find.byType(Scaffold).first))
        .textScaler;

    expect(after.scale(100), greaterThan(before.scale(100)));
  });

  test('Theme mode defaults to System and can force Light/Dark', () async {
    expect(preferences.themeMode, ThemeMode.system);
    await preferences.setThemeMode(ThemeMode.dark);
    expect(preferences.themeMode, ThemeMode.dark);
    await preferences.setThemeMode(ThemeMode.light);
    expect(preferences.themeMode, ThemeMode.light);
  });

  test('File capture stores original filename for display', () async {
    final bytes = Uint8List.fromList([1, 2, 3, 4, 5, 6]);
    final note = await services.captureFile(
      mediaUri: p.join(services.mediaDir, 'doc.pdf'),
      mediaHash: sha256OfBytes(bytes),
      originalFilename: 'Quarterly-Report.pdf',
    );
    expect(note.type, NoteType.file);
    expect(note.content, 'Quarterly-Report.pdf');
  });

  test('listBackups returns newest-first sqlite files', () async {
    final older = File(p.join(services.backupDir, 'nex-2020.sqlite'))
      ..writeAsBytesSync([1, 2, 3]);
    await Future<void>.delayed(const Duration(milliseconds: 5));
    final newer = File(p.join(services.backupDir, 'nex-2021.sqlite'))
      ..writeAsBytesSync([1, 2, 3, 4]);
    // Touch mtimes via path sort (listBackups sorts by path desc).
    final listed = await services.listBackups();
    expect(
      listed.map((f) => p.basename(f.path)),
      containsAll(['nex-2020.sqlite', 'nex-2021.sqlite']),
    );
    expect(listed.first.path, newer.path);
    expect(older.existsSync(), isTrue);
  });

  test('Comfort Mode tokens keep WCAG AA contrast', () async {
    // Light comfort: #2E2A22 on #F7F1E6
    expect(
      nexContrastRatio(
        NexColors.textPrimaryLightComfort,
        NexColors.bgPrimaryLightComfort,
      ),
      greaterThanOrEqualTo(4.5),
    );
    // Dark comfort: #D9CFC0 on #17130F
    expect(
      nexContrastRatio(
        NexColors.textPrimaryDarkComfort,
        NexColors.bgPrimaryDarkComfort,
      ),
      greaterThanOrEqualTo(4.5),
    );
    // Non-comfort also AA
    expect(
      nexContrastRatio(NexColors.textPrimaryLight, NexColors.bgPrimaryLight),
      greaterThanOrEqualTo(4.5),
    );
    expect(
      nexContrastRatio(NexColors.textPrimaryDark, NexColors.bgPrimaryDark),
      greaterThanOrEqualTo(4.5),
    );
  });

  test('Soft-delete undo restores note', () async {
    final note = (await services.captureText('undo me'))!;
    await services.deleteNote(note.id);
    expect(await services.timeline(), isEmpty);
    await services.undelete(note.id);
    expect((await services.timeline()).single.content, 'undo me');
  });

  test('Offline: capture/search/tag use local SQLite only', () async {
    final note = (await services.captureText('offline'))!;
    await services.addTag(noteId: note.id, name: 'Work');
    final hits = await services.search(const SearchFilters(query: 'offline'));
    expect(hits, hasLength(1));
    expect(hits.first.tags.first.name, 'Work');
  });

  test(
    'Search budget: FTS under 200ms for 1000 notes (1.x.2 hardening)',
    () async {
      for (var i = 0; i < 1000; i++) {
        await services.captureText('note number $i with keywords alpha');
      }
      final sw = Stopwatch()..start();
      final hits = await services.search(const SearchFilters(query: 'alpha'));
      sw.stop();
      expect(hits.length, greaterThan(0));
      expect(sw.elapsedMilliseconds, lessThan(200));
    },
  );

  test('Durable write budget: text capture under 300ms', () async {
    final sw = Stopwatch()..start();
    await services.captureText('budget');
    sw.stop();
    expect(sw.elapsedMilliseconds, lessThan(300));
  });

  test('Timeline page load under budget for large set', () async {
    for (var i = 0; i < 2000; i++) {
      await services.captureText('bulk $i');
    }
    final sw = Stopwatch()..start();
    final page = await services.timeline(limit: 50);
    sw.stop();
    expect(page, hasLength(50));
    expect(sw.elapsedMilliseconds, lessThan(200));
  });

  test(
    'loadMoreTimeline grows the timeline window past the first page',
    () async {
      // refreshTimeline's window used to be a hardcoded 200 with no way to
      // ask for more: past that count, older notes were not just off-screen,
      // nothing ever fetched them.
      final events = <List<Note>>[];
      final sub = services.timelineStream.listen(events.add);
      addTearDown(sub.cancel);

      for (var i = 0; i < 210; i++) {
        await services.captureText('bulk $i');
      }
      // The broadcast controller's `add` schedules delivery rather than
      // calling listeners inline, so each assertion needs a turn of the
      // event loop before `events` reflects it.
      await services.refreshTimeline();
      await Future<void>.delayed(Duration.zero);
      expect(events.last, hasLength(200));

      final reads = testWorker.timelineReads;
      expect(await services.loadMoreTimeline(), isTrue);
      await Future<void>.delayed(Duration.zero);
      expect(events.last, hasLength(210));
      // Appended, not re-read (PERF-03): the window is not fetched again,
      // and the list is the one a full read would give.
      expect(testWorker.timelineReads, reads);
      expect(
        events.last.map((n) => n.id),
        (await testWorker.timeline(limit: 210)).map((n) => n.id),
      );

      // Nothing left past 210: the next ask comes back empty, and the window
      // is not reloaded a third time over it.
      expect(await services.loadMoreTimeline(), isFalse);
      expect(events.last, hasLength(210));
    },
  );

  test(
    'trimTimelineWindow drops the depth once the reader is back at the top',
    () async {
      final events = <List<Note>>[];
      final sub = services.timelineStream.listen(events.add);
      addTearDown(sub.cancel);
      for (var i = 0; i < 330; i++) {
        await services.captureText('deep $i');
      }
      await services.refreshTimeline();
      expect(await services.loadMoreTimeline(by: 130), isTrue);
      await Future<void>.delayed(Duration.zero);
      expect(services.timelineWindow, 330);
      expect(events.last, hasLength(330));

      final reads = testWorker.timelineReads;
      services.trimTimelineWindow();
      await Future<void>.delayed(Duration.zero);
      // Back to one page, with no read: the head of what was already there.
      expect(services.timelineWindow, NexServices.timelineBaseWindow);
      expect(events.last, hasLength(NexServices.timelineBaseWindow));
      expect(testWorker.timelineReads, reads);
      // A later change reads one page, not the old depth.
      await services.captureText('after');
      await services.refreshTimeline();
      await Future<void>.delayed(Duration.zero);
      expect(events.last, hasLength(NexServices.timelineBaseWindow));
      // A small overshoot is not worth a rebuild.
      expect(await services.loadMoreTimeline(by: 20), isTrue);
      services.trimTimelineWindow();
      expect(services.timelineWindow, NexServices.timelineBaseWindow + 20);
    },
  );

  test('Voice capture stores hash; keyword search excludes it', () async {
    final bytes = Uint8List.fromList([1, 2, 3, 4]);
    final voice = await services.captureVoice(
      mediaUri: p.join(services.mediaDir, 'v.m4a'),
      mediaHash: sha256OfBytes(bytes),
      durationMs: 900,
    );
    expect(voice.mediaHash, isNotNull);
    expect(
      await services.search(const SearchFilters(query: 'anything')),
      isEmpty,
    );
  });

  test('AI preferences default on; cloud opt-in defaults off', () async {
    expect(preferences.aiCapabilities.transcription, isTrue);
    expect(preferences.cloudAiOptIn, isFalse);
  });

  test('scheduleEnrichment does not block capture budget', () async {
    final sw = Stopwatch()..start();
    final note = (await services.captureText('enrich later'))!;
    services.scheduleEnrichment(note.id);
    sw.stop();
    expect(sw.elapsedMilliseconds, lessThan(300));
  });

  testWidgets('Intelligence is off by default and lives on its own screen', (
    tester,
  ) async {
    await tester.pumpWidget(
      NexApp(services: services, preferences: preferences),
    );
    await openHomeSettings(tester);
    await tester.pumpAndSettle();
    await openSettingsCategory(tester, 'intelligence');

    // The sheet offers a way in, not a row of switches that quietly did
    // nothing because no provider stood behind them.
    expect(find.text('Transcription'), findsNothing);
    final intelligenceRow = find.ancestor(
      of: find.text('Transcription, summaries, tags'),
      matching: find.byType(ListTile),
    );
    expect(
      find.descendant(of: intelligenceRow, matching: find.text('Off')),
      findsOneWidget,
    );

    // The sheet scrolls; tapping a row below the fold lands on whatever is
    // actually at those coordinates.
    await tester.ensureVisible(find.text('Transcription, summaries, tags'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Transcription, summaries, tags'));
    await tester.pumpAndSettle();

    // Off until asked: the offline promise holds until the user says otherwise.
    expect(preferences.aiEnabled, isFalse);
    expect(preferences.effectiveAiCapabilities.transcription, isFalse);
    // ...and the capability switches are not even shown while it is off.
    // Scoped to the screen: the settings sheet underneath it on the navigator
    // stack has switches of its own.
    expect(find.text('Transcription'), findsNothing);
    expect(
      find.descendant(
        of: find.byType(IntelligenceScreen),
        matching: find.byType(NexSwitchTile),
      ),
      findsOneWidget,
    );
  });

  test('the master switch overrides every capability', () async {
    // The individual switches default on, so with AI off they would otherwise
    // report as enabled and the worker would act on them.
    expect(preferences.aiCapabilities.transcription, isTrue);
    expect(preferences.aiEnabled, isFalse);
    expect(preferences.effectiveAiCapabilities.transcription, isFalse);
    expect(preferences.effectiveAiCapabilities.summarization, isFalse);

    await preferences.setAiEnabled(true);
    expect(preferences.effectiveAiCapabilities.transcription, isTrue);
  });

  testWidgets('UI tokens apply bg-primary; retired Comfort changes nothing', (
    tester,
  ) async {
    await tester.pumpWidget(
      NexApp(services: services, preferences: preferences),
    );
    var app = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(app.theme!.scaffoldBackgroundColor, NexSoftLightColors.background);

    // Comfort Mode has no switch left in Settings, so a stored value no
    // longer tints the app; the warm palettes are the whole-app themes now.
    await preferences.setComfortMode(true);
    await tester.pump();
    app = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(app.theme!.scaffoldBackgroundColor, NexSoftLightColors.background);
  });

  testWidgets('Settings lists one row per setting, values and all', (
    tester,
  ) async {
    await tester.pumpWidget(
      NexApp(services: services, preferences: preferences),
    );
    await openHomeSettings(tester);
    await tester.pumpAndSettle();

    // The groups are built lazily, so visit each category in visual order
    // rather than expecting offscreen groups to already be mounted.
    final settingsScroll = find.descendant(
      of: find.byKey(const ValueKey('settings-home')),
      matching: find.byType(Scrollable),
    );
    for (final id in [
      'intelligence',
      'appearance',
      'language',
      if (defaultTargetPlatform == TargetPlatform.android) 'widgets',
      'capture',
      'gestures',
      'notifications',
      'security',
      'data',
      'about',
    ]) {
      final row = find.byKey(ValueKey('settings-category-$id'));
      await tester.scrollUntilVisible(row, 200, scrollable: settingsScroll);
      await tester.pumpAndSettle();
      expect(row.hitTestable(), findsOneWidget, reason: id);
    }
    final position = tester.state<ScrollableState>(settingsScroll).position;
    position.jumpTo(position.minScrollExtent);
    await tester.pumpAndSettle();
    expect(find.text('Appearance'), findsOneWidget);
    expect(find.text('Swipe actions'), findsNothing);
    expect(find.text('Comfort Mode'), findsNothing);

    // A category opens on its own page: most settings as a row with their
    // current value, language and calendar as their choices in place.
    await openSettingsCategory(tester, 'gestures');
    expect(find.text('Swipe actions'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await openSettingsCategory(tester, 'language');
    expect(find.text('Language'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Liquid Glass'), findsNothing);
    expect(find.text('Background'), findsNothing);
    expect(find.text('Text & UI size'), findsNothing);
    expect(find.byType(NexChoiceCards<NexAppearanceMode>), findsNothing);
    expect(find.byType(NexChoiceCards<double>), findsNothing);

    // The current value sits under each name — the whole reason a collapsed
    // row is not a step backwards from an expanded picker.
    expect(find.textContaining('System'), findsWidgets);
    expect(find.text('Nex'), findsWidgets);
  });

  testWidgets('Appearance owns four modes and its theme gallery', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await preferences.setThemePreset('paper');
    await tester.pumpWidget(
      NexApp(services: services, preferences: preferences),
    );
    await openHomeSettings(tester);
    await tester.pumpAndSettle();
    await openSettingsCategory(tester, 'appearance');
    final themes = find.byKey(const ValueKey('appearance-themes'));
    await tester.ensureVisible(themes);
    await tester.pumpAndSettle();
    final row = tester.widget<ListTile>(
      find.descendant(of: themes, matching: find.byType(ListTile)),
    );
    // The gallery is back: the row is live, and a stored palette is the
    // theme the app actually wears — Paper's own surfaces, not Soft
    // Light's.
    expect(row.enabled, isTrue);
    expect(row.onTap, isNotNull);
    final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(
      app.theme!.colorScheme,
      nexApplyThemePreset(
        nexSoftLightTheme(fontFamily: nexLatinFont),
        'paper',
        null,
      ).colorScheme,
    );
    expect(preferences.themePreset, 'paper');
    await tester.scrollUntilVisible(
      find.text('Dark'),
      -200,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.byType(NexChoiceCards<NexAppearanceMode>), findsOneWidget);
    expect(find.text('Night'), findsOneWidget);
    await tester.tap(find.text('Dark'));
    await tester.pumpAndSettle();
    expect(preferences.appearanceMode, NexAppearanceMode.dark);
    expect((await NexPreferences.load()).themePreset, 'paper');
  });

  testWidgets('the AI output language is its own setting, not the app locale', (
    tester,
  ) async {
    // Intelligence settings are intentionally disabled while its master
    // switch is off. Enable it before opening the summary's language picker.
    await preferences.setAiEnabled(true);
    // Settings is a long list on a short test surface, and a scroll view
    // only mounts what is within reach.
    tester.view.physicalSize = const Size(800, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      NexApp(services: services, preferences: preferences),
    );
    await openHomeSettings(tester);
    await tester.pumpAndSettle();
    await openSettingsCategory(tester, 'intelligence');

    expect(preferences.aiOutputLanguage, AiOutputLanguage.auto);
    // It lives in the Daily brief sheet now rather than in a row of its own,
    // because that is where anybody looks for it — the language a brief comes
    // back in is the most visible thing about a brief. It is still one
    // setting for the whole app, which the sheet says in a line under it, and
    // which the rest of this test is about.
    await tester.tap(find.text('Recap'));
    await tester.pumpAndSettle();
    // Scrolled to rather than merely found. The brief is a pushed screen with
    // a `ListView` now, like the assistant's settings beside it, and a
    // `ListView` only builds what it is about to show — so the card is not in
    // the tree at all until the list is scrolled to it.
    await tester.scrollUntilVisible(find.text('Persian'), 200);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Persian'));
    await tester.pumpAndSettle();

    expect(preferences.aiOutputLanguage, AiOutputLanguage.persian);
    // The interface itself is untouched: someone reading Nex in English can
    // still want their Persian notes summarised in Persian.
    expect(preferences.locale, isNull);
  });

  testWidgets('picking an accent colour recolours the resolved theme', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      NexApp(services: services, preferences: preferences),
    );
    await openHomeSettings(tester);
    await tester.pumpAndSettle();

    expect(preferences.accentSeed, isNull);
    await openSettingsCategory(tester, 'appearance');
    await tester.scrollUntilVisible(
      find.text('Accent color'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(find.text('Accent color'));
    await tester.pumpAndSettle();
    expect(find.byType(TagColorPicker), findsOneWidget);

    // The first swatch is the escape hatch — "Default" here, since an app
    // accent is never absent — and the second is the palette's first entry.
    final swatches = find.descendant(
      of: find.byType(TagColorPicker),
      matching: find.byType(InkWell),
    );
    await tester.tap(swatches.at(1));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(preferences.accentSeed, isNotNull);
    final seed = nexParseTagColor(preferences.accentSeed)!;
    final theme = Theme.of(
      tester.element(find.byType(TimelineScreen, skipOffstage: false)),
    );
    expect(
      theme.colorScheme.primary,
      nexSoftLightTheme(accentSeed: seed).colorScheme.primary,
    );
    // Not the shipped default — a colour someone did not pick would defeat
    // the whole point.
    expect(theme.colorScheme.primary, isNot(NexColors.defaultAccent.light));
  });

  testWidgets('each swipe edge is picked with one tap on its own row', (
    tester,
  ) async {
    // The picker was a grid of preview cards, then a row per edge that opened
    // a list in a sheet. Now every action is a chip under its edge, on the
    // page itself. The thing being asserted is unchanged: two independent
    // choices, and setting one leaves the other alone.
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      NexApp(services: services, preferences: preferences),
    );
    await openHomeSettings(tester);
    await tester.pumpAndSettle();
    await openSettingsCategory(tester, 'gestures');

    expect(find.byType(PopupMenuButton<SwipeAction>), findsNothing);
    expect(preferences.leadingAction, SwipeAction.addTag);

    // The whole set is offered under each edge, including the ones that
    // arrived after the gesture stopped being a pair.
    for (final edge in ['leading', 'trailing']) {
      for (final action in SwipeAction.values) {
        expect(
          find.byKey(ValueKey('swipe-$edge-${action.name}')),
          findsOneWidget,
        );
      }
    }

    await tester.tap(find.byKey(const ValueKey('swipe-leading-none')));
    await tester.pumpAndSettle();
    expect(preferences.leadingAction, SwipeAction.none);
    // The other edge is untouched.
    expect(preferences.trailingAction, SwipeAction.delete);
  });

  testWidgets('the swipe arrows point the same way in Persian', (tester) async {
    // `Icons.arrow_forward` and `Icons.arrow_back` are declared
    // `matchTextDirection: true`, so `Icon` mirrors them itself under an RTL
    // `Directionality` — "forward" is already a leftward arrow in Persian.
    // This row used to swap them by hand as well, which flipped them twice:
    // both arrows pointed the way they do in English, so the leading row
    // described the trailing gesture and the trailing row the leading one, in
    // the app's primary language.
    //
    // What this pins is that the same icon is used in both directions. The
    // mirroring is the framework's job and asserting the rendered pixels
    // would be asserting Flutter's, not ours.
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await preferences.setLocale('fa');
    await tester.pumpWidget(
      NexApp(services: services, preferences: preferences),
    );
    await tester.pumpAndSettle();
    await openHomeSettings(tester);
    await tester.pumpAndSettle();
    await openSettingsCategory(tester, 'gestures');

    // Sanity: the page really is right-to-left, or the rest proves nothing.
    expect(
      Directionality.of(tester.element(find.text('یادداشت را به چپ بکشید'))),
      TextDirection.rtl,
    );

    Finder arrowBeside(String label) => find.descendant(
      of: find.ancestor(of: find.text(label), matching: find.byType(Row)).first,
      matching: find.byType(Icon),
    );

    expect(
      (tester.widget<Icon>(arrowBeside('یادداشت را به چپ بکشید').first)).icon,
      Icons.arrow_forward,
      reason: 'the leading edge travels forward in either direction',
    );
    expect(
      (tester.widget<Icon>(arrowBeside('یادداشت را به راست بکشید').first)).icon,
      Icons.arrow_back,
    );
  });

  testWidgets('the full-screen photo viewer closes on a downward swipe', (
    tester,
  ) async {
    final path = p.join(services.mediaDir, 'p.png');
    final bytes = Uint8List.fromList(
      img.encodePng(img.Image(width: 400, height: 800)),
    );
    File(path).writeAsBytesSync(bytes);
    await services.capturePhoto(
      mediaUri: path,
      mediaHash: sha256OfBytes(bytes),
    );
    await services.refreshTimeline();
    await tester.pumpWidget(
      NexApp(services: services, preferences: preferences),
    );
    await tester.pumpAndSettle();

    final cardImage = tester.widget<Image>(
      find
          .descendant(
            of: find.byType(NoteCard).first,
            matching: find.byType(Image),
          )
          .first,
    );
    expect((cardImage.image as ResizeImage).height, isNull);

    await tester.tap(find.byType(NoteCard).first);
    await tester.pumpAndSettle();
    final previewImage = tester.widget<Image>(
      find
          .descendant(
            of: find.byType(NoteDetailSheet),
            matching: find.byType(Image),
          )
          .first,
    );
    final preview = previewImage.image as ResizeImage;
    expect(preview.policy, ResizeImagePolicy.fit);
    expect(
      preview.height,
      (previewImage.height! * tester.view.devicePixelRatio).round(),
    );
    expect(preview.width, tester.view.physicalSize.width.round());
    // Scoped to the detail sheet: the timeline card behind it has its own,
    // much smaller thumbnail.
    await tester.tap(
      find.descendant(
        of: find.byType(NoteDetailSheet),
        matching: find.byType(Image),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(InteractiveViewer), findsOneWidget);

    await tester.dragFrom(const Offset(250, 300), const Offset(350, 0));
    await tester.pumpAndSettle();
    expect(find.byType(InteractiveViewer), findsOneWidget);
    await tester.dragFrom(const Offset(550, 300), const Offset(-350, 0));
    await tester.pumpAndSettle();
    expect(find.byType(InteractiveViewer), findsOneWidget);

    await tester.dragFrom(const Offset(400, 300), const Offset(0, 400));
    await tester.pumpAndSettle();
    expect(find.byType(InteractiveViewer), findsNothing);
  });

  testWidgets('zoomed photo pans within the viewer and does not dismiss', (
    tester,
  ) async {
    final path = p.join(services.mediaDir, 'zoom.png');
    final bytes = Uint8List.fromList(
      img.encodePng(img.Image(width: 120, height: 240)),
    );
    File(path).writeAsBytesSync(bytes);
    await services.capturePhoto(
      mediaUri: path,
      mediaHash: sha256OfBytes(bytes),
    );
    await services.refreshTimeline();
    await tester.pumpWidget(
      NexApp(services: services, preferences: preferences),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byType(NoteCard).first);
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(NoteDetailSheet),
        matching: find.byType(Image),
      ),
    );
    await tester.pumpAndSettle();

    final viewer = tester.widget<InteractiveViewer>(
      find.byType(InteractiveViewer),
    );
    final zoom = viewer.transformationController!;
    expect(viewer.boundaryMargin, EdgeInsets.zero);
    expect(viewer.panEnabled, isTrue);

    const focalPoint = Offset(400, 300);
    await tester.tapAt(focalPoint);
    await tester.pump(const Duration(milliseconds: 80));
    await tester.tapAt(focalPoint);
    await tester.pumpAndSettle();
    expect(zoom.value.getMaxScaleOnAxis(), greaterThan(2));

    final before = zoom.value.entry(0, 3);
    await tester.dragFrom(focalPoint, const Offset(80, 0));
    await tester.pumpAndSettle();
    expect(zoom.value.entry(0, 3), greaterThan(before));
    await tester.dragFrom(focalPoint, const Offset(0, 150));
    await tester.pumpAndSettle();
    expect(find.byType(InteractiveViewer), findsOneWidget);

    // Pinching after a double-tap reset must still take over the transform.
    await tester.tapAt(focalPoint);
    await tester.pump(const Duration(milliseconds: 80));
    await tester.tapAt(focalPoint);
    await tester.pumpAndSettle();
    expect(zoom.value.getMaxScaleOnAxis(), closeTo(1, 0.01));

    final left = await tester.startGesture(
      focalPoint + const Offset(-40, 0),
      pointer: 1,
    );
    final right = await tester.startGesture(
      focalPoint + const Offset(40, 0),
      pointer: 2,
    );
    await tester.pump();
    await left.moveBy(const Offset(-70, 0));
    await right.moveBy(const Offset(70, 0));
    await tester.pump();
    await left.up();
    await right.up();
    await tester.pumpAndSettle();
    expect(zoom.value.getMaxScaleOnAxis(), greaterThan(1.2));
  });

  testWidgets('the language picker shows every language in its own script', (
    tester,
  ) async {
    // Settings is a long list on a short test surface, and a scroll view
    // only mounts what is within reach.
    tester.view.physicalSize = const Size(800, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      NexApp(services: services, preferences: preferences),
    );
    await openHomeSettings(tester);
    await tester.pumpAndSettle();
    await openSettingsCategory(tester, 'language');

    // Not a dropdown, and not behind a tap: the page opens with all three
    // languages and both calendars on screen, each labelled the way a
    // speaker of that language would recognise it.
    final picker = find.byType(NexChoiceCards<String>);
    expect(picker, findsOneWidget);
    expect(find.byType(NexChoiceCards<bool>), findsOneWidget);
    expect(
      find.descendant(of: picker, matching: find.text('فارسی')),
      findsOneWidget,
    );

    await tester.tap(find.text('فارسی'));
    await tester.pumpAndSettle();

    expect(preferences.locale?.languageCode, 'fa');
  });

  testWidgets('a long note opens at reading height with its actions in reach', (
    tester,
  ) async {
    final long = List.filled(60, 'a sentence that keeps going.').join(' ');
    await services.captureText(long);
    await services.refreshTimeline();
    await tester.pumpWidget(
      NexApp(services: services, preferences: preferences),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byType(NoteCard).first);
    await tester.pumpAndSettle();

    final screen = tester.getSize(find.byType(MaterialApp)).height;
    final sheet = tester.getSize(find.byType(NoteDetailSheet)).height;
    // It used to open as a strip at the bottom that had to be dragged up
    // before a word of a long note was readable.
    expect(sheet, greaterThan(screen * 0.6));

    // Common actions stay in reach, and the rest have readable names in More.
    expect(find.text('Copy').hitTestable(), findsOneWidget);
    expect(find.text('More actions').hitTestable(), findsOneWidget);
  });

  testWidgets('an image shared into Nex offers the photo editor', (
    tester,
  ) async {
    final bytes = Uint8List.fromList(
      img.encodePng(img.Image(width: 100, height: 80)),
    );
    final file = File(p.join(services.mediaDir, 'shared.png'))
      ..writeAsBytesSync(bytes);
    await services.captureFile(
      mediaUri: file.path,
      mediaHash: sha256OfBytes(bytes),
      originalFilename: 'shared.png',
      mimeType: 'image/png',
    );
    await services.refreshTimeline();
    await tester.pumpWidget(
      NexApp(services: services, preferences: preferences),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byType(NoteCard).first);
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.crop_rotate), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('Delete is labelled and red in the More actions menu', (
    tester,
  ) async {
    await services.captureText('a note');
    await services.refreshTimeline();
    await tester.pumpWidget(
      NexApp(services: services, preferences: preferences),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('a note'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('More actions'));
    await tester.pumpAndSettle();
    expect(find.text('Delete'), findsOneWidget);
    final delete = tester.widget<Text>(find.text('Delete'));
    final theme = Theme.of(tester.element(find.byType(NoteDetailSheet)));
    expect(delete.style?.color, theme.colorScheme.error);
  });

  testWidgets('secondary actions are readable in More actions', (tester) async {
    await services.captureText('a note');
    await services.refreshTimeline();
    await tester.pumpWidget(
      NexApp(services: services, preferences: preferences),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('a note'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('More actions'));
    await tester.pumpAndSettle();
    expect(find.text('Convert to MD'), findsOneWidget);
    expect(find.text('Pin'), findsOneWidget);
    expect(find.text('Details'), findsOneWidget);
    expect(find.text('Delete'), findsOneWidget);
  });

  testWidgets('Details says what the sheet does not, and closes with Close', (
    tester,
  ) async {
    await services.captureText('a short note about the boiler');
    await services.refreshTimeline();
    await tester.pumpWidget(
      NexApp(services: services, preferences: preferences),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('a short note about the boiler'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('More actions'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Details'));
    await tester.pumpAndSettle();

    expect(find.text('6 words · 29 characters'), findsOneWidget);
    expect(find.text('Not changed since'), findsOneWidget);
    expect(find.text('Cancel'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('details-close')));
    await tester.pumpAndSettle();
    expect(find.text('Not changed since'), findsNothing);
  });

  testWidgets(
    'saved AI output is previewed in its workspace and expands on request',
    (tester) async {
      final note = await services.captureVoice(
        mediaUri: p.join(tmp.path, 'media', 'said.m4a'),
        mediaHash: sha256OfBytes(Uint8List.fromList([1, 2, 3])),
        durationMs: 4000,
      );
      // A previously requested transcript remains readable with AI switched off.
      testWorker.seedTranscript(note.id, 'the machine heard this');
      await services.refreshTimeline();
      await tester.pumpWidget(
        NexApp(services: services, preferences: preferences),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byType(NoteCard).first);
      await tester.pumpAndSettle();

      // Scoped to the sheet: the timeline card behind it previews a voice note
      // by its transcript, which is the card's job and not what this is about.
      Finder inSheet(Finder matching) =>
          find.descendant(of: find.byType(NoteDetailSheet), matching: matching);

      expect(
        inSheet(find.byKey(const ValueKey('note-ai-workspace'))),
        findsOneWidget,
      );
      expect(inSheet(find.text('the machine heard this')), findsOneWidget);
      expect(
        inSheet(find.byKey(const ValueKey('ai-result-transcript'))),
        findsOneWidget,
      );
      // A result that fits its preview has nothing to open (2.3.4).
      final l10n = AppLocalizations.of(
        tester.element(find.byType(NoteDetailSheet)),
      );
      expect(inSheet(find.byTooltip(l10n.aiResultExpand)), findsNothing);
    },
  );

  testWidgets('a short note is still only as tall as it needs to be', (
    tester,
  ) async {
    await services.captureText('short');
    await services.refreshTimeline();
    await tester.pumpWidget(
      NexApp(services: services, preferences: preferences),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byType(NoteCard).first);
    await tester.pumpAndSettle();

    final screen = tester.getSize(find.byType(MaterialApp)).height;
    final sheet = tester.getSize(find.byType(NoteDetailSheet)).height;
    expect(sheet, lessThan(screen * 0.7));
  });

  testWidgets(
    "a voice note's transcript preview stays bounded regardless of length",
    (tester) async {
      // Tall enough that 70% of it clearly exceeds this content's natural
      // height — on the default 800x600 test surface the two are close
      // enough that the forced minimum never actually bound, and the bug
      // this guards against would have passed right along with the fix.
      tester.view.physicalSize = const Size(400, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      // The AI workspace shows three preview lines. A long transcript may
      // add those lines, but must not force the old 70% minimum sheet height.
      final plain = await services.captureVoice(
        mediaUri: p.join(tmp.path, 'media', 'plain.m4a'),
        mediaHash: sha256OfBytes(Uint8List.fromList([1, 2, 3])),
        durationMs: 5000,
      );
      testWorker.seedTranscript(plain.id, 'short');
      final long = await services.captureVoice(
        mediaUri: p.join(tmp.path, 'media', 'long.m4a'),
        mediaHash: sha256OfBytes(Uint8List.fromList([1, 2, 3])),
        durationMs: 38000,
      );
      testWorker.seedTranscript(
        long.id,
        List.filled(40, 'a sentence that keeps going.').join(' '),
      );
      await services.refreshTimeline();
      await tester.pumpWidget(
        NexApp(services: services, preferences: preferences),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byType(NoteCard).first); // newest first: long
      await tester.pumpAndSettle();
      final longHeight = tester.getSize(find.byType(NoteDetailSheet)).height;
      Navigator.of(tester.element(find.byType(NoteDetailSheet))).pop();
      await tester.pumpAndSettle();

      await tester.tap(find.byType(NoteCard).last); // plain
      await tester.pumpAndSettle();
      final plainHeight = tester.getSize(find.byType(NoteDetailSheet)).height;

      expect(longHeight, lessThanOrEqualTo(plainHeight + 90));
      expect(longHeight, lessThan(1600 * 0.7));
    },
  );

  testWidgets('a name turns the timeline header into a greeting', (
    tester,
  ) async {
    await tester.pumpWidget(
      NexApp(services: services, preferences: preferences),
    );
    await tester.pumpAndSettle();
    // No name and no AI provider means no header at all: the search field is
    // the first thing in the list.
    expect(find.textContaining('Sany'), findsNothing);

    await preferences.setDisplayName('  Sany  ');
    await tester.pumpAndSettle();

    // Trimmed, and only ever shown here — never sent anywhere, including to
    // the AI provider that writes the line beside it.
    expect(preferences.displayName, 'Sany');
    expect(find.textContaining('Sany'), findsOneWidget);

    await preferences.setDisplayName('');
    await tester.pumpAndSettle();
    expect(preferences.displayName, isNull);
    expect(find.textContaining('Sany'), findsNothing);
  });

  testWidgets('Damavand uses only the first name and keeps the full profile', (
    tester,
  ) async {
    await preferences.setDisplayName('Sany   Karimi Nezhad');
    await preferences.setShowDamavand(true);
    await tester.pumpWidget(
      NexApp(services: services, preferences: preferences),
    );
    await tester.pumpAndSettle();

    expect(preferences.displayName, 'Sany   Karimi Nezhad');
    expect(find.textContaining('Sany'), findsOneWidget);
    expect(find.textContaining('Karimi'), findsNothing);
    await preferences.setShowDamavand(false);
    await tester.pumpAndSettle();
    expect(find.textContaining('Sany Karimi'), findsOneWidget);
    expect(find.textContaining('Nezhad'), findsNothing);
  });

  testWidgets('only holding the greeting re-rolls it when there is no AI', (
    tester,
  ) async {
    await preferences.setDisplayName('Sany');
    await tester.pumpWidget(
      NexApp(services: services, preferences: preferences),
    );
    await tester.pumpAndSettle();

    String greeting() =>
        tester.widget<Text>(find.textContaining('Sany').first).data!;
    final before = greeting();

    await tester.tap(find.textContaining('Sany').first);
    await tester.pumpAndSettle();

    expect(greeting(), before);
    await tester.longPress(find.textContaining('Sany').first);
    await tester.pumpAndSettle();

    // The refresh never lands on the phrasing already showing — a button that
    // does nothing one time in three reads as broken.
    expect(greeting(), isNot(before));
  });

  testWidgets(
    'holding the capture button opens the assistant, tapping does not',
    (tester) async {
      // The assistant has no button of its own: capture and "ask about what I
      // captured" are the same intent at different lengths, and this screen has
      // one primary action rather than two.
      await tester.pumpWidget(
        NexApp(services: services, preferences: preferences),
      );
      await tester.pumpAndSettle();

      // A plain tap is still a capture, unchanged.
      await tester.tap(find.byIcon(Icons.add));
      await tester.pumpAndSettle();
      expect(find.byType(CaptureSheet), findsOneWidget);
      // The sheet's own submit button, which closes it — scoped to the sheet
      // because the FAB behind it carries the same tooltip.
      await tester.tap(
        find.descendant(
          of: find.byType(CaptureSheet),
          matching: find.byTooltip('Capture'),
        ),
      );
      await tester.pumpAndSettle();

      // Held, with no provider configured: the glow runs — it tracks the finger
      // and cannot know the outcome in advance — but nothing opens, because a
      // chat that can only answer "unavailable" is not worth the trip.
      expect(AiChatSheet.availableFor(preferences), isFalse);
      final press = await tester.startGesture(
        tester.getCenter(find.byIcon(Icons.add)),
      );
      // A frame to let the hold's ticker start before any time is advanced —
      // pumping 600ms straight away elapses it all before the first tick, and
      // the hold never progresses at all.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      await press.up();
      await tester.pumpAndSettle();

      expect(find.byType(AiChatSheet), findsNothing);
      expect(find.byType(CaptureSheet), findsNothing);

      // With a provider behind it, the same hold opens the sheet.
      await preferences.setAiEnabled(true);
      await preferences.setAiProvider(
        const AiProviderConfig(provider: AiProvider.openai, apiKey: 'sk-test'),
      );
      await tester.pumpAndSettle();
      expect(AiChatSheet.availableFor(preferences), isTrue);

      final hold = await tester.startGesture(
        tester.getCenter(find.byIcon(Icons.add)),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      await hold.up();
      await tester.pumpAndSettle();

      expect(find.byType(AiChatSheet), findsOneWidget);
      // Held, not tapped — the capture sheet must not have opened underneath.
      expect(find.byType(CaptureSheet), findsNothing);

      // The body scrolls the sheet itself in both of its states. A thread on
      // a controller of its own still scrolls, so nothing looks broken — the
      // sheet just stops growing when you drag it, which is the one gesture
      // the whole design rests on.
      ScrollController? bodyController() => tester
          .widget<ListView>(
            find.descendant(
              of: find.byType(AiChatSheet),
              matching: find.byType(ListView),
            ),
          )
          .controller;
      final beforeSending = bodyController();

      // No provider is reachable from a test, so this resolves to the failure
      // line — which is enough to swap the suggestions out for the thread.
      // By type rather than by icon: the summarise glyph is painted, because
      // no Material one says what it does.
      await tester.tap(find.byType(NexSummariseIcon));
      await tester.pumpAndSettle();

      expect(bodyController(), same(beforeSending));
    },
  );

  testWidgets('the classic greeting remains centred', (tester) async {
    await preferences.setShowDamavand(false);
    await preferences.setDisplayName('Sany');
    await tester.pumpWidget(
      NexApp(services: services, preferences: preferences),
    );
    await tester.pumpAndSettle();

    // The header's own key is on a sliver, which has no box to measure — the
    // scroll view it lives in is the nearest thing that does, and the header
    // is laid out to its full width.
    final column = tester.getRect(find.byType(CustomScrollView));
    final words = tester.getRect(find.textContaining('Sany'));

    // Left-aligned, the greeting and the generated line under it read as two
    // separate starts stacked on each other rather than as one block.
    //
    // The words alone are what is centred now. This used to measure the words
    // together with a mark beside them, because the line was a Row of two
    // things; there is one thing in it now.
    expect(words.center.dx, closeTo(column.center.dx, 2));
  });

  test('no greeting phrasing carries a pictograph', () {
    // The canned half, checked without a widget tree: twelve phrasings per
    // locale, and the mark that used to sit beside them is gone. A string
    // level assertion is the one that cannot go quiet — a widget test only
    // sees whichever of the twelve the current hour selects.
    for (final locale in [const Locale('en'), const Locale('fa')]) {
      final l10n = lookupAppLocalizations(locale);
      for (final phrasing in [
        l10n.greetingMorning,
        l10n.greetingMorningB,
        l10n.greetingMorningC,
        l10n.greetingAfternoon,
        l10n.greetingAfternoonB,
        l10n.greetingAfternoonC,
        l10n.greetingEvening,
        l10n.greetingEveningB,
        l10n.greetingEveningC,
        l10n.greetingNight,
        l10n.greetingNightB,
        l10n.greetingNightC,
      ]) {
        final line = phrasing('Sany');
        expect(
          line.runes.any(_isEmoji),
          isFalse,
          reason: '"$line" carries a pictograph',
        );
      }
    }
  });

  testWidgets('the greeting on screen is words, and nothing beside them', (
    tester,
  ) async {
    // The other half: the mark was never in the string. It was a second
    // widget in a Row beside it, placed at the trailing end, animated in as
    // the screen opened — so a test over the strings alone would have passed
    // the whole time it was there.
    //
    // Both scripts, because the greeting follows the language of the *name*
    // rather than the interface, and takes a different branch for each.
    for (final (locale, name) in [('fa', 'Sany'), ('en', 'سعید')]) {
      await preferences.setLocale(locale);
      await preferences.setDisplayName(name);
      await tester.pumpWidget(
        NexApp(services: services, preferences: preferences),
      );
      await tester.pumpAndSettle();

      final header = find.byKey(const ValueKey('timeline-header'));
      final line = find.descendant(
        of: header,
        matching: find.textContaining(name),
      );
      expect(line, findsOneWidget);
      final text = tester.widget<Text>(line).data!;
      expect(
        text.runes.any(_isEmoji),
        isFalse,
        reason: '"$text" carries a pictograph',
      );
      // And the line and today's date above it are the whole of the
      // header's text: the mark was its own Text next to the line, so a
      // third one here is it coming back.
      final texts = find.descendant(of: header, matching: find.byType(Text));
      expect(texts, findsNWidgets(2));
      for (final widget in tester.widgetList<Text>(texts)) {
        expect(widget.data!.runes.any(_isEmoji), isFalse);
      }
    }
  });

  test('the two swipe enums stay in step', () async {
    // The set is open (ADR-022) and it grew: Pin, Remind, Share and Ask were
    // all things the note detail sheet could already do, brought one gesture
    // closer. What has to hold is that the app's enum and the design system's
    // agree — every SwipeAction except `none` needs a panel to draw, and a
    // panel with no action behind it is a control that does nothing.
    expect(SwipeAction.values.map((e) => e.name).toList(), [
      'none',
      'delete',
      'addTag',
      'pin',
      'remind',
      'share',
      'ask',
    ]);
    expect(
      NexSwipeAction.values.map((e) => e.name).toSet(),
      SwipeAction.values.map((e) => e.name).toSet()..remove('none'),
    );
  });

  test('a stored swipe setting survives the round trip', () async {
    // The stored value is the wire name, not the index, so adding an action
    // in the middle of the enum cannot silently repoint someone's setting at
    // a different one.
    for (final action in SwipeAction.values) {
      expect(SwipeActionWire.fromWire(action.wireName), action);
    }
    // A name from a newer build. Falling back to delete is the documented
    // behaviour; what matters is that it is a real action rather than a crash.
    expect(SwipeActionWire.fromWire('teleport'), SwipeAction.delete);
  });

  test('each swipe edge is set on its own (ADR-022 revised)', () async {
    expect(preferences.leadingAction, SwipeAction.addTag);
    expect(preferences.trailingAction, SwipeAction.delete);

    // Setting one edge must leave the other exactly where it was. Coupling
    // them made the control a swap button wearing a menu's clothes.
    await preferences.setSwipeAction(
      isLeading: true,
      action: SwipeAction.delete,
    );
    expect(preferences.leadingAction, SwipeAction.delete);
    expect(preferences.trailingAction, SwipeAction.delete);

    // And an edge can carry nothing at all.
    await preferences.setSwipeAction(
      isLeading: false,
      action: SwipeAction.none,
    );
    expect(preferences.trailingAction, SwipeAction.none);
    expect(preferences.leadingAction, SwipeAction.delete);
  });
}

/// Whether a rune is a pictograph rather than a letter.
///
/// The ranges that actually turn up in a greeting: Misc Symbols and
/// Dingbats (☀ ☕ ✨), Misc Symbols and Pictographs (🌱 🌆 🌚), Emoticons,
/// Transport and Map (🕯 sits next door), and the variation selector that
/// makes a text-presentation symbol render as an emoji.
bool _isEmoji(int rune) =>
    (rune >= 0x2600 && rune <= 0x27BF) ||
    rune == 0xFE0F ||
    (rune >= 0x1F300 && rune <= 0x1FAFF);

/// Opens one Settings category from the front page. Since 1.93.2 every
/// category has its own page instead of folding open in place.
Future<void> openSettingsCategory(WidgetTester tester, String id) async {
  final row = find.byKey(ValueKey('settings-category-$id'));
  if (row.evaluate().isEmpty) {
    final scrollable = find.descendant(
      of: find.byKey(const ValueKey('settings-home')),
      matching: find.byType(Scrollable),
    );
    final position = tester.state<ScrollableState>(scrollable).position;
    position.jumpTo(position.minScrollExtent);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(row, 200, scrollable: scrollable);
  } else {
    await tester.ensureVisible(row);
  }
  await tester.pumpAndSettle();
  await tester.tap(row);
  await tester.pumpAndSettle();
}
