import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/l10n/app_localizations.dart';
import 'package:nex_client/widgets/capture_sheet.dart';
import 'package:nex_client/widgets/nex_dialog.dart';
import 'package:nex_client/widgets/nex_text_field.dart';
import 'package:nex_ui/nex_ui.dart';

import 'support/nex_harness.dart';
import 'support/text_input.dart';

/// Exercise the mixed-draft decision on the real capture route, with the
/// recorder's channel mocked (no microphone access or platform audio).
void main() {
  testWidgets('discard just the recording keeps the text and capture open', (
    tester,
  ) async {
    final harness = await NexTestHarness.create(name: 'nex_discard_voice_');
    addTearDown(harness.dispose);
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    const channel = MethodChannel('com.llfbandit.record/messages');
    final events = <MethodChannel>[];
    var stops = 0;
    var recording = false;
    messenger.setMockMethodCallHandler(channel, (call) async {
      switch (call.method) {
        case 'create':
          final args = call.arguments as Map<Object?, Object?>;
          final event = MethodChannel(
            'com.llfbandit.record/events/${args['recorderId']}',
          );
          events.add(event);
          messenger.setMockMethodCallHandler(event, (_) async => null);
          return null;
        case 'hasPermission':
          return true;
        case 'start':
        case 'startStream':
          recording = true;
          return null;
        case 'isRecording':
          return recording;
        case 'getAmplitude':
          return <String, double>{'current': 0, 'max': 0};
        case 'stop':
          stops++;
          recording = false;
          return null;
        case 'cancel':
          recording = false;
          return null;
        default:
          return null;
      }
    });
    addTearDown(() {
      for (final event in events) {
        messenger.setMockMethodCallHandler(event, null);
      }
      messenger.setMockMethodCallHandler(channel, null);
    });
    await tester.pumpWidget(
      MaterialApp(
        theme: nexLightTheme(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => nexShowSheet<void>(
                context: context,
                dismissible: false,
                swipeToClose: true,
                builder: (_) => CaptureSheet(
                  services: harness.services,
                  preferences: harness.preferences,
                  onCamera: () {},
                  onGallery: () {},
                  onFile: () {},
                ),
              ),
              child: const Text('Open capture'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open capture'));
    await tester.pumpAndSettle();
    final sheet = find.byType(CaptureSheet);
    final l10n = AppLocalizations.of(tester.element(sheet));
    await enterNexText(tester, nexInputs(), 'Keep my words');
    await tester.pumpAndSettle(const Duration(milliseconds: 500));
    final original = (await harness.db.timeline()).single;
    await tester.tap(find.byIcon(Icons.mic_none));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));
    final discardRecording = find.byKey(const ValueKey('capture-discard'));
    expect(discardRecording, findsOneWidget);
    expect(tester.widget<IconButton>(discardRecording).onPressed, isNotNull);
    await tester.tap(discardRecording);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.text(l10n.captureDiscardVoiceOnly));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));
    await tester.pumpAndSettle();
    // Recording stop/discard and file removal may finish off the fake clock.
    // Wait for the text editor to become writable, not just for the recorder
    // widget to disappear (that happens immediately as stopping begins).
    final field = find.byType(NexTextField);
    for (var i = 0; i < 80; i++) {
      if (field.evaluate().isNotEmpty &&
          !tester.widget<NexTextField>(field).readOnly) {
        break;
      }
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 5)),
      );
      await tester.pump(const Duration(milliseconds: 20));
    }
    await tester.pumpAndSettle();
    expect(tester.widget<NexTextField>(field).readOnly, isFalse);
    expect(sheet, findsOneWidget);
    expect(discardRecording, findsNothing);
    expect(stops, 1);
    expect(nexInputController(tester, nexInputs()).text, 'Keep my words');
    expect((await harness.db.timeline()).single.id, original.id);
    // The text is still editable and remains a single note.
    await enterNexText(tester, nexInputs(), 'Keep my words and more');
    await tester.pumpAndSettle(const Duration(milliseconds: 500));
    expect(
      (await harness.db.timeline()).single.content,
      'Keep my words and more',
    );
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
  });
}
