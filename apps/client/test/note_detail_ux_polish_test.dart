import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:just_audio_platform_interface/just_audio_platform_interface.dart';
import 'package:nex_ai/cloud.dart';
import 'package:nex_client/l10n/app_localizations.dart';
import 'package:nex_client/platform/nex_services.dart';
import 'package:nex_client/platform/sharing.dart';
import 'package:nex_client/screens/note_detail_sheet.dart';
import 'package:nex_client/widgets/folded_note.dart';
import 'package:nex_client/widgets/translate_sheet.dart';
import 'package:nex_client/widgets/voice_clip_sheet.dart';
import 'package:nex_core/nex_core.dart';
import 'package:nex_ui/nex_ui.dart';
import 'package:path/path.dart' as p;

import 'support/fake_audio_platform.dart';
import 'support/nex_harness.dart';

class _TranslateMock {
  Completer<http.Response>? held;

  http.Response reply(String text) => http.Response(
    jsonEncode({
      'choices': [
        {
          'message': {'content': text},
          'finish_reason': 'stop',
        },
      ],
    }),
    200,
    headers: {'content-type': 'application/json; charset=utf-8'},
  );

  late final adapter = CloudAIAdapter(
    config: const AiProviderConfig(provider: AiProvider.openai, apiKey: 'test'),
    client: MockClient((request) async {
      final body = jsonDecode(request.body) as Map;
      final messages = body['messages'] as List;
      if ((messages.first['content'] as String).startsWith(
        'Identify the natural',
      )) {
        return reply('["en"]');
      }
      if (held != null) {
        final pending = held!;
        held = null;
        return pending.future;
      }
      return reply('متن ترجمه‌شده');
    }),
  );
}

class _TestAiAdapter implements AIAdapter {
  @override
  Future<OCRText>? ocr(ImageRef image) => null;

  @override
  Future<Transcript>? transcribe(AudioRef audio) => null;

  @override
  Future<Vector>? embed(String text) => null;

  @override
  Future<List<TagSuggestion>>? suggestTags(Note note) async => const [
    TagSuggestion(name: 'Roadmap'),
  ];

  @override
  Future<Summary>? summarize(Note note) async =>
      const Summary(text: 'Concise **selectable** summary.');
}

void main() {
  Future<AppLocalizations> openDetail(
    WidgetTester tester,
    NexTestHarness h,
    String noteId, {
    String locale = 'en',
    Size size = const Size(420, 900),
    bool disableAnimations = true,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        locale: Locale(locale),
        theme: nexLightTheme(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(disableAnimations: disableAnimations),
          child: child!,
        ),
        home: Scaffold(
          body: NoteDetailSheet(
            key: ValueKey(noteId),
            services: h.services,
            preferences: h.preferences,
            noteId: noteId,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return AppLocalizations.of(tester.element(find.byType(NoteDetailSheet)));
  }

  testWidgets(
    'archived note keeps attachments read-only without drag reorder',
    (tester) async {
      final h = await NexTestHarness.create(name: 'nex_detail_arch_attach_');
      addTearDown(h.dispose);
      late Note note;
      late NoteAttachment first;
      await tester.runAsync(() async {
        note = (await h.services.captureText('archived with files'))!;
        final f1 = File(p.join(h.mediaDir, 'one.pdf'))
          ..writeAsBytesSync(const [1, 2, 3, 4]);
        final f2 = File(p.join(h.mediaDir, 'two.pdf'))
          ..writeAsBytesSync(const [5, 6, 7, 8]);
        first = (await h.services.attachFile(
          note.id,
          f1.path,
          kind: AttachmentKind.file,
          name: 'one.pdf',
          mimeType: 'application/pdf',
        ))!;
        await h.services.attachFile(
          note.id,
          f2.path,
          kind: AttachmentKind.file,
          name: 'two.pdf',
          mimeType: 'application/pdf',
        );
        await h.services.setAside(note.id);
      });

      await openDetail(tester, h, note.id);
      expect(find.byType(ReorderableListView), findsNothing);
      expect(find.byKey(const ValueKey('attachment-add')), findsNothing);

      await tester.longPress(find.byKey(ValueKey('attachment-${first.id}')));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('attachment-open')), findsOneWidget);
      expect(find.byKey(const ValueKey('attachment-save')), findsOneWidget);
      expect(
        find.byKey(const ValueKey('attachment-share')),
        nexCanShare ? findsOneWidget : findsNothing,
      );
      for (final blocked in [
        'edit',
        'read-media',
        'caption',
        'rename',
        'main',
        'earlier',
        'later',
        'detach',
        'remove',
      ]) {
        expect(
          find.byKey(ValueKey('attachment-$blocked')),
          findsNothing,
          reason: 'archived attachment menu must hide $blocked',
        );
      }
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
    },
  );

  testWidgets('archived checklist rows are inert and archived code hides AI', (
    tester,
  ) async {
    final h = await NexTestHarness.create(
      name: 'nex_detail_arch_body_',
      preferences: {'ai.provider': 'openai', 'ai.apiKey': 'test-key'},
    );
    addTearDown(h.dispose);

    late Note checklist;
    late Note snippet;
    await tester.runAsync(() async {
      checklist = (await h.services.captureChecklist(const [
        ChecklistItem(text: 'Buy milk', done: false),
      ]))!;
      await h.services.setAside(checklist.id);
      snippet = (await h.services.captureText('```dart\nvoid main() {}\n```'))!;
      await h.services.setAside(snippet.id);
    });

    await openDetail(tester, h, checklist.id);
    expect(find.byIcon(Icons.save_alt), findsNothing);
    final rowInk = tester.widget<InkWell>(
      find.ancestor(of: find.text('Buy milk'), matching: find.byType(InkWell)),
    );
    expect(rowInk.onTap, isNull);

    final l10n = await openDetail(tester, h, snippet.id);
    expect(find.byTooltip(l10n.saveToDevice), findsOneWidget);
    expect(find.text(l10n.askAboutCode), findsNothing);
    expect(find.byKey(const ValueKey('note-ai-workspace')), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
  });

  testWidgets(
    'attached audio plays in-app and long transcript scrolls & is selectable',
    (tester) async {
      final previousAudio = JustAudioPlatform.instance;
      JustAudioPlatform.instance = FakeAudioPlatform();
      addTearDown(() => JustAudioPlatform.instance = previousAudio);

      final h = await NexTestHarness.create(name: 'nex_detail_audio_');
      addTearDown(h.dispose);
      late Note note;
      late NoteAttachment audio;
      await tester.runAsync(() async {
        note = (await h.services.captureText('lecture notes'))!;
        final mp3 = File(p.join(h.mediaDir, 'lecture.mp3'))
          ..writeAsBytesSync(const [1, 2, 3, 4]);
        audio = (await h.services.attachFile(
          note.id,
          mp3.path,
          kind: AttachmentKind.file,
          name: 'lecture.mp3',
          mimeType: 'audio/mpeg',
        ))!;
      });

      await openDetail(tester, h, note.id, size: const Size(320, 480));
      await tester.tap(find.byKey(ValueKey('attachment-${audio.id}')));
      await tester.pumpAndSettle();

      expect(find.byType(VoiceClipSheet), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(VoiceClipSheet),
          matching: find.text('lecture.mp3'),
        ),
        findsOneWidget,
      );

      // Long transcript inside VoiceClipSheet scrolls on a 320x480 screen and
      // is selectable.
      final longTranscript = List.generate(
        35,
        (i) => 'Transcript line number $i with searchable spoken words.',
      ).join('\n');
      final transcribed = NoteAttachment(
        id: audio.id,
        noteId: audio.noteId,
        position: audio.position,
        kind: audio.kind,
        mediaUri: audio.mediaUri,
        mediaHash: audio.mediaHash,
        name: audio.name,
        mimeType: audio.mimeType,
        transcriptText: longTranscript,
        createdAt: audio.createdAt,
        updatedAt: audio.updatedAt,
        deviceId: audio.deviceId,
        rev: audio.rev,
      );
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('en'),
          theme: nexLightTheme(),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(body: VoiceClipSheet(attachment: transcribed)),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byType(VoiceClipSheet),
          matching: find.byType(SingleChildScrollView),
        ),
        findsAtLeastNWidgets(1),
      );
      final transcriptSurface = tester.widget<NexTextSurface>(
        find.descendant(
          of: find.byType(VoiceClipSheet),
          matching: find.byType(NexTextSurface),
        ),
      );
      expect(transcriptSurface.selectable, isTrue);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'missing photo hides primary Edit/Open and missing text file says mediaUnavailable',
    (tester) async {
      final h = await NexTestHarness.create(name: 'nex_detail_missing_');
      addTearDown(h.dispose);
      late Note photo;
      late Note textFile;
      await tester.runAsync(() async {
        final gonePhoto = p.join(h.mediaDir, 'missing.jpg');
        photo = await h.services.capturePhoto(
          mediaUri: gonePhoto,
          mediaHash: 'deadbeef',
        );
        final txt = File(p.join(h.mediaDir, 'notes.txt'))
          ..writeAsStringSync('temporary text');
        textFile = await h.services.captureFile(
          mediaUri: txt.path,
          mediaHash: sha256OfBytes(txt.readAsBytesSync()),
          originalFilename: 'notes.txt',
          mimeType: 'text/plain',
        );
        File(textFile.mediaUri!).deleteSync();
      });

      var l10n = await openDetail(tester, h, photo.id);
      expect(find.byTooltip(l10n.saveToDevice), findsNothing);
      expect(find.text(l10n.mediaUnavailable), findsOneWidget);
      expect(find.byIcon(Icons.crop_rotate), findsNothing);
      expect(find.byIcon(Icons.open_in_new), findsNothing);

      l10n = await openDetail(tester, h, textFile.id);
      expect(find.text(l10n.mediaUnavailable), findsOneWidget);
      expect(find.byIcon(Icons.open_in_new), findsNothing);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'FoldedNote avoids mid-word cuts and keeps Markdown mode consistent before More',
    (tester) async {
      final words = List.filled(140, 'strawberry').join(' ');
      final source = '$words\n\n**Late bold heading**';
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(child: FoldedNote(text: source)),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Markdown detected from full source even while folded.
      expect(find.byType(NexMarkdown), findsOneWidget);
      final md = tester.widget<NexMarkdown>(find.byType(NexMarkdown));
      expect(md.text.endsWith('strawberry…'), isTrue);
      expect(md.text, isNot(contains('strawb…')));
    },
  );

  testWidgets(
    'Persian Details localizes starter tags & snippet type, and reminder row is tappable',
    (tester) async {
      final h = await NexTestHarness.create(name: 'nex_detail_facts_fa_');
      addTearDown(h.dispose);
      late Note note;
      await tester.runAsync(() async {
        note = (await h.services.captureText('```python\nprint(1)\n```'))!;
        await h.services.addTag(noteId: note.id, name: 'Work');
        await h.services.worker.setDueAt(
          note.id,
          DateTime.now().add(const Duration(hours: 2)),
        );
      });

      final l10n = await openDetail(tester, h, note.id, locale: 'fa');
      final reminderRow = find.byKey(const ValueKey('detail-reminder-when'));
      expect(reminderRow, findsOneWidget);
      expect(
        find.descendant(of: reminderRow, matching: find.byType(InkWell)),
        findsOneWidget,
      );

      await tester.tap(find.byIcon(Icons.more_horiz));
      await tester.pumpAndSettle();
      await tester.tap(find.text(l10n.details));
      await tester.pumpAndSettle();

      expect(find.text(l10n.code), findsWidgets);
      expect(find.text('کار'), findsWidgets);
      expect(find.text('Work'), findsNothing);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'AI summary is selectable and accepting a tag suggestion refreshes timeline',
    (tester) async {
      final h = await NexTestHarness.create(
        name: 'nex_detail_ai_ux_',
        adapter: _TestAiAdapter(),
      );
      addTearDown(h.dispose);
      await h.preferences.setAiEnabled(true);
      await h.preferences.setAiProvider(
        const AiProviderConfig(provider: AiProvider.openai, apiKey: 'test-key'),
      );

      late Note note;
      await tester.runAsync(() async {
        note = (await h.services.captureText(
          'Long engineering notes about quarterly roadmap milestones and release '
          'readiness criteria across mobile and desktop clients. '
          'More context so summary length is shorter than the source note text. '
          'More context so summary length is shorter than the source note text.',
        ))!;
        await h.services.worker.summarizeOnDemand(note.id);
      });

      final l10n = await openDetail(tester, h, note.id);
      final summaryText = find.text('Concise selectable summary.');
      expect(summaryText, findsOneWidget);
      expect(
        find.ancestor(of: summaryText, matching: find.byType(NexSelectionArea)),
        findsWidgets,
      );

      final aiTags = find.byTooltip(l10n.aiTagsAction);
      await tester.ensureVisible(aiTags);
      await tester.pumpAndSettle();
      await tester.tap(aiTags);
      await tester.pumpAndSettle();
      expect(find.text('Roadmap'), findsOneWidget);

      final emitted = <List<Note>>[];
      final sub = h.services.timelineStream.listen(emitted.add);
      addTearDown(sub.cancel);
      final chip = find.text('Roadmap');
      await tester.ensureVisible(chip);
      await tester.pumpAndSettle();
      await tester.tap(chip);
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpAndSettle();
      expect(emitted, isNotEmpty);
      expect(emitted.last.single.tags.map((t) => t.name), contains('Roadmap'));
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'TranslateSheet shows indeterminate progress at 0 chunks and respects reduce-motion',
    (tester) async {
      TranslateSheet.forgetAll();
      final h = await NexTestHarness.create(name: 'nex_translate_prog_');
      addTearDown(h.dispose);

      for (final still in [false, true]) {
        TranslateSheet.forgetAll();
        final held = Completer<http.Response>();
        final mock = _TranslateMock()..held = held;
        await tester.pumpWidget(
          MaterialApp(
            locale: const Locale('en'),
            theme: nexLightTheme(),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(disableAnimations: still),
              child: child!,
            ),
            home: Scaffold(
              body: TranslateSheet(
                text: 'Hello world $still',
                preferences: h.preferences,
                services: h.services,
                adapter: mock.adapter,
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump();

        final bar = tester.widget<LinearProgressIndicator>(
          find.byType(LinearProgressIndicator),
        );
        expect(bar.value, still ? 0.5 : null);
        held.complete(mock.reply('سلام دنیا'));
        await tester.pumpAndSettle();
        await tester.pumpWidget(const SizedBox());
      }
    },
  );

  test(
    'nexShareNote preserves renamed filename in fileNameOverrides',
    () async {
      const channel = MethodChannel('dev.fluttercommunity.plus/share');
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      Map<Object?, Object?>? shared;
      messenger.setMockMethodCallHandler(channel, (call) async {
        shared = Map<Object?, Object?>.from(call.arguments as Map);
        return null;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

      final dir = Directory.systemTemp.createTempSync('nex-share-rename-');
      addTearDown(() => dir.deleteSync(recursive: true));
      final file = File(p.join(dir.path, 'abc123def.pdf'))
        ..writeAsStringSync('%PDF-1.4');
      final now = DateTime.utc(2026, 10, 18);
      final note = Note(
        id: 'renamed-file',
        type: NoteType.file,
        content: 'Quarterly Report.pdf',
        mediaUri: file.path,
        mimeType: 'application/pdf',
        createdAt: now,
        updatedAt: now,
        deviceId: 'test',
        rev: 1,
        syncState: SyncState.pending,
      );

      expect(await nexShareNote(note), isTrue);
      final paths = (shared?['paths'] as List?)?.cast<String>() ?? const [];
      expect(paths, hasLength(1));
      expect(p.basename(paths.single), 'Quarterly Report.pdf');
    },
  );

  testWidgets(
    'blank checklist hides Translate while populated checklist offers it, and directory mediaUri stays unavailable',
    (tester) async {
      final h = await NexTestHarness.create(name: 'nex_detail_cache_edges_');
      addTearDown(h.dispose);
      await h.preferences.setAiEnabled(true);
      await h.preferences.setAiProvider(
        const AiProviderConfig(provider: AiProvider.openai, apiKey: 'test-key'),
      );

      late Note emptyChecklist;
      late Note filledChecklist;
      late Note dirPhoto;
      final dir = Directory.systemTemp.createTempSync('nex-dir-media-');
      addTearDown(() => dir.deleteSync(recursive: true));
      await tester.runAsync(() async {
        emptyChecklist = (await h.services.captureChecklist(const [
          ChecklistItem(text: 'Temp', done: false),
        ]))!;
        await h.services.updateNote(emptyChecklist.id, '[ ] \n[x] ');
        filledChecklist = (await h.services.captureChecklist(const [
          ChecklistItem(text: 'Buy milk', done: false),
        ]))!;
        dirPhoto = await h.services.capturePhoto(
          mediaUri: dir.path,
          mediaHash: 'dir-hash',
        );
      });

      var l10n = await openDetail(tester, h, emptyChecklist.id);
      expect(find.byTooltip(l10n.translate), findsNothing);

      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
      l10n = await openDetail(tester, h, filledChecklist.id);
      expect(find.byTooltip(l10n.translate), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
      l10n = await openDetail(tester, h, dirPhoto.id);
      expect(find.text(l10n.mediaUnavailable), findsOneWidget);
      expect(find.byIcon(Icons.crop_rotate), findsNothing);
    },
  );
}
