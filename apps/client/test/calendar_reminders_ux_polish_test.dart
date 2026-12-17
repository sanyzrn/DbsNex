import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:nex_client/l10n/app_localizations.dart';
import 'package:nex_client/platform/backup_policy.dart';
import 'package:nex_client/platform/editor_drafts.dart';
import 'package:nex_client/platform/nex_services.dart';
import 'package:nex_client/screens/note_detail_sheet.dart';
import 'package:nex_client/widgets/commitments_sheet.dart';
import 'package:nex_client/widgets/due_label.dart';
import 'package:nex_client/widgets/nex_banner.dart';
import 'package:nex_client/widgets/nex_paragraph_editor.dart';
import 'package:nex_client/widgets/nex_time_picker.dart';
import 'package:nex_client/widgets/note_editor_sheet.dart';
import 'package:nex_client/widgets/photo_viewer.dart';
import 'package:nex_client/widgets/recurring_calendar.dart';
import 'package:nex_client/widgets/reminder_wheel.dart';
import 'package:nex_core/nex_core.dart';
import 'package:nex_ui/nex_ui.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

import 'support/in_process_db.dart';
import 'support/nex_harness.dart';

class _FailingCaptionDb extends InProcessDb {
  _FailingCaptionDb({required super.dbPath, required super.deviceId});

  bool failCaption = true;

  @override
  Future<void> setCaption(String id, String caption) async {
    if (failCaption) throw StateError('simulated caption save error');
    return super.setCaption(id, caption);
  }

  @override
  Future<void> attachmentSetCaption(String id, String? caption) async {
    if (failCaption) throw StateError('simulated attachment caption error');
    return super.attachmentSetCaption(id, caption);
  }
}

void main() {
  testWidgets(
    'note and attachment caption drafts survive save failure and clear on success',
    (tester) async {
      tester.view.physicalSize = const Size(420, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final h = await NexTestHarness.create(name: 'nex_caption_draft_');
      addTearDown(h.dispose);
      h.preferences.editorDrafts = EditorDrafts(p.join(h.root.path, 'drafts'));
      final failingDb = _FailingCaptionDb(
        dbPath: p.join(h.root.path, 'failing.sqlite'),
        deviceId: 'test',
      );
      final services = NexServices.forTest(
        worker: failingDb,
        deviceId: 'test',
        preferences: h.preferences,
        backupPolicy: BackupPolicy(await SharedPreferences.getInstance()),
        dbPath: p.join(h.root.path, 'failing.sqlite'),
        mediaDir: h.mediaDir,
        backupDir: h.backupDir,
      );
      addTearDown(services.dispose);

      late Note note;
      late NoteAttachment attachment;
      await tester.runAsync(() async {
        note = (await services.captureText('Photo caption test'))!;
        attachment = (await services.attachBytes(
          note.id,
          Uint8List.fromList([1, 2, 3, 4]),
          kind: AttachmentKind.file,
          extension: '.txt',
        ))!;
      });

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('en'),
          theme: nexLightTheme(),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: true),
            child: child!,
          ),
          home: Scaffold(
            body: NoteDetailSheet(
              services: services,
              preferences: h.preferences,
              noteId: note.id,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final l10n = AppLocalizations.of(
        tester.element(find.byType(NoteDetailSheet)),
      );

      // 1) Note caption save fails -> draft stays and restores on reopen.
      await tester.tap(find.byKey(const ValueKey('detail-caption-add')));
      await tester.pumpAndSettle();
      var field = find.descendant(
        of: find.byType(NoteEditorSheet),
        matching: find.byType(NexParagraphEditor),
      );
      tester
          .widget<NexParagraphEditor>(field)
          .controller
          .value = const TextEditingValue(
        text: 'Unsaved note caption',
        selection: TextSelection.collapsed(offset: 20),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip(l10n.save));
      await tester.pumpAndSettle();

      expect(
        h.preferences.editorDrafts?.read('caption-${note.id}')?['text'],
        'Unsaved note caption',
      );
      expect(find.text(l10n.captureFailed), findsOneWidget);

      // Reopen caption editor -> recovered draft appears, and succeeding clears it.
      failingDb.failCaption = false;
      await tester.tap(find.byKey(const ValueKey('detail-caption-add')));
      await tester.pumpAndSettle();
      field = find.descendant(
        of: find.byType(NoteEditorSheet),
        matching: find.byType(NexParagraphEditor),
      );
      expect(
        tester.widget<NexParagraphEditor>(field).controller.text,
        'Unsaved note caption',
      );
      await tester.tap(find.byTooltip(l10n.save));
      await tester.pumpAndSettle();
      expect(h.preferences.editorDrafts?.read('caption-${note.id}'), isNull);

      // 2) Attachment caption save fails -> draft stays and restores on reopen.
      failingDb.failCaption = true;
      await tester.longPress(
        find.byKey(ValueKey('attachment-${attachment.id}')),
      );
      await tester.pumpAndSettle();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('attachment-caption')));
      await tester.pumpAndSettle();
      field = find.descendant(
        of: find.byType(NoteEditorSheet),
        matching: find.byType(NexParagraphEditor),
      );
      tester
          .widget<NexParagraphEditor>(field)
          .controller
          .value = const TextEditingValue(
        text: 'Unsaved attachment caption',
        selection: TextSelection.collapsed(offset: 26),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip(l10n.save));
      await tester.pumpAndSettle();

      expect(
        h.preferences.editorDrafts?.read('caption-${attachment.id}')?['text'],
        'Unsaved attachment caption',
      );

      failingDb.failCaption = false;
      await tester.longPress(
        find.byKey(ValueKey('attachment-${attachment.id}')),
      );
      await tester.pumpAndSettle();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('attachment-caption')));
      await tester.pumpAndSettle();
      field = find.descendant(
        of: find.byType(NoteEditorSheet),
        matching: find.byType(NexParagraphEditor),
      );
      expect(
        tester.widget<NexParagraphEditor>(field).controller.text,
        'Unsaved attachment caption',
      );
      await tester.tap(find.byTooltip(l10n.save));
      await tester.pumpAndSettle();
      expect(
        h.preferences.editorDrafts?.read('caption-${attachment.id}'),
        isNull,
      );
      await tester.pump(const Duration(seconds: 7));
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'truncated JPEG with valid magic header is rejected before gallery and handled cleanly in viewer',
    (tester) async {
      nexHideBanner();
      final h = await NexTestHarness.create(name: 'nex_trunc_gallery_');
      addTearDown(h.dispose);

      // Valid JPEG SOI + APP0 header followed by truncated garbage.
      final truncatedJpeg = Uint8List.fromList([
        0xFF,
        0xD8,
        0xFF,
        0xE0,
        0x00,
        0x10,
        0x4A,
        0x46,
        0x49,
        0x46,
        0x00,
        0x01,
        0x01,
        0x00,
        0x00,
        0x01,
      ]);
      final validPng = Uint8List.fromList(
        img.encodePng(img.Image(width: 24, height: 24)),
      );

      late Note note;
      late NoteAttachment broken;
      late NoteAttachment healthy;
      await tester.runAsync(() async {
        note = (await h.services.captureText('gallery edge test'))!;
        broken = (await h.services.attachBytes(
          note.id,
          truncatedJpeg,
          kind: AttachmentKind.photo,
          extension: '.jpg',
        ))!;
        healthy = (await h.services.attachBytes(
          note.id,
          validPng,
          kind: AttachmentKind.photo,
          extension: '.png',
        ))!;
      });

      await tester.runAsync(() async {
        await tester.pumpWidget(
          MaterialApp(
            locale: const Locale('en'),
            theme: nexLightTheme(),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: NoteDetailSheet(
                services: h.services,
                preferences: h.preferences,
                noteId: note.id,
              ),
            ),
          ),
        );
        for (var i = 0; i < 8; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 30));
          await tester.pump();
        }
      });
      await tester.pumpAndSettle();
      final l10n = AppLocalizations.of(
        tester.element(find.byType(NoteDetailSheet)),
      );

      // Tapping the truncated JPEG shows mediaUnavailable and never opens gallery.
      await tester.runAsync(() async {
        await tester.tap(find.byKey(ValueKey('attachment-${broken.id}')));
        await Future<void>.delayed(const Duration(milliseconds: 120));
      });
      await tester.pumpAndSettle();
      expect(find.text(l10n.mediaUnavailable), findsOneWidget);
      expect(find.byType(NexPhotoGallery), findsNothing);

      // Tapping the healthy sibling opens gallery with ONLY the healthy photo.
      await tester.runAsync(() async {
        await tester.tap(find.byKey(ValueKey('attachment-${healthy.id}')));
        await Future<void>.delayed(const Duration(milliseconds: 150));
      });
      await tester.pumpAndSettle();
      expect(find.byType(NexPhotoGallery), findsOneWidget);
      expect(
        tester.widget<NexPhotoGallery>(find.byType(NexPhotoGallery)).photos,
        hasLength(1),
      );

      // If a truncated photo still reaches NexPhotoGallery directly, it renders
      // localized mediaUnavailable and disables zoom on the failed page.
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
      final truncPath = p.join(h.mediaDir, 'direct-trunc.jpg');
      File(truncPath).writeAsBytesSync(truncatedJpeg);
      await tester.runAsync(() async {
        await tester.pumpWidget(
          MaterialApp(
            locale: const Locale('en'),
            theme: nexLightTheme(),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: NexPhotoGallery(photos: [NexGalleryPhoto(truncPath)]),
          ),
        );
        for (var i = 0; i < 8; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 30));
          await tester.pump();
        }
      });
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.broken_image_outlined), findsOneWidget);
      expect(find.text(l10n.mediaUnavailable), findsOneWidget);
      final viewer = tester.widget<InteractiveViewer>(
        find.byType(InteractiveViewer),
      );
      expect(viewer.scaleEnabled, isFalse);
      await tester.pump(const Duration(seconds: 7));
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
    },
  );

  testWidgets('nexDueCardDescription honors Solar Hijri calendar in Persian', (
    tester,
  ) async {
    final due = DateTime(2026, 4, 14, 10, 30); // 25 Farvardin 1405
    late String solarLabel;
    late String gregorianLabel;
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('fa'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) {
            solarLabel = nexDueCardDescription(
              context,
              due,
              NoteRepeat.once,
              solarCalendar: true,
            );
            gregorianLabel = nexDueCardDescription(
              context,
              due,
              NoteRepeat.once,
              solarCalendar: false,
            );
            return const SizedBox.shrink();
          },
        ),
      ),
    );
    expect(solarLabel, contains('۱۴۰۵/۰۱/۲۵'));
    expect(gregorianLabel, isNot(contains('۱۴۰۵')));
  });

  testWidgets(
    'ReminderWheel shows next occurrence for repeating reminders and honors initial time for schedule',
    (tester) async {
      final now = DateTime(2026, 9, 7, 10, 15);
      final oldDaily = Note(
        id: 'daily-1',
        type: NoteType.text,
        content: 'Stretch',
        createdAt: now.subtract(const Duration(days: 10)),
        updatedAt: now.subtract(const Duration(days: 10)),
        deviceId: 'test',
        rev: 1,
        syncState: SyncState.pending,
        dueAt: DateTime(2026, 9, 1, 9, 0).toUtc(),
        dueRepeat: NoteRepeat.daily,
      );

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('en'),
          theme: nexLightTheme(),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
            child: child!,
          ),
          home: Scaffold(
            body: ReminderWheel(note: oldDaily, now: now, onSubmit: (_, _) {}),
          ),
        ),
      );
      await tester.pumpAndSettle();
      // Header reflects next occurrence (Tomorrow at 09:00), not stale Sep 1 start.
      final l10n = AppLocalizations.of(
        tester.element(find.byType(ReminderWheel)),
      );
      expect(
        find.text(
          l10n.remindCurrent(
            l10n.remindRepeatingAt(
              l10n.remindWhenTomorrow('09:00'),
              l10n.remindRepeatDaily,
            ),
          ),
        ),
        findsOneWidget,
      );

      // Schedule mode respects an existing future release time.
      final existingRelease = DateTime(2026, 9, 15, 16, 45);
      DateTime? submitted;
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('en'),
          theme: nexLightTheme(),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
            child: child!,
          ),
          home: Scaffold(
            body: ReminderWheel(
              key: const ValueKey('schedule-wheel'),
              schedule: true,
              note: null,
              now: now,
              initial: existingRelease,
              onSubmit: (when, _) => submitted = when,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byType(FilledButton));
      expect(submitted, existingRelease);
    },
  );

  testWidgets(
    'PersianDatePicker clamps out-of-range month view and fits 320px width',
    (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      DateTime? picked;
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('fa'),
          theme: nexLightTheme(),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () async {
                  picked = await nexPickDate(
                    context,
                    // 20 Khordad 1405 (2026-06-10)
                    initial: DateTime(2026, 6, 10),
                    // 15 Khordad 1405 (2026-06-05)
                    first: DateTime(2026, 6, 5),
                    last: DateTime(2026, 12, 31),
                    solar: true,
                  );
                },
                child: const Text('Pick'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Pick'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      // Select Farvardin (before first = 15 Khordad): picker clamps month back
      // to Khordad instead of showing an all-disabled Farvardin grid.
      await tester.tap(find.text('خرداد').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('فروردین').last);
      await tester.pumpAndSettle();
      expect(find.text('خرداد'), findsWidgets);

      await tester.tap(find.text('تأیید').last);
      await tester.pumpAndSettle();
      expect(picked, DateTime(2026, 6, 5));
    },
  );

  testWidgets(
    'RecurringCalendar keeps commitments visible during note load/error and obeys reduce-motion',
    (tester) async {
      final today = DateTime(2026, 3, 2);
      final commitment = NexCommitment(
        id: 'c-1',
        title: 'Water plants',
        cadence: NexCadence.weeks,
        every: 1,
        dueAt: DateTime(2026, 3, 2, 9),
        createdAt: DateTime.utc(2026),
        updatedAt: DateTime.utc(2026),
      );
      final pending = Completer<List<Note>>();

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('en'),
          theme: nexLightTheme(),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: true),
            child: child!,
          ),
          home: Scaffold(
            body: SingleChildScrollView(
              child: RecurringCalendar(
                commitments: [commitment],
                solar: false,
                today: today,
                loadNotes: (_, _) => pending.future,
                onActions: (_) {},
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      // Commitment stays visible while notes load; progress bar respects reduce-motion.
      expect(find.text('Water plants'), findsOneWidget);
      final bar = tester.widget<LinearProgressIndicator>(
        find.byType(LinearProgressIndicator),
      );
      expect(bar.value, 0.5);

      // Failing note load keeps commitments visible alongside Retry button.
      pending.completeError(StateError('db busy'));
      await tester.pumpAndSettle();
      expect(find.text('Water plants'), findsOneWidget);
      final l10n = AppLocalizations.of(
        tester.element(find.byType(RecurringCalendar)),
      );
      expect(find.text(l10n.planNotesRetry), findsOneWidget);
    },
  );

  testWidgets(
    'Plan calendar refreshes live on planChanges and CommitmentEditor localizes count digits',
    (tester) async {
      tester.view.physicalSize = const Size(800, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final h = await NexTestHarness.create(name: 'nex_plan_live_');
      addTearDown(h.dispose);

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('fa'),
          theme: nexLightTheme(),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: RecurringScreen(services: h.services, asPlan: true),
        ),
      );
      await tester.pumpAndSettle();

      // Schedule a note for later today while Plan is open -> live refresh.
      final now = DateTime.now();
      final soon = now.add(const Duration(hours: 1));
      final releaseAt = soon.day == now.day
          ? soon
          : DateTime(now.year, now.month, now.day, 23, 55);
      await tester.runAsync(() async {
        final created = (await h.services.captureText(
          'یادداشت زمان‌بندی‌شدهٔ زنده',
        ))!;
        await h.services.scheduleNote(created.id, releaseAt.toUtc());
        await Future<void>.delayed(const Duration(milliseconds: 80));
      });
      await tester.pumpAndSettle();
      expect(find.text('یادداشت زمان‌بندی‌شدهٔ زنده'), findsOneWidget);

      // CommitmentEditor count dropdown displays Persian digits.
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('fa'),
          theme: nexLightTheme(),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: CommitmentEditor(services: h.services),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('۱'), findsWidgets);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
      await tester.runAsync(h.dispose);
    },
  );
}
