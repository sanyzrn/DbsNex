import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/l10n/app_localizations.dart';
import 'package:nex_client/platform/editor_drafts.dart';
import 'package:nex_client/platform/nex_preferences.dart';
import 'package:nex_client/widgets/checklist_capture_sheet.dart';
import 'package:nex_client/widgets/nex_paragraph_editor.dart';
import 'package:nex_client/widgets/note_editor_sheet.dart';
import 'package:nex_core/nex_core.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:super_editor/super_editor.dart';
import 'package:super_editor/src/test/ime.dart';

/// The 2.9.12 editor audit's regressions, held as tests.
///
/// Two defects were fixed and three interaction paths were verified with no
/// defect found; all five are pinned here so neither comes back:
///
/// 1. **The normalized baseline.** A note whose stored text carries a
///    Windows line ending (or a broken UTF-16 unit an old sync left) was
///    repaired by the editor on open — and the sheets read that repair as an
///    edit the person never made, asking about unsaved changes and writing a
///    recovery draft that described nothing. The note sheet and the
///    checklist sheet now seed and compare against the text the editor
///    holds ([nexNormalizedEditorText]).
/// 2. **Abandoned photo staging files.** `EditorDrafts.writeImage` stages
///    under `.image.<generation>.tmp`; `clear` only swept `.image.tmp`, so a
///    crash mid-write leaked the staging file forever. Its regression is in
///    `editor_drafts_reliability_test.dart`.
/// 3. The paths verified sound, held so they stay that way: undo while an
///    IME composition is open; an autocorrect replacement covering half a
///    grapheme cluster; redo of an IME insertion that had to be split into
///    paragraphs; and the IME overwriting a whole multi-paragraph
///    selection — and undoing that.
void main() {
  // ----------------------------------------------------------- helpers ----
  Future<TextEditingController> pump(
    WidgetTester tester, {
    String text = '',
    TextSelection? selection,
    int? maxLength,
  }) async {
    final controller = TextEditingController(text: text);
    if (selection != null) controller.selection = selection;
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            height: 400,
            child: NexParagraphEditor(
              controller: controller,
              autofocus: true,
              maxLength: maxLength,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return controller;
  }

  Editor engine(WidgetTester tester) =>
      tester.widget<SuperEditor>(find.byType(SuperEditor)).editor;

  TextEditingValue imeValue(WidgetTester tester) {
    final state = tester.testTextInput.editingState!;
    return TextEditingValue(
      text: state['text']! as String,
      selection: TextSelection(
        baseOffset: (state['selectionBase'] as int?) ?? -1,
        extentOffset: (state['selectionExtent'] as int?) ?? -1,
      ),
    );
  }

  DocumentSelection wholeDocument(Document document) {
    final first = document.first;
    final last = document.last;
    return DocumentSelection(
      base: DocumentPosition(
        nodeId: first.id,
        nodePosition: first.beginningPosition,
      ),
      extent: DocumentPosition(nodeId: last.id, nodePosition: last.endPosition),
    );
  }

  // --------------------------------------------- 1. the saved text baseline --
  group('the saved text baseline', () {
    late NexPreferences prefs;
    late Directory drafts;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      prefs = await NexPreferences.load();
      drafts = Directory.systemTemp.createTempSync('nex-2912-drafts');
      prefs.editorDrafts = EditorDrafts(drafts.path);
    });

    tearDown(() {
      prefs.dispose();
      drafts.deleteSync(recursive: true);
    });

    Widget host(Widget child) => MaterialApp(
      locale: const Locale('en'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: child),
    );

    testWidgets('a note with CRLF is not unsaved on open', (tester) async {
      const key = 'note-crlf-baseline';
      await tester.pumpWidget(
        host(
          Builder(
            builder: (context) => TextButton(
              onPressed: () => NoteEditorSheet.show(
                context,
                initial: 'one\r\ntwo',
                preferences: prefs,
                draftKey: key,
              ),
              child: const Text('open'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();

      // The editor holds the repaired text...
      expect(
        tester
            .widget<NexParagraphEditor>(find.byType(NexParagraphEditor))
            .controller
            .text,
        'one\ntwo',
      );
      // ...which is not an edit: no draft may be born from it.
      expect(
        prefs.editorDrafts?.read(key),
        isNull,
        reason: 'an untouched note leaves no draft behind',
      );

      // Back closes the untouched note without asking about changes, which
      // the guard only allows when nothing is unsaved.
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(
        find.byType(NoteEditorSheet),
        findsNothing,
        reason: 'back closes the untouched note with no dialog',
      );
    });

    testWidgets('an edited note with CRLF still reports unsaved', (
      tester,
    ) async {
      const key = 'note-crlf-edit';
      await tester.pumpWidget(
        host(
          NoteEditorSheet(
            initial: 'one\r\ntwo',
            preferences: prefs,
            draftKey: key,
          ),
        ),
      );
      await tester.pumpAndSettle();

      tester
          .widget<NexParagraphEditor>(find.byType(NexParagraphEditor))
          .controller
          .value = TextEditingValue(
        text: 'one\ntwo\nthree',
        selection: const TextSelection.collapsed(offset: 12),
      );
      await tester.pumpAndSettle();

      expect(
        prefs.editorDrafts?.read(key)?['text'],
        'one\ntwo\nthree',
        reason: 'a real edit after open writes a draft',
      );
    });

    testWidgets('a checklist with a foreign line ending is not unsaved', (
      tester,
    ) async {
      const key = 'checklist-crlf-baseline';
      await tester.pumpWidget(
        host(
          ChecklistCaptureSheet(
            preferences: prefs,
            initial: const [
              ChecklistItem(text: 'one\r\ntwo', done: false),
              ChecklistItem(text: 'three', done: false),
            ],
            draftKey: key,
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();

      // The field holds the repaired text (three lines) and no draft was
      // written for the repair.
      expect(
        prefs.editorDrafts?.read(key),
        isNull,
        reason: 'an untouched list leaves no draft behind',
      );
    });
  });

  // -------------------------------------------- 2. paths verified sound ----
  group('composition and undo', () {
    testWidgets('undo while an IME composition is active', (tester) async {
      final controller = await pump(
        tester,
        text: 'سلام دنیا',
        selection: const TextSelection.collapsed(offset: 9),
      );
      final client = imeClientGetter();
      final value = imeValue(tester);
      final at = value.selection.isValid ? value.selection.end : 0;

      // Begin composing a word: insert "ن" with a composing region.
      client.updateEditingValueWithDeltas([
        TextEditingDeltaInsertion(
          oldText: value.text,
          textInserted: 'ن',
          insertionOffset: at,
          selection: TextSelection.collapsed(offset: at + 1),
          composing: TextRange(start: at, end: at + 1),
        ),
      ]);
      await tester.pumpAndSettle();

      // Ctrl+Z on a physical keyboard while the composition is open.
      await simulateKeyDownEvent(LogicalKeyboardKey.control);
      await simulateKeyDownEvent(LogicalKeyboardKey.keyZ);
      await simulateKeyUpEvent(LogicalKeyboardKey.keyZ);
      await simulateKeyUpEvent(LogicalKeyboardKey.control);
      await tester.pumpAndSettle();

      // The engine must not keep a composing region pointing into nodes the
      // undo took away: a stale region sends the next IME delta to the
      // wrong place, which is how text goes missing.
      final region = engine(tester).context.composer.composingRegion.value;
      if (region != null) {
        final doc = engine(tester).context.document;
        expect(
          doc.getNodeById(region.start.nodeId) != null &&
              doc.getNodeById(region.end.nodeId) != null,
          isTrue,
          reason: 'composing region endpoints exist after undo',
        );
      }
      expect(controller.text, 'سلام دنیا');
    });
  });

  group('clusters under autocorrection', () {
    testWidgets('a replacement covering half a family emoji keeps clusters', (
      tester,
    ) async {
      const text = 'کِتاب 👩🏽‍💻 ok';
      final controller = await pump(
        tester,
        text: text,
        selection: const TextSelection.collapsed(offset: 13),
      );
      final client = imeClientGetter();
      final value = imeValue(tester);
      final familyStart = value.text.indexOf('👩');
      expect(familyStart, greaterThanOrEqualTo(0));

      // Android autocorrect replacing a range that begins inside the emoji:
      // the IME counts UTF-16 code units and does not know the cluster is
      // one character.
      client.updateEditingValueWithDeltas([
        TextEditingDeltaReplacement(
          oldText: value.text,
          replacementText: 'خانواده',
          replacedRange: TextRange(
            start: familyStart + 1,
            end: familyStart + 5,
          ),
          selection: TextSelection.collapsed(offset: familyStart + 7),
          composing: TextRange(start: familyStart + 1, end: familyStart + 8),
        ),
      ]);
      await tester.pumpAndSettle();

      final out = controller.text;
      expect(
        out.runes.any((r) => r >= 0xD800 && r <= 0xDFFF),
        isFalse,
        reason: 'no lone surrogates survive an autocorrect across a cluster',
      );
      expect(out, contains('خانواده'));
    });

    testWidgets('a paste that overshoots maxLength cuts on a cluster edge', (
      tester,
    ) async {
      final controller = await pump(
        tester,
        text: '',
        maxLength: 5,
        selection: const TextSelection.collapsed(offset: 0),
      );
      engine(tester).execute([InsertPlainTextAtCaretRequest('کِتاب👩🏽‍💻ok')]);
      await tester.pumpAndSettle();
      // Five graphemes: the harakah pair is one, the family emoji is one.
      expect(controller.text.characters.length, 5);
      expect(controller.text, 'کِتاب👩🏽‍💻');
    });
  });

  group('paragraph splits under undo and redo', () {
    testWidgets('an IME CRLF insertion, then undo, then redo', (tester) async {
      final controller = await pump(
        tester,
        text: 'one',
        selection: const TextSelection.collapsed(offset: 3),
      );
      final client = imeClientGetter();
      final value = imeValue(tester);
      final at = value.selection.isValid ? value.selection.end : 3;
      client.updateEditingValueWithDeltas([
        TextEditingDeltaInsertion(
          oldText: value.text,
          textInserted: 'a\r\nb\rc',
          insertionOffset: at,
          selection: TextSelection.collapsed(offset: at + 5),
          composing: TextRange.empty,
        ),
      ]);
      await tester.pumpAndSettle();
      expect(controller.text, 'onea\nb\nc');

      final editor = engine(tester);
      editor.undo();
      await tester.pumpAndSettle();
      expect(controller.text, 'one');

      editor.redo();
      await tester.pumpAndSettle();
      expect(controller.text, 'onea\nb\nc');
      // The caret lands at the end of the redone insertion.
      expect(controller.selection.extentOffset, controller.text.length);
    });

    testWidgets('the IME overwrites a multi-paragraph selection', (
      tester,
    ) async {
      final controller = await pump(
        tester,
        text: 'سلام\nHello\nدنیا',
        selection: const TextSelection.collapsed(offset: 0),
      );
      final editor = engine(tester);
      editor.context.composer.setSelectionWithReason(
        wholeDocument(editor.context.document),
        SelectionReason.userInteraction,
      );
      await tester.pumpAndSettle();

      final value = imeValue(tester);
      imeClientGetter().updateEditingValueWithDeltas([
        TextEditingDeltaReplacement(
          oldText: value.text,
          replacementText: 'نکته',
          replacedRange: TextRange(
            start: value.selection.start,
            end: value.selection.end,
          ),
          selection: const TextSelection.collapsed(offset: -1),
          composing: const TextRange(start: -1, end: -1),
        ),
      ]);
      await tester.pumpAndSettle();

      expect(controller.text, 'نکته');
      expect(controller.selection.extentOffset, 4);
      expect(editor.context.document.toList(), hasLength(1));
    });

    testWidgets('undo restores a whole overwritten document', (tester) async {
      final controller = await pump(
        tester,
        text: 'سلام\nHello\nدنیا',
        selection: const TextSelection.collapsed(offset: 0),
      );
      final editor = engine(tester);
      editor.execute([
        ChangeSelectionRequest(
          wholeDocument(editor.context.document),
          SelectionChangeType.expandSelection,
          SelectionReason.userInteraction,
        ),
      ]);
      await tester.pumpAndSettle();

      final value = imeValue(tester);
      imeClientGetter().updateEditingValueWithDeltas([
        TextEditingDeltaReplacement(
          oldText: value.text,
          replacementText: 'x',
          replacedRange: TextRange(
            start: value.selection.start,
            end: value.selection.end,
          ),
          selection: const TextSelection.collapsed(offset: -1),
          composing: const TextRange(start: -1, end: -1),
        ),
      ]);
      await tester.pumpAndSettle();
      expect(controller.text, 'x');

      editor.undo();
      await tester.pumpAndSettle();
      expect(controller.text, 'سلام\nHello\nدنیا');
      // The three paragraphs come back as paragraphs, not as one node with
      // line separators inside it.
      expect(editor.context.document.toList(), hasLength(3));
    });
  });
}
