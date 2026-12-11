import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio_platform_interface/just_audio_platform_interface.dart';
import 'package:nex_ai/cloud.dart';
import 'package:nex_client/l10n/app_localizations.dart';
import 'package:nex_client/platform/nex_services.dart';
import 'package:nex_client/screens/note_detail_sheet.dart';
import 'package:nex_client/widgets/card_audio.dart';
import 'package:nex_core/nex_core.dart';
import 'package:path/path.dart' as p;

import 'support/fake_audio_platform.dart';
import 'support/nex_harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tmp;
  late FakeAudioPlatform platform;
  late JustAudioPlatform original;

  setUp(() {
    original = JustAudioPlatform.instance;
    platform = FakeAudioPlatform();
    JustAudioPlatform.instance = platform;
    tmp = Directory.systemTemp.createTempSync('nex_card_audio_');
  });

  tearDown(() async {
    await NexCardAudio.instance.stop();
    JustAudioPlatform.instance = original;
    if (tmp.existsSync()) tmp.deleteSync(recursive: true);
  });

  for (final (locale, available, archived) in [
    ('en', false, false),
    ('en', true, false),
    ('fa', true, false),
    ('en', true, true),
  ]) {
    final description =
        'recording hint follows Nex AI ($locale, $available, $archived)';
    testWidgets(description, (tester) async {
      final h = await NexTestHarness.create();
      addTearDown(h.dispose);
      if (available) {
        await h.preferences.setAiEnabled(true);
        await h.preferences.setAiProvider(
          const AiProviderConfig(provider: AiProvider.gemini, apiKey: 'test'),
        );
      }
      expect(h.services.audioTranscriptionAvailable, available);
      final file = File(p.join(h.mediaDir, 'voice-hint.m4a'))
        ..writeAsBytesSync(const [1, 2, 3]);
      final note = await h.services.captureVoice(
        mediaUri: file.path,
        mediaHash: 'voice-hint',
        durationMs: 4000,
      );
      if (archived) expect(await h.services.setAside(note.id), isTrue);
      final offersTranscription = available && !archived;
      final l10n = lookupAppLocalizations(Locale(locale));
      expect(l10n.voiceSearchHint, contains(l10n.aiSection));
      expect(l10n.voiceSearchHint, contains(l10n.aiTranscribeAudio));
      await tester.pumpWidget(
        MaterialApp(
          locale: Locale(locale),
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
      await tester.pumpAndSettle();
      expect(find.text(l10n.mediaUnavailable), findsNothing);
      expect(
        find.text(l10n.voiceSearchHint),
        offersTranscription ? findsOneWidget : findsNothing,
      );
      final tool = find.descendant(
        of: find.byKey(const ValueKey('note-ai-workspace')),
        matching: find.byTooltip(l10n.aiTranscribeAudio),
      );
      expect(tool, offersTranscription ? findsOneWidget : findsNothing);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
    });
  }

  Note recording(String path) => Note(
    id: 'recording',
    type: NoteType.voice,
    mediaUri: path,
    mediaHash: 'hash',
    durationMs: 30000,
    createdAt: DateTime.utc(2026),
    updatedAt: DateTime.utc(2026),
    deviceId: 'test',
    rev: 1,
    syncState: SyncState.synced,
  );

  Future<void> until(bool Function() ready) async {
    for (var i = 0; i < 500 && !ready(); i++) {
      await Future<void>.delayed(Duration.zero);
    }
  }

  test('a second tap while the first is opening leaves one player', () async {
    final file = File(p.join(tmp.path, 'memo.m4a'))
      ..writeAsBytesSync(const [1, 2, 3]);
    final note = recording(file.path);
    final audio = NexCardAudio.instance;
    platform.holdLoads = Completer<void>();

    final first = audio.toggle(note);
    await until(() => platform.players.isNotEmpty);
    expect(platform.players, hasLength(1), reason: 'the first load is open');

    // The same tap again, before the first player can say it is ready.
    final second = audio.toggle(note);
    await until(() => platform.players.length >= 2);
    expect(platform.players, hasLength(2), reason: 'both opened');

    platform.holdLoads!.complete();
    await Future.wait([first, second]);

    // The player the second tap superseded is let go, not left playing under
    // an unreachable reference.
    expect(platform.disposed, [platform.players.first.id]);
    expect(audio.noteId, note.id);
    expect(audio.loading, isFalse);
    expect(audio.isPlaying(note.id), isTrue);
  });

  test(
    'failed playback clears the released player and allows a retry',
    () async {
      final file = File(p.join(tmp.path, 'memo.m4a'))
        ..writeAsBytesSync(const [1, 2, 3]);
      final note = recording(file.path);
      final audio = NexCardAudio.instance;
      platform.failPlay = true;

      await audio.toggle(note);
      expect(platform.disposed, [platform.players.single.id]);
      expect(audio.player, isNull);
      expect(audio.steady, isNull);
      expect(audio.noteId, isNull);
      expect(audio.loading, isFalse);

      platform.failPlay = false;
      await audio.toggle(note);
      expect(audio.isPlaying(note.id), isTrue);
    },
  );
}
