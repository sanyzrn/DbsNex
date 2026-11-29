import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/widgets/nex_text_field.dart';
import 'package:super_editor/super_editor.dart';

/// One caret, on the field with the keyboard.
///
/// Every editor starts with a selection (the caret at the end), so a caret
/// overlay built for every selection put a blinking caret in every field of a
/// form at once — Prompt Studio's title, body and slot fields all at the same
/// time. The editor now builds its caret overlay only while it has focus.
void main() {
  tearDown(() => debugDefaultTargetPlatformOverride = null);

  testWidgets('only the focused editor draws a caret', (tester) async {
    // Caret overlays are drawn on desktop; Android's caret belongs to the
    // keyboard. The bug was visible on Windows and is reproduced there.
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    final first = TextEditingController(text: 'first');
    final second = TextEditingController(text: 'second');
    final firstFocus = FocusNode();
    final secondFocus = FocusNode();
    addTearDown(first.dispose);
    addTearDown(second.dispose);
    addTearDown(firstFocus.dispose);
    addTearDown(secondFocus.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              SizedBox(
                height: 120,
                child: NexTextField(
                  key: const ValueKey('first'),
                  controller: first,
                  focusNode: firstFocus,
                  maxLines: 4,
                ),
              ),
              SizedBox(
                height: 120,
                child: NexTextField(
                  key: const ValueKey('second'),
                  controller: second,
                  focusNode: secondFocus,
                  maxLines: 4,
                ),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pump();
    expect(
      find.byType(CaretDocumentOverlay),
      findsNothing,
      reason: 'no field has the keyboard yet',
    );

    await tester.tap(find.byKey(const ValueKey('first')));
    await tester.pump();
    expect(firstFocus.hasFocus, isTrue);
    expect(find.byType(CaretDocumentOverlay), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('first')),
        matching: find.byType(CaretDocumentOverlay),
      ),
      findsOneWidget,
    );
    // The layer is inside the editor, not floating somewhere else: the caret
    // is drawn on the field's own line.
    final fieldRect = tester.getRect(find.byKey(const ValueKey('first')));
    final caretRect = tester.getRect(find.byKey(DocumentKeys.caret));
    expect(caretRect.height, greaterThan(0));
    expect(caretRect.top, greaterThanOrEqualTo(fieldRect.top));
    expect(caretRect.bottom, lessThanOrEqualTo(fieldRect.bottom));

    await tester.tap(find.byKey(const ValueKey('second')));
    await tester.pump();
    expect(secondFocus.hasFocus, isTrue);
    expect(firstFocus.hasFocus, isFalse);
    expect(
      find.byType(CaretDocumentOverlay),
      findsOneWidget,
      reason: 'the first field must put its caret away when it loses focus',
    );
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('second')),
        matching: find.byType(CaretDocumentOverlay),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('first')),
        matching: find.byType(CaretDocumentOverlay),
      ),
      findsNothing,
    );
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pump();
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('switching fields keeps text and selection', (tester) async {
    final first = TextEditingController(text: 'first line');
    final second = TextEditingController(text: 'second line');
    final firstFocus = FocusNode();
    final secondFocus = FocusNode();
    addTearDown(first.dispose);
    addTearDown(second.dispose);
    addTearDown(firstFocus.dispose);
    addTearDown(secondFocus.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              SizedBox(
                height: 120,
                child: NexTextField(
                  key: const ValueKey('first'),
                  controller: first,
                  focusNode: firstFocus,
                  maxLines: 4,
                ),
              ),
              SizedBox(
                height: 120,
                child: NexTextField(
                  key: const ValueKey('second'),
                  controller: second,
                  focusNode: secondFocus,
                  maxLines: 4,
                ),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(const ValueKey('first')));
    await tester.pump();
    first.selection = const TextSelection(baseOffset: 2, extentOffset: 7);
    await tester.pump();

    await tester.tap(find.byKey(const ValueKey('second')));
    await tester.pump();
    expect(first.text, 'first line');
    expect(
      first.selection,
      const TextSelection(baseOffset: 2, extentOffset: 7),
      reason: 'leaving a field must not throw its selection away',
    );

    await tester.tap(find.byKey(const ValueKey('first')));
    await tester.pump();
    expect(firstFocus.hasFocus, isTrue);
    expect(find.byType(CaretDocumentOverlay), findsOneWidget);
    expect(
      first.selection,
      const TextSelection(baseOffset: 2, extentOffset: 7),
    );
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pump();
  });
}
