import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/l10n/app_localizations.dart';
import 'package:nex_client/widgets/capture_sheet.dart';
import 'package:nex_core/nex_core.dart';
import 'package:nex_ui/nex_ui.dart';
import 'package:super_editor/src/test/ime.dart';
import 'package:super_editor/super_editor.dart';

import 'support/nex_harness.dart';
import 'support/text_input.dart';

/// An address pasted into an empty note is a link someone is saving: the box
/// becomes a link box, so it is kept as a link note with the page's title,
/// rather than as a line of text that happens to be a URL.
void main() {
  Future<NexTestHarness> open(
    WidgetTester tester,
    String clipboard, {
    CaptureKind kind = CaptureKind.note,
    String language = 'en',
    bool useNexPaste = true,
  }) async {
    final h = await NexTestHarness.create();
    addTearDown(h.dispose);
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async => switch (call.method) {
        'Clipboard.getData' => {'text': clipboard},
        'Clipboard.hasStrings' => {'value': true},
        _ => null,
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    await tester.pumpWidget(
      MaterialApp(
        locale: Locale(language),
        theme: nexSoftLightTheme(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: CaptureSheet(
            services: h.services,
            preferences: h.preferences,
            initialKind: kind,
            onCamera: () {},
            onGallery: () {},
            onFile: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    if (useNexPaste) {
      await tester.tap(find.byKey(const ValueKey('capture-send')));
      await tester.pumpAndSettle();
    }
    return h;
  }

  TextEditingController field(WidgetTester tester) => nexInputController(
    tester,
    find.descendant(of: find.byType(CaptureSheet), matching: nexInputs()),
  );
  Finder input() =>
      find.descendant(of: find.byType(CaptureSheet), matching: nexInputs());

  // The send button's glyph says where the words are going: an address is
  // sent as a link (arrow), words that are not one are kept as their note.
  final noteIcon = find.byKey(const ValueKey('note'));
  final upIcon = find.byKey(const ValueKey('up'));

  for (final language in ['en', 'fa']) {
    testWidgets('$language: a pasted address turns the note into a link', (
      tester,
    ) async {
      await open(tester, '  https://example.com/article  ', language: language);
      expect(upIcon, findsOneWidget);
      expect(noteIcon, findsNothing);
      expect(field(tester).text, 'https://example.com/article');
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('an address without a scheme counts too', (tester) async {
    await open(tester, 'example.com/x');
    expect(upIcon, findsOneWidget);
    expect(noteIcon, findsNothing);
    expect(field(tester).text, 'example.com/x');
  });

  testWidgets('a Persian keyboard paste keeps the caret and exact URL', (
    tester,
  ) async {
    const inputText = '\u200f«\u2066Example.com/مقاله?a=B%2fc#بخش\u2069»\u200e';
    final h = await open(tester, '', language: 'fa', useNexPaste: false);
    await enterNexText(tester, input(), inputText);
    await tester.pumpAndSettle();
    expect(field(tester).text, inputText);
    expect(field(tester).selection.extentOffset, inputText.length);
    final l10n = lookupAppLocalizations(const Locale('fa'));
    expect(nexInputs(hintText: l10n.linkHint), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('capture-send')));
    await tester.pumpAndSettle();
    expect(
      (await h.services.timeline(limit: 5)).single.linkUrl,
      'https://Example.com/مقاله?a=B%2fc#بخش',
    );
  });

  testWidgets('the editor Paste menu also promotes a whole address', (
    tester,
  ) async {
    const address = 'https://Example.com/a?q=one#part';
    final h = await open(tester, address, useNexPaste: false);
    await tester.longPress(input());
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.content_paste));
    await tester.pumpAndSettle();
    expect(field(tester).text, address);
    await tester.tap(find.byKey(const ValueKey('capture-send')));
    await tester.pumpAndSettle();
    expect((await h.services.timeline(limit: 5)).single.linkUrl, address);
  });

  testWidgets('a clipboard edit waits for IME composition to commit', (
    tester,
  ) async {
    final h = await open(tester, '', useNexPaste: false);
    await showNexKeyboard(tester, input());
    final client = imeClientGetter(find.byType(SuperEditorImeInteractor));
    final initial = client.currentTextEditingValue!;
    const address = 'https://example.com/path';
    final caret = initial.selection.start + address.length;
    client.updateEditingValueWithDeltas([
      TextEditingDeltaReplacement(
        oldText: initial.text,
        replacementText: address,
        replacedRange: initial.selection,
        selection: TextSelection.collapsed(offset: caret),
        composing: TextRange(start: initial.selection.start, end: caret),
      ),
    ]);
    await tester.pump();
    expect(field(tester).value.composing.isCollapsed, isFalse);
    final live = client.currentTextEditingValue!;
    client.updateEditingValueWithDeltas([
      TextEditingDeltaNonTextUpdate(
        oldText: live.text,
        selection: live.selection,
        composing: TextRange.empty,
      ),
    ]);
    await tester.pumpAndSettle();
    expect(field(tester).selection.extentOffset, address.length);
    await tester.tap(find.byKey(const ValueKey('capture-send')));
    await tester.pumpAndSettle();
    expect((await h.services.timeline(limit: 5)).single.linkUrl, address);
  });

  testWidgets('typing and replacing existing text do not infer Link mode', (
    tester,
  ) async {
    final h = await open(tester, '', useNexPaste: false);
    await enterNexText(tester, input(), 'بخوانید ');
    await enterNexText(tester, input(), 'بخوانید https://example.com');
    await tester.tap(find.byKey(const ValueKey('capture-send')));
    await tester.pumpAndSettle();
    final note = (await h.services.timeline(limit: 5)).single;
    expect(note.type, NoteType.text);
    expect(note.content, 'بخوانید https://example.com');
  });

  testWidgets('words, or an address among words, stay a note', (tester) async {
    final h = await open(tester, 'read https://example.com later');
    expect(field(tester).text, 'read https://example.com later');
    // Pasted into a note, it is a note: only the Paste button on an empty box
    // guesses that a whole address means a link.
    await tester.tap(find.byKey(const ValueKey('capture-send')));
    await tester.pumpAndSettle();
    final notes = await h.services.timeline(limit: 5);
    expect(notes.single.type, NoteType.text);
    expect(notes.single.content, 'read https://example.com later');
  });

  testWidgets('a checklist keeps the address as an item', (tester) async {
    await open(tester, 'https://example.com', kind: CaptureKind.checklist);
    expect(upIcon, findsOneWidget);
    expect(noteIcon, findsNothing);
    expect(field(tester).text, 'https://example.com');
  });

  testWidgets('the Note chip turns it back, address and all', (tester) async {
    await open(tester, 'https://example.com');
    expect(upIcon, findsOneWidget);
    final l10n = lookupAppLocalizations(const Locale('en'));
    await tester.tap(find.text(l10n.captureKindNote));
    await tester.pumpAndSettle();
    expect(noteIcon, findsNothing);
    expect(field(tester).text, 'https://example.com');
  });
}
