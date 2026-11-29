import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/l10n/app_localizations.dart';
import 'package:nex_client/widgets/nex_caret_movement.dart';
import 'package:nex_client/widgets/nex_paragraph_editor.dart';
import 'package:nex_client/widgets/nex_text_field.dart';
import 'package:nex_ui/nex_ui.dart';
import 'package:super_editor/super_editor.dart';

import 'support/text_input.dart';

void main() {
  const desktop = TargetPlatformVariant({TargetPlatform.windows});

  testWidgets('specialized keyboardType with default maxLines uses Done', (
    tester,
  ) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: NexTextField(
            controller: controller,
            keyboardType: TextInputType.url,
          ),
        ),
      ),
    );
    await tester.pump();
    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.keyboardType, TextInputType.url);
    expect(field.textInputAction, TextInputAction.done);
  });

  testWidgets('explicit decoration.hintTextDirection is preserved on fixed '
      'direction NexTextField', (tester) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: NexTextField(
            controller: controller,
            textDirection: TextDirection.ltr,
            maxLines: 1,
            decoration: const InputDecoration(
              hintText: 'hint',
              hintTextDirection: TextDirection.rtl,
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.decoration?.hintTextDirection, TextDirection.rtl);
  });

  testWidgets('hardware Enter executes Done on NexParagraphEditor even when '
      'onSubmitted is null', (tester) async {
    final controller = TextEditingController(text: 'Hello');
    final focus = FocusNode();
    addTearDown(controller.dispose);
    addTearDown(focus.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 300,
            child: NexParagraphEditor(
              controller: controller,
              focusNode: focus,
              asField: true,
              minLines: 2,
              maxLines: 4,
              textInputAction: TextInputAction.done,
            ),
          ),
        ),
      ),
    );
    focus.requestFocus();
    await tester.pump();
    expect(focus.hasFocus, isTrue);

    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(focus.hasFocus, isFalse);
    expect(controller.text, 'Hello');
  }, variant: desktop);

  testWidgets('NexParagraphEditor reports a dry first-line baseline', (
    tester,
  ) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 300,
            child: NexParagraphEditor(
              controller: controller,
              asField: true,
              minLines: 2,
              decoration: const InputDecoration(hintText: 'Placeholder'),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final baselineBox = tester.renderObject<RenderBox>(
      find.byWidgetPredicate(
        (widget) => widget.runtimeType.toString() == '_NexTextFieldBaseline',
      ),
    );
    final dry = baselineBox.getDryBaseline(
      baselineBox.constraints,
      TextBaseline.alphabetic,
    );
    expect(dry, greaterThan(0));
    expect(dry, lessThan(baselineBox.size.height / 2));
  });

  testWidgets('disabling a focused NexParagraphEditor clears focus and caret', (
    tester,
  ) async {
    final controller = TextEditingController(text: 'Draft');
    final focus = FocusNode();
    addTearDown(controller.dispose);
    addTearDown(focus.dispose);

    Widget buildApp({required bool enabled}) => MaterialApp(
      home: Scaffold(
        body: SizedBox(
          height: 120,
          child: NexParagraphEditor(
            controller: controller,
            focusNode: focus,
            enabled: enabled,
            asField: true,
            maxLines: 4,
          ),
        ),
      ),
    );

    await tester.pumpWidget(buildApp(enabled: true));
    focus.requestFocus();
    await tester.pump();
    expect(focus.hasFocus, isTrue);
    expect(find.byType(CaretDocumentOverlay), findsOneWidget);

    await tester.pumpWidget(buildApp(enabled: false));
    await tester.pump();
    expect(focus.hasFocus, isFalse);
    expect(find.byType(CaretDocumentOverlay), findsNothing);
  }, variant: desktop);

  testWidgets('NexPopupMenuButton opening a dialog from an item tap removes '
      'its scrim without stranding a barrier or spinning frames', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: nexLightTheme(),
        home: Scaffold(
          body: Builder(
            builder: (context) => NexPopupMenuButton<String>(
              itemBuilder: (_) => [
                PopupMenuItem(
                  value: 'open',
                  onTap: () => showDialog<void>(
                    context: context,
                    builder: (_) => const AlertDialog(title: Text('Opened')),
                  ),
                  child: const Text('Open'),
                ),
              ],
              child: const Text('Menu'),
            ),
          ),
        ),
      ),
    );

    final barriersBefore = find.byType(ModalBarrier).evaluate().length;
    await tester.tap(find.text('Menu'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle(
      const Duration(milliseconds: 50),
      EnginePhase.sendSemanticsUpdate,
      const Duration(seconds: 2),
    );
    expect(find.text('Opened'), findsOneWidget);

    // Dismiss the dialog and ensure no orphaned non-dismissible scrim remains.
    Navigator.of(tester.element(find.text('Opened'))).pop();
    await tester.pumpAndSettle();
    expect(find.text('Opened'), findsNothing);
    expect(find.byType(ModalBarrier).evaluate().length, barriersBefore);
  });

  testWidgets('mobile selection toolbar updates Paste reactively when '
      'Clipboard.hasStrings resolves after focus', (tester) async {
    Completer<Map<String, bool>>? pending;
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.hasStrings') {
        return pending?.future ?? {'value': false};
      }
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );

    final controller = TextEditingController(text: 'Hello world');
    final focus = FocusNode();
    addTearDown(controller.dispose);
    addTearDown(focus.dispose);

    await tester.pumpWidget(
      MaterialApp(
        theme: nexLightTheme(),
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: SizedBox(
            width: 320,
            child: NexParagraphEditor(
              controller: controller,
              focusNode: focus,
              asField: true,
              minLines: 2,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    focus.requestFocus();
    await tester.pumpAndSettle();
    pending = Completer<Map<String, bool>>();
    await selectNexWord(tester, 2);
    final toolbar = find.byKey(DocumentKeys.mobileToolbar);
    final paste = find.descendant(
      of: toolbar,
      matching: find.byTooltip('Paste'),
    );
    expect(toolbar, findsOneWidget);
    expect(paste, findsNothing);

    pending.complete({'value': true});
    await tester.pumpAndSettle();
    expect(paste, findsOneWidget);
    expect(controller.selection.textInside(controller.text), 'Hello');
  });

  test('nexVisualSelectionInLayout handles selection ending at soft-wrap '
      'boundary on the same line', () {
    // Offset 0 is at x=0, y=0 (line 1). Offset 10 has upstream on line 1
    // (x=100, y=0) and downstream wrapped to line 2 (x=0, y=24).
    Rect rectFor(TextPosition pos) {
      if (pos.offset == 0) return const Rect.fromLTWH(0, 0, 2, 20);
      if (pos.offset == 10 && pos.affinity == TextAffinity.upstream) {
        return const Rect.fromLTWH(100, 0, 2, 20);
      }
      return const Rect.fromLTWH(0, 24, 2, 20);
    }

    final rightEdge = nexVisualSelectionInLayout(
      const TextSelection(baseOffset: 0, extentOffset: 10),
      forward: true,
      rectForCaret: rectFor,
    );
    expect(
      rightEdge,
      const TextPosition(offset: 10, affinity: TextAffinity.upstream),
    );

    final leftEdge = nexVisualSelectionInLayout(
      const TextSelection(baseOffset: 0, extentOffset: 10),
      forward: false,
      rectForCaret: rectFor,
    );
    expect(leftEdge, const TextPosition(offset: 0));
  });
}
