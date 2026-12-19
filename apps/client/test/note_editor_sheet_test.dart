import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:nex_client/l10n/app_localizations.dart';
import 'package:nex_ai/cloud.dart';
import 'package:nex_client/platform/editor_drafts.dart';
import 'package:nex_client/platform/nex_preferences.dart';
import 'package:nex_client/widgets/nex_paragraph_editor.dart';
import 'package:nex_client/widgets/note_editor_sheet.dart';
import 'package:nex_ui/nex_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:super_editor/src/test/ime.dart';

/// The editor is where somebody's own words are, and a model is now allowed
/// to change them. Two things follow from that and are what this file holds:
/// nothing is saved until Save, and everything the model does can be undone.
void main() {
  late NexPreferences preferences;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    preferences = await NexPreferences.load();
  });

  /// The editor's controller — the sheet's own source of truth.
  TextEditingController controllerOf(WidgetTester tester) => tester
      .widget<NexParagraphEditor>(find.byType(NexParagraphEditor))
      .controller;

  /// Replaces the whole note the way an AI rewrite does.
  Future<void> replaceNote(WidgetTester tester, String text) async {
    controllerOf(tester).value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
    await tester.pumpAndSettle();
  }

  /// A provider that answers every request with the same text.
  http.Client replying(String content) => MockClient(
    (_) async => http.Response.bytes(
      utf8.encode(
        jsonEncode({
          'choices': [
            {
              'message': {'content': content},
            },
          ],
        }),
      ),
      200,
      headers: const {'content-type': 'application/json'},
    ),
  );

  Future<void> enableAi() async {
    await preferences.setAiEnabled(true);
    await preferences.setAiProvider(
      const AiProviderConfig(provider: AiProvider.openai, apiKey: 'k'),
    );
  }

  /// Opens the editor the way the detail sheet does, and hands back a getter
  /// for what it resolves to.
  Future<String? Function()> open(
    WidgetTester tester, {
    required String initial,
    http.Client? client,
    String? draftKey,
    int? initialSelection,
  }) async {
    tester.view.physicalSize = const Size(900, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    String? result;
    var done = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: nexLightTheme(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () async {
                  result = await NoteEditorSheet.show(
                    context,
                    initial: initial,
                    preferences: preferences,
                    draftKey: draftKey,
                    initialSelection: initialSelection,
                    client: client == null
                        ? null
                        : () => CloudAIAdapter(
                            config: preferences.aiProvider,
                            client: client,
                          ),
                  );
                  done = true;
                },
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    return () => done ? result : null;
  }

  testWidgets('AI undo stays reachable after the editor height shrinks', (
    tester,
  ) async {
    await enableAi();
    await open(tester, initial: 'teh draft', client: replying('the draft'));
    // Short notes show their AI style actions directly; only expanded notes
    // need the separate Edit with AI toggle.
    expect(find.text('Fix writing'), findsOneWidget);
    await tester.tap(find.text('Fix writing'));
    await tester.pumpAndSettle();
    tester.view.physicalSize = const Size(900, 320);
    await tester.pumpAndSettle();
    final undo = find.byTooltip('Undo');
    expect(undo.hitTestable(), findsOneWidget);
    // Resolve the actual control for the tap: hitTestable() is a dynamic
    // finder whose second evaluation can change during route-layout updates.
    await tester.tap(undo);
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<NexParagraphEditor>(find.byType(NexParagraphEditor))
          .controller
          .text,
      'teh draft',
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('it opens as a sheet on the text it was given', (tester) async {
    await open(tester, initial: 'the boiler is making a noise');

    expect(find.text('Edit note'), findsOneWidget);
    expect(
      tester
          .widget<NexParagraphEditor>(find.byType(NexParagraphEditor))
          .controller
          .text,
      'the boiler is making a noise',
    );
  });

  testWidgets('only the sheet handle owns the swipe to discard', (
    tester,
  ) async {
    await open(tester, initial: 'original note');
    await replaceNote(tester, 'changed note');

    await tester.fling(
      find.byType(NexParagraphEditor),
      const Offset(0, 130),
      900,
    );
    await tester.pumpAndSettle();
    expect(find.bySubtype<AlertDialog>(), findsNothing);
    expect(find.byType(NoteEditorSheet), findsOneWidget);

    await tester.fling(
      find.byKey(const ValueKey('nex-sheet-swipe-handle')),
      const Offset(0, 130),
      900,
    );
    await tester.pumpAndSettle();
    expect(find.bySubtype<AlertDialog>(), findsOneWidget);
    expect(controllerOf(tester).text, 'changed note');
  });

  testWidgets('the shared note and caption editor opens the caret at the end', (
    tester,
  ) async {
    await open(tester, initial: 'the boiler is making a noise');
    final controller = controllerOf(tester);
    expect(controller.selection.isCollapsed, isTrue);
    expect(controller.selection.baseOffset, controller.text.length);
  });

  testWidgets('tapping editor surface padding focuses the note', (
    tester,
  ) async {
    await open(tester, initial: 'سلام Nex');
    final editor = tester.widget<NexParagraphEditor>(
      find.byType(NexParagraphEditor),
    );
    final focus = editor.focusNode!;
    focus.unfocus();
    await tester.pumpAndSettle();
    expect(focus.hasFocus, isFalse);
    final surface = find.byKey(const ValueKey('note-editor-surface'));
    await tester.tapAt(tester.getTopLeft(surface) + const Offset(4, 4));
    await tester.pumpAndSettle();
    expect(focus.hasFocus, isTrue);
  });

  testWidgets('a caller can place the caret where its flow needs it', (
    tester,
  ) async {
    await open(tester, initial: 'call the landlord', initialSelection: 5);
    final controller = controllerOf(tester);
    expect(controller.selection.baseOffset, 5);
  });

  testWidgets('a recovered draft opens with the caret at its end', (
    tester,
  ) async {
    // testWidgets uses a fake-async clock: awaiting an actual filesystem
    // future here can hang until the ten-minute test timeout.
    final dir = Directory.systemTemp.createTempSync('nex_editor_draft_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final drafts = EditorDrafts(dir.path);
    preferences.editorDrafts = drafts;
    drafts.write('note-7', {'text': 'half-finished thou'});
    // This test verifies draft restoration itself, without adding an
    // unrelated modal-route settle to the synchronous recovery assertion.
    await tester.pumpWidget(
      MaterialApp(
        theme: nexLightTheme(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: NoteEditorSheet(
            initial: 'original words',
            preferences: preferences,
            draftKey: 'note-7',
          ),
        ),
      ),
    );
    await tester.pump();
    final controller = controllerOf(tester);
    expect(controller.text, 'half-finished thou');
    // Composition half-finished: the caret waits after the last word typed.
    expect(controller.selection.baseOffset, 'half-finished thou'.length);
  });

  testWidgets('the AI row is absent when there is no model to ask', (
    tester,
  ) async {
    // Not disabled: an app with AI switched off has no business showing six
    // buttons that cannot work.
    await open(tester, initial: 'a note');
    expect(find.text('Edit with AI'), findsNothing);
    expect(find.text('Auto style'), findsNothing);
  });

  testWidgets('turning AI on puts the edits on the sheet', (tester) async {
    await enableAi();
    await open(tester, initial: 'a note');

    expect(find.text('Edit with AI'), findsOneWidget);
    expect(find.text('Auto style'), findsOneWidget);
    expect(find.text('Fix writing'), findsOneWidget);
  });

  testWidgets('an edit replaces the text, and Undo puts it back', (
    tester,
  ) async {
    await enableAi();
    const before = 'boiler noise. call landlord';
    await open(
      tester,
      initial: before,
      client: replying('## Boiler\n\n**Call the landlord.**'),
    );

    await tester.tap(find.text('Auto style'));
    await tester.pumpAndSettle();

    String text() => tester
        .widget<NexParagraphEditor>(find.byType(NexParagraphEditor))
        .controller
        .text;
    expect(text(), '## Boiler\n\n**Call the landlord.**');

    // The way back. Nothing is saved yet, so an edit that made the note worse
    // costs one tap rather than re-typing what was there.
    expect(find.text('Edited by AI'), findsOneWidget);
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();

    expect(text(), before);
    expect(find.text('Edited by AI'), findsNothing);
  });

  testWidgets('oversized AI edits keep the draft and explain the limit', (
    tester,
  ) async {
    await enableAi();
    final before = 'A long note. ' * 1000;
    var calls = 0;
    await open(
      tester,
      initial: before,
      client: MockClient((_) async {
        calls++;
        return http.Response('{}', 200);
      }),
    );
    // Longer notes open expanded, with AI actions behind their own toggle.
    await tester.tap(find.byTooltip('Edit with AI'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Auto style'));
    await tester.pumpAndSettle();
    expect(calls, 0);
    expect(
      tester
          .widget<NexParagraphEditor>(find.byType(NexParagraphEditor))
          .controller
          .text,
      before,
    );
    expect(find.textContaining('too long to edit'), findsOneWidget);
    expect(find.text('Edited by AI'), findsNothing);
  });

  testWidgets('an AI rewrite uses LF for mixed line endings and keeps Undo', (
    tester,
  ) async {
    await enableAi();
    await open(
      tester,
      initial: 'Original draft',
      client: replying('سلام\r\n\r\nSecond line\rLast line'),
    );
    await tester.tap(find.text('Fix writing'));
    await tester.pumpAndSettle();

    const expected = 'سلام\n\nSecond line\nLast line';
    final controller = controllerOf(tester);
    expect(controller.text, expected);
    expect(
      controller.selection,
      TextSelection.collapsed(offset: expected.length),
    );

    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(controller.text, 'Original draft');
  });

  testWidgets('a rewrite that comes back empty leaves the note alone', (
    tester,
  ) async {
    await enableAi();
    await open(
      tester,
      initial: 'a note worth keeping',
      client: MockClient((_) async => http.Response('nope', 500)),
    );

    await tester.ensureVisible(find.text('Shorter'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Shorter'));
    await tester.pumpAndSettle();

    expect(
      tester
          .widget<NexParagraphEditor>(find.byType(NexParagraphEditor))
          .controller
          .text,
      'a note worth keeping',
    );
    expect(find.text('Edited by AI'), findsNothing);
  });

  testWidgets(
    'nothing is saved until Save, and closing preserves the discard guard',
    (tester) async {
      final result = await open(tester, initial: 'first');
      await replaceNote(tester, 'second');
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('nex-sheet-handle')));
      await tester.pumpAndSettle();

      expect(find.text('Discard unsaved changes?'), findsOneWidget);
      final confirmation = tester.element(
        find.text('Discard unsaved changes?'),
      );
      expect(ModalRoute.of(confirmation)!.barrierColor, Colors.black54);
      final frame =
          Theme.of(confirmation).dialogTheme.shape! as RoundedRectangleBorder;
      expect(frame.side.style, BorderStyle.solid);
      expect(
        nexContrastRatio(
          frame.side.color,
          Theme.of(confirmation).dialogTheme.backgroundColor!,
        ),
        greaterThanOrEqualTo(3),
      );
      await tester.tap(find.text('Keep editing'));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<NexParagraphEditor>(find.byType(NexParagraphEditor))
            .controller
            .text,
        'second',
      );
      await tester.tap(find.byKey(const ValueKey('nex-sheet-handle')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Discard'));
      await tester.pumpAndSettle();
      expect(find.byType(NoteEditorSheet), findsNothing);
      expect(result(), isNull);
    },
  );

  testWidgets('Save hands back what is in the field', (tester) async {
    final result = await open(tester, initial: 'first');
    await replaceNote(tester, 'second');
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Save'));
    await tester.pumpAndSettle();

    expect(result(), 'second');
  });

  testWidgets('an empty note cannot be saved over itself', (tester) async {
    // Emptying the field is not an edit — it is a note being deleted through
    // a route that does not delete notes.
    await open(tester, initial: 'something');
    await replaceNote(tester, '   ');
    await tester.pumpAndSettle();

    expect(
      tester
          .widget<IconButton>(
            find
                .ancestor(
                  of: find.byTooltip('Save'),
                  matching: find.byType(IconButton),
                )
                .first,
          )
          .onPressed,
      isNull,
    );
  });

  testWidgets('full screen is the same editor with more room', (tester) async {
    await enableAi();
    await open(tester, initial: 'a long note');

    final small = tester.getSize(find.byType(NexParagraphEditor)).height;
    await tester.tap(find.byTooltip('Full screen'));
    await tester.pumpAndSettle();

    expect(
      tester.getSize(find.byType(NexParagraphEditor)).height,
      greaterThan(small),
      reason: 'the point of the button',
    );
    // Still one editor, and still holding the same text: expanding is a size,
    // not a second screen with a second copy of the note in it.
    expect(find.byType(NexParagraphEditor), findsOneWidget);
    expect(
      tester
          .widget<NexParagraphEditor>(find.byType(NexParagraphEditor))
          .controller
          .text,
      'a long note',
    );
    expect(find.byTooltip('Smaller'), findsOneWidget);
  });

  testWidgets('with the keyboard up, full screen gives the note the room', (
    tester,
  ) async {
    // The bug this replaces: full screen was the sheet stretched, with its
    // title, chips and buttons still in it, and with the keyboard up the
    // text got the same strip in both sizes.
    await enableAi();
    await open(tester, initial: 'a long note');
    tester.view.viewInsets = const FakeViewPadding(bottom: 800);
    addTearDown(tester.view.resetViewInsets);
    await tester.pumpAndSettle();

    final small = tester.getSize(find.byType(NexParagraphEditor)).height;
    await tester.tap(find.byTooltip('Full screen'));
    await tester.pumpAndSettle();
    final full = tester.getSize(find.byType(NexParagraphEditor)).height;

    expect(full, greaterThan(small * 2));
    // The chrome is icons, not a second copy of the sheet's.
    expect(find.text('Edit note'), findsNothing);
    expect(find.text('Fix writing'), findsNothing);
    expect(find.text('Cancel'), findsNothing);
  });

  testWidgets('full screen keeps every action: AI edits, undo and Save', (
    tester,
  ) async {
    await enableAi();
    final result = await open(
      tester,
      initial: 'teh draft',
      client: replying('the draft'),
    );
    await tester.tap(find.byTooltip('Full screen'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Edit with AI'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Fix writing'));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<NexParagraphEditor>(find.byType(NexParagraphEditor))
          .controller
          .text,
      'the draft',
    );

    // The undo is the same bar in either size now, not a header icon that
    // only the full screen had.
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<NexParagraphEditor>(find.byType(NexParagraphEditor))
          .controller
          .text,
      'teh draft',
    );

    await tester.tap(find.byTooltip('Save'));
    await tester.pumpAndSettle();
    expect(result(), 'teh draft');
  });

  testWidgets('a long note opens owning the screen outright', (tester) async {
    // A tall note used to open in the 220px box: already scrolling, most of
    // itself out of view, Save below the fold. More than about eight lines
    // and the editor starts full screen — and can still be shrunk.
    final long = List.generate(
      12,
      (i) => 'line $i of a note that grew',
    ).join('\n');
    await open(tester, initial: long);

    expect(find.byTooltip('Smaller'), findsOneWidget);
    final field = tester.getSize(find.byType(NexParagraphEditor)).height;

    await tester.tap(find.byTooltip('Smaller'));
    await tester.pumpAndSettle();
    final small = tester.getSize(find.byType(NexParagraphEditor)).height;
    expect(field, greaterThan(small * 2));
  });

  /// Types through the IME the way a keyboard does: against its own copy
  /// of the text, since the editor does not republish after every delta.
  Future<void> typeThroughIme(WidgetTester tester, String word) async {
    final client = imeClientGetter();
    var imeText = tester.testTextInput.editingState!['text']! as String;
    for (var i = 0; i < word.length; i++) {
      final at = imeText.length;
      client.updateEditingValueWithDeltas([
        TextEditingDeltaInsertion(
          oldText: imeText,
          textInserted: word[i],
          insertionOffset: at,
          selection: TextSelection.collapsed(offset: at + 1),
          composing: TextRange.empty,
        ),
      ]);
      imeText += word[i];
    }
    await tester.pumpAndSettle();
  }

  testWidgets('Undo and Redo take back and return the typing', (tester) async {
    await open(tester, initial: 'سلام');
    final controller = controllerOf(tester);
    IconButton historyButton(String tooltip) => tester.widget<IconButton>(
      find.ancestor(
        of: find.byTooltip(tooltip),
        matching: find.byType(IconButton),
      ),
    );
    await typeThroughIme(tester, 'د');
    expect(controller.text, 'سلامد');

    // Nothing to redo until something is taken back.
    expect(historyButton('Redo edit').onPressed, isNull);
    await tester.tap(find.byTooltip('Undo last edit'));
    await tester.pumpAndSettle();
    expect(controller.text, 'سلام');

    await tester.tap(find.byTooltip('Redo edit'));
    await tester.pumpAndSettle();
    expect(controller.text, 'سلامد');
    expect(historyButton('Redo edit').onPressed, isNull);
  });

  testWidgets(
    'a keystroke that lands after Save does not bring the draft back',
    (tester) async {
      final dir = Directory.systemTemp.createTempSync('nex_editor_draft_');
      addTearDown(() => dir.deleteSync(recursive: true));
      final drafts = EditorDrafts(dir.path);
      preferences.editorDrafts = drafts;

      final result = await open(
        tester,
        initial: 'original',
        draftKey: 'note-9',
      );
      final controller = controllerOf(tester);
      controller.text = 'typed words';
      await tester.pump();

      await tester.tap(find.byTooltip('Save'));
      // The sheet is popping but still mounted, animating out.
      await tester.pump(const Duration(milliseconds: 40));
      expect(result(), 'typed words');

      // The caller saved the note and removed its draft.
      drafts.clear('note-9');
      expect(drafts.read('note-9'), isNull);

      // A word the keyboard was composing is committed as the field blurs,
      // after the save — the editor is still mounted for its exit animation.
      controller.text = 'typed words and a late word';
      await tester.pumpAndSettle();

      // The note was saved; nothing is left to "recover" next time.
      expect(drafts.read('note-9'), isNull);
    },
  );

  testWidgets('an IME grapheme batch reaches draft storage and Save', (
    tester,
  ) async {
    final dir = Directory.systemTemp.createTempSync('nex_editor_ime_draft_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final drafts = EditorDrafts(dir.path);
    preferences.editorDrafts = drafts;

    final result = await open(
      tester,
      initial: 'AکِB',
      initialSelection: 3,
      draftKey: 'note-ime',
    );
    final ime = tester.testTextInput.editingState!;
    final oldText = ime['text']! as String;
    final end = ime['selectionExtent']! as int;
    final start = end - 1;
    imeClientGetter().updateEditingValueWithDeltas([
      TextEditingDeltaDeletion(
        oldText: oldText,
        deletedRange: TextRange(start: start, end: end),
        selection: TextSelection.collapsed(offset: start),
        composing: TextRange.empty,
      ),
      TextEditingDeltaInsertion(
        oldText: oldText.replaceRange(start, end, ''),
        insertionOffset: start,
        textInserted: 'X',
        selection: TextSelection.collapsed(offset: start + 1),
        composing: TextRange.empty,
      ),
    ]);
    await tester.pumpAndSettle();
    drafts.flushPending();
    expect(drafts.read('note-ime')?['text'], 'AXB');
    expect(controllerOf(tester).selection.extentOffset, 2);

    await tester.tap(find.byTooltip('Save'));
    await tester.pumpAndSettle();
    expect(result(), 'AXB');
  });

  testWidgets('the controls are the same shape in both sizes', (tester) async {
    // The same handle and Save icon in either size, without a second exit.
    await open(tester, initial: 'a note');
    expect(find.byTooltip('Cancel'), findsNothing);
    expect(find.byKey(const ValueKey('nex-sheet-handle')), findsOneWidget);
    expect(find.byTooltip('Save'), findsOneWidget);
    expect(find.text('Cancel'), findsNothing);
    expect(find.text('Save'), findsNothing);

    await tester.tap(find.byTooltip('Full screen'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Cancel'), findsNothing);
    expect(find.byKey(const ValueKey('nex-sheet-handle')), findsOneWidget);
    expect(find.byTooltip('Save'), findsOneWidget);
    expect(find.text('Cancel'), findsNothing);
    expect(find.text('Save'), findsNothing);
  });
}
