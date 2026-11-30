import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/widgets/nex_text_field.dart';
import 'package:super_editor/super_editor.dart';

void main() {
  testWidgets(
    'only the focused editor draws a caret',
    (tester) async {
      final first = TextEditingController(text: 'first');
      final second = TextEditingController(text: 'second');
      final firstFocus = FocusNode();
      final secondFocus = FocusNode();
      addTearDown(first.dispose);
      addTearDown(second.dispose);
      addTearDown(firstFocus.dispose);
      addTearDown(secondFocus.dispose);

      final firstField = find.byKey(const ValueKey('first'));
      final secondField = find.byKey(const ValueKey('second'));
      final caret = find.byKey(DocumentKeys.caret);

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
      await tester.pumpAndSettle();
      expect(caret, findsNothing);
      expect(first.selection.isValid, isFalse);
      expect(second.selection.isValid, isFalse);

      await tester.tap(firstField);
      await tester.pumpAndSettle();
      expect(firstFocus.hasFocus, isTrue);
      expect(caret, findsOneWidget);
      expect(find.descendant(of: firstField, matching: caret), findsOneWidget);
      final fieldRect = tester.getRect(firstField);
      final caretRect = tester.getRect(caret);
      expect(caretRect.height, greaterThan(0));
      expect(caretRect.top, greaterThanOrEqualTo(fieldRect.top));
      expect(caretRect.bottom, lessThanOrEqualTo(fieldRect.bottom));
      final firstSelection = first.selection;

      await tester.tap(secondField);
      await tester.pumpAndSettle();
      expect(secondFocus.hasFocus, isTrue);
      expect(firstFocus.hasFocus, isFalse);
      expect(caret, findsOneWidget);
      expect(find.descendant(of: secondField, matching: caret), findsOneWidget);
      expect(first.selection, firstSelection);

      await tester.tap(firstField);
      await tester.pumpAndSettle();
      expect(caret, findsOneWidget);
      expect(find.descendant(of: firstField, matching: caret), findsOneWidget);
    },
    variant: const TargetPlatformVariant({
      TargetPlatform.android,
      TargetPlatform.iOS,
      TargetPlatform.windows,
    }),
  );

  testWidgets(
    'only desktop shows a caret with expanded selection',
    (tester) async {
      final controller = TextEditingController(text: 'سلام Nex');
      controller.selection = const TextSelection(
        baseOffset: 2,
        extentOffset: 6,
      );
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: NexTextField(
              controller: controller,
              maxLines: 4,
              autofocus: true,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(controller.selection.isCollapsed, isFalse);
      expect(
        find.byKey(DocumentKeys.caret),
        defaultTargetPlatform == TargetPlatform.windows
            ? findsOneWidget
            : findsNothing,
      );
    },
    variant: const TargetPlatformVariant({
      TargetPlatform.android,
      TargetPlatform.iOS,
      TargetPlatform.windows,
    }),
  );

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
