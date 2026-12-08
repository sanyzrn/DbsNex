import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/l10n/app_localizations.dart';
import 'package:nex_client/widgets/nex_paragraph_editor.dart';
import 'package:super_editor/src/test/ime.dart';
import 'package:super_editor/super_editor.dart';
import 'package:super_editor/super_editor_test.dart'
    show SuperEditorInspector, SuperEditorRobot;

/// The caret in a bounded paragraph field: visible when a long draft opens,
/// when the text is typed or pasted, when the keyboard takes room, and after
/// every arrow-key step. Persian and English share each case.
void main() {
  const persian = 'سلام دنیا، این یک یادداشت بلند است';
  const english = 'Hello world, this is a long note';
  final mixedDraft = List.generate(
    14,
    (i) => i.isEven ? '$persian $i' : '$english $i',
  ).join('\n');

  Future<TextEditingController> pumpEditor(
    WidgetTester tester, {
    required String text,
    TextSelection? selection,
    bool autofocus = true,
    int minLines = 3,
    int maxLines = 3,
  }) async {
    final controller = TextEditingController(text: text);
    if (selection != null) controller.selection = selection;
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: Column(
              children: [
                SizedBox(
                  width: 320,
                  height: (220 - MediaQuery.viewInsetsOf(context).bottom).clamp(
                    72.0,
                    220.0,
                  ),
                  child: NexParagraphEditor(
                    controller: controller,
                    autofocus: autofocus,
                    minLines: minLines,
                    maxLines: maxLines,
                  ),
                ),
              ],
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

  Rect caretRect(WidgetTester tester) {
    final layout = SuperEditorInspector.findDocumentLayout(
      find.byType(SuperEditor),
    );
    final selection = engine(tester).composer.selection!;
    final rect = layout.getRectForPosition(selection.extent)!;
    final origin = layout.getGlobalOffsetFromDocumentOffset(rect.topLeft);
    return Rect.fromLTWH(
      origin.dx,
      origin.dy,
      rect.width == 0 ? 1 : rect.width,
      rect.height,
    );
  }

  double scrollOffset(WidgetTester tester) => tester
      .state<ScrollableState>(
        find.descendant(
          of: find.byType(SuperEditor),
          matching: find.byType(Scrollable),
        ),
      )
      .position
      .pixels;

  Future<void> typeThroughIme(
    WidgetTester tester,
    String inserted, {
    bool composing = false,
    bool settle = true,
  }) async {
    final client = imeClientGetter();
    final state = tester.testTextInput.editingState!;
    final text = state['text']! as String;
    final at = (state['selectionExtent'] as int?) ?? text.length;
    client.updateEditingValueWithDeltas([
      TextEditingDeltaInsertion(
        oldText: text,
        textInserted: inserted,
        insertionOffset: at,
        selection: TextSelection.collapsed(offset: at + inserted.length),
        composing: composing
            ? TextRange(start: at, end: at + inserted.length)
            : TextRange.empty,
      ),
    ]);
    if (settle) {
      await tester.pumpAndSettle();
    } else {
      await tester.pump();
    }
  }

  Future<void> press(
    WidgetTester tester,
    LogicalKeyboardKey key, {
    bool settle = true,
  }) async {
    await simulateKeyDownEvent(key);
    await simulateKeyUpEvent(key);
    if (settle) {
      await tester.pumpAndSettle();
    } else {
      await tester.pump();
    }
  }

  void expectCaretVisible(WidgetTester tester) {
    final field = tester.getRect(find.byType(SuperEditor));
    final caret = caretRect(tester);
    expect(
      caret.top,
      greaterThanOrEqualTo(field.top - 0.5),
      reason: 'caret $caret above the field $field',
    );
    expect(
      caret.bottom,
      lessThanOrEqualTo(field.bottom + 0.5),
      reason: 'caret $caret below the field $field',
    );
  }

  group('opening and editing a long draft', () {
    testWidgets(
      'a capped field opens with the end of a mixed draft in view',
      (tester) async {
        await pumpEditor(tester, text: mixedDraft);
        expectCaretVisible(tester);
        expect(scrollOffset(tester), greaterThan(0));
      },
      variant: const TargetPlatformVariant({
        TargetPlatform.android,
        TargetPlatform.windows,
      }),
    );

    testWidgets('typing into a two-line field keeps the whole caret visible', (
      tester,
    ) async {
      final controller = await pumpEditor(
        tester,
        text: '',
        minLines: 1,
        maxLines: 2,
      );
      for (var line = 0; line < 5; line++) {
        await typeThroughIme(tester, '$persian $line\n');
        expectCaretVisible(tester);
      }
      expect(controller.text, List.generate(5, (i) => '$persian $i\n').join());
      expect(scrollOffset(tester), greaterThan(0));
    });

    testWidgets(
      'typing a Persian line at the end keeps the new caret in view',
      (tester) async {
        await pumpEditor(tester, text: mixedDraft);
        await typeThroughIme(tester, '\nاین خط تازه نوشته شده است');
        expectCaretVisible(tester);
      },
    );

    testWidgets('IME composition commits mixed lines and reveals the caret', (
      tester,
    ) async {
      final controller = await pumpEditor(tester, text: mixedDraft);
      const inserted = ' می\u200Cشود\nA new line\nاین هم یک خط تازه است';
      await typeThroughIme(tester, inserted, composing: true);
      expect(controller.text, '$mixedDraft$inserted');
      expect(controller.value.composing, TextRange.empty);
      expectCaretVisible(tester);
    });

    testWidgets('pasting mixed lines keeps the caret in view', (tester) async {
      final controller = await pumpEditor(tester, text: mixedDraft);
      const pasted = '$persian\n$english\n$persian';
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.getData') return {'text': pasted};
        return null;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
      );

      await simulateKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await press(tester, LogicalKeyboardKey.keyV);
      await simulateKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pumpAndSettle();
      expect(controller.text, '$mixedDraft$pasted');
      expect(controller.selection.extentOffset, controller.text.length);
      expectCaretVisible(tester);
    });

    testWidgets('a draft written in from outside keeps the caret in view', (
      tester,
    ) async {
      final controller = await pumpEditor(tester, text: 'کوتاه');
      final restored = List.generate(
        10,
        (i) => i.isEven ? '$persian $i' : '$english $i',
      ).join('\n');
      controller.text = restored;
      await tester.pumpAndSettle();
      expectCaretVisible(tester);
    });
  });

  group('the keyboard taking room', () {
    testWidgets('a shorter field scrolls the caret back into view', (
      tester,
    ) async {
      tester.view.viewInsets = const FakeViewPadding(bottom: 0);
      addTearDown(tester.view.resetViewInsets);
      await pumpEditor(tester, text: mixedDraft, maxLines: 8);
      final fieldBefore = tester.getRect(find.byType(SuperEditor));
      expectCaretVisible(tester);

      tester.view.viewInsets = const FakeViewPadding(bottom: 96);
      await tester.pumpAndSettle();
      final fieldAfter = tester.getRect(find.byType(SuperEditor));
      expect(fieldAfter.height, lessThan(fieldBefore.height));
      expectCaretVisible(tester);
    });

    // The engine's Android interactor answers a metrics change — the
    // keyboard animating in — by jumping the old caret back into view, even
    // when the finger is mid-drag over the text and never touched the caret.
    // These hold that geometry alone cannot own the viewport again.

    /// The long note from the sheet's perspective: dozens of paragraphs in
    /// a fixed-height box, so the editor's own viewport has real distance
    /// to scroll (mixedDraft's 14 lines are too short to fling).
    final longNote = List.generate(
      60,
      (i) => i.isEven ? '$persian $i' : '$english $i',
    ).join('\n');

    /// Pumps a full-height note editor the way the note sheet does: the
    /// viewport is the editor's own, and it is tall enough to scroll.
    Future<void> pumpNote(WidgetTester tester, {required String text}) async {
      tester.view.physicalSize = const Size(900, 1800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      tester.view.viewInsets = const FakeViewPadding(bottom: 0);
      addTearDown(tester.view.resetViewInsets);
      final controller = TextEditingController(text: text);
      controller.selection = TextSelection.collapsed(offset: text.length);
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 320,
                height: 300,
                child: NexParagraphEditor(
                  controller: controller,
                  autofocus: true,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    /// Drags the note's viewport up with a finger that stays down, and
    /// returns the gesture so the caller can end it later.
    Future<TestGesture> dragUpwardAndHold(WidgetTester tester) async {
      final gesture = await tester.createGesture();
      await gesture.down(tester.getCenter(find.byType(SuperEditor)));
      for (var i = 0; i < 6; i++) {
        await gesture.moveBy(const Offset(0, 40));
        await tester.pump(const Duration(milliseconds: 16));
      }
      return gesture;
    }

    testWidgets(
      'the keyboard animating in mid-drag does not reclaim the viewport',
      (tester) async {
        await pumpNote(tester, text: longNote);
        // The caret sits at the end of the note, parked at the bottom.
        final parked = scrollOffset(tester);
        expect(parked, greaterThan(0));

        final gesture = await dragUpwardAndHold(tester);
        final dragged = scrollOffset(tester);
        expect(
          dragged,
          lessThan(parked - 100),
          reason: 'the manual drag must scroll the viewport up',
        );

        // The keyboard animates in while the finger is still down. The old
        // caret is far below; geometry alone must not take the view back.
        tester.view.viewInsets = const FakeViewPadding(bottom: 96);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        expect(
          (scrollOffset(tester) - dragged).abs(),
          lessThan(48),
          reason: 'the inset change must not hijack the manual scroll',
        );

        await gesture.up();
        await tester.pumpAndSettle();
      },
      variant: const TargetPlatformVariant({TargetPlatform.android}),
    );

    testWidgets(
      'a fling settling under an inset change keeps its resting place',
      (tester) async {
        await pumpNote(tester, text: longNote);
        final parked = scrollOffset(tester);
        expect(parked, greaterThan(0));

        // A flick: drag up, then several fast moves before release so the
        // ballistic activity carries real momentum.
        final gesture = await tester.createGesture();
        await gesture.down(tester.getCenter(find.byType(SuperEditor)));
        for (var i = 0; i < 6; i++) {
          await gesture.moveBy(const Offset(0, 40));
          await tester.pump(const Duration(milliseconds: 16));
        }
        final dragged = scrollOffset(tester);
        expect(dragged, lessThan(parked));
        for (var i = 0; i < 8; i++) {
          await gesture.moveBy(
            const Offset(0, 60),
            timeStamp: Duration(milliseconds: 96 + i * 8),
          );
        }
        await gesture.up(timeStamp: const Duration(milliseconds: 200));

        // The fling is in flight. Now the keyboard insets change mid-flight.
        tester.view.viewInsets = const FakeViewPadding(bottom: 96);
        await tester.pump(const Duration(milliseconds: 100));
        final mid = scrollOffset(tester);
        expect(
          mid,
          lessThan(dragged),
          reason: 'the momentum must be carrying the viewport up',
        );
        await tester.pumpAndSettle();
        final settled = scrollOffset(tester);
        // The momentum carried the viewport up, and it stayed there — the
        // caret never moved, so nothing may pull the view back down to it.
        expect(
          settled,
          lessThan(dragged),
          reason: 'the fling must rest where the reader flung it',
        );
        // And it never went back to the old caret's parked offset either.
        expect((settled - parked).abs(), greaterThan(200));
      },
      variant: const TargetPlatformVariant({TargetPlatform.android}),
    );

    testWidgets(
      'a deliberate edit after a manual scroll still reveals the caret',
      (tester) async {
        await pumpNote(tester, text: longNote);
        final parked = scrollOffset(tester);

        // The reader drags up, away from the caret at the end...
        final gesture = await dragUpwardAndHold(tester);
        final dragged = scrollOffset(tester);
        expect(dragged, lessThan(parked - 100));
        await gesture.up();
        tester.view.viewInsets = const FakeViewPadding(bottom: 96);
        // Type before pumping a frame or waiting for the scroll to settle.
        await typeThroughIme(tester, '!', settle: false);
        expect(
          scrollOffset(tester),
          greaterThan(dragged),
          reason: 'the edit must move the scroll position in the first frame',
        );
        await tester.pump();
        expectCaretVisible(tester);
      },
      variant: const TargetPlatformVariant({TargetPlatform.android}),
    );

    testWidgets(
      'an arrow-key caret move after a manual scroll still reveals the caret',
      (tester) async {
        await pumpNote(tester, text: longNote);
        final parked = scrollOffset(tester);

        final gesture = await dragUpwardAndHold(tester);
        final dragged = scrollOffset(tester);
        expect(dragged, lessThan(parked - 100));
        await gesture.up();
        tester.view.viewInsets = const FakeViewPadding(bottom: 96);
        await press(tester, LogicalKeyboardKey.arrowUp, settle: false);
        expect(scrollOffset(tester), greaterThan(dragged));
        await tester.pump();
        expectCaretVisible(tester);
      },
      variant: const TargetPlatformVariant({TargetPlatform.android}),
    );

    testWidgets(
      'dragging an Android selection handle still auto-scrolls across a resize',
      (tester) async {
        await pumpNote(tester, text: longNote);
        final scroll = await dragUpwardAndHold(tester);
        await scroll.up();
        await tester.pumpAndSettle();

        final editor = find.byType(SuperEditor);
        final field = tester.getRect(editor);
        final layout = SuperEditorInspector.findDocumentLayout(editor);
        final point = layout.getDocumentOffsetFromAncestorOffset(field.center);
        final position = layout.getDocumentPositionNearestToOffset(point)!;
        await tester.doubleTapAtDocumentPosition(position, editor);
        await tester.pumpAndSettle();

        final handle = find.byKey(DocumentKeys.downstreamHandle);
        expect(handle, findsOneWidget);
        final center = tester.getCenter(handle);
        final drag = await tester.startGesture(center);
        await drag.moveBy(const Offset(0, 28));
        await drag.moveTo(Offset(center.dx, field.bottom - 4));
        final before = scrollOffset(tester);
        tester.view.viewInsets = const FakeViewPadding(bottom: 96);
        await tester.pump(const Duration(milliseconds: 16));
        await drag.moveBy(const Offset(0, 2));
        for (var i = 0; i < 8; i++) {
          await tester.pump(const Duration(milliseconds: 16));
        }
        expect(scrollOffset(tester), greaterThan(before + 8));
        await drag.up();
        await tester.pumpAndSettle();
        expect(engine(tester).composer.selection?.isCollapsed, isFalse);
      },
      variant: const TargetPlatformVariant({TargetPlatform.android}),
    );

    testWidgets(
      'refocusing after manual reading reveals the caret on the first frame',
      (tester) async {
        await pumpNote(tester, text: longNote);
        final parked = scrollOffset(tester);
        final drag = await dragUpwardAndHold(tester);
        expect(scrollOffset(tester), lessThan(parked - 100));
        await drag.up();

        final focus = tester
            .widget<SuperEditor>(find.byType(SuperEditor))
            .focusNode!;
        focus.unfocus();
        await tester.pump();
        tester.view.viewInsets = const FakeViewPadding(bottom: 96);
        focus.requestFocus();
        await tester.pump();
        await tester.pump();
        expectCaretVisible(tester);
      },
      variant: const TargetPlatformVariant({TargetPlatform.android}),
    );
  });

  group('arrow keys scroll one line at a time', () {
    testWidgets('Up from the end does not jump to the document end', (
      tester,
    ) async {
      await pumpEditor(tester, text: mixedDraft);
      final lineHeight = caretRect(tester).height;
      final start = scrollOffset(tester);
      // The line above the last one is already on screen at the end of the
      // note, so the first step must not move the view at all.
      await press(tester, LogicalKeyboardKey.arrowUp);
      expect(scrollOffset(tester), start);
      expectCaretVisible(tester);

      // The next step leaves the visible lines: one line of scroll, not the
      // touch handle's 48 px clearance.
      await press(tester, LogicalKeyboardKey.arrowUp);
      final moved = start - scrollOffset(tester);
      expect(moved, greaterThan(0));
      expect(moved, lessThanOrEqualTo(lineHeight + 0.5));
      expectCaretVisible(tester);
    });

    testWidgets('Down at the end, which moves nothing, leaves a wheel alone', (
      tester,
    ) async {
      // The caret is already at the end of the note: Down moves nothing, so
      // nothing may be left waiting for a frame — a wheel scroll right after
      // it must stay where the reader put it.
      await pumpEditor(tester, text: mixedDraft);
      final parked = scrollOffset(tester);
      final caret = caretRect(tester);
      expect(parked, greaterThan(0));

      await simulateKeyDownEvent(LogicalKeyboardKey.arrowDown);
      await simulateKeyUpEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      expect(caretRect(tester), caret);
      expect(scrollOffset(tester), parked);

      final pointer = TestPointer(1, PointerDeviceKind.mouse);
      await tester.sendEventToBinding(
        pointer.hover(tester.getCenter(find.byType(SuperEditor))),
      );
      await tester.sendEventToBinding(pointer.scroll(const Offset(0, -48)));
      final wheeled = scrollOffset(tester);
      expect(wheeled, lessThan(parked));

      await tester.pump();
      expect(scrollOffset(tester), wheeled);
      await tester.pumpAndSettle();
      expect(scrollOffset(tester), wheeled);
    });

    testWidgets('a wheel takes over before a real arrow move is laid out', (
      tester,
    ) async {
      await pumpEditor(tester, text: mixedDraft);
      final parked = scrollOffset(tester);
      await simulateKeyDownEvent(LogicalKeyboardKey.arrowUp);
      await simulateKeyUpEvent(LogicalKeyboardKey.arrowUp);

      final pointer = TestPointer(1, PointerDeviceKind.mouse);
      await tester.sendEventToBinding(
        pointer.hover(tester.getCenter(find.byType(SuperEditor))),
      );
      await tester.sendEventToBinding(pointer.scroll(const Offset(0, -48)));
      final wheeled = scrollOffset(tester);
      expect(wheeled, lessThan(parked));
      await tester.pumpAndSettle();
      expect(scrollOffset(tester), wheeled);
    });

    testWidgets(
      'crossing the viewport edge never renders a handle jump',
      (tester) async {
        await pumpEditor(
          tester,
          text: mixedDraft,
          selection: const TextSelection.collapsed(offset: 0),
        );
        await press(tester, LogicalKeyboardKey.arrowDown);
        final lineHeight = caretRect(tester).height;
        await simulateKeyDownEvent(LogicalKeyboardKey.arrowDown);
        await simulateKeyUpEvent(LogicalKeyboardKey.arrowDown);

        await tester.pump();
        expect(scrollOffset(tester), inInclusiveRange(0, lineHeight));
        await tester.pump();
        expectCaretVisible(tester);
        final firstReveal = caretRect(tester);
        final viewport = tester.getRect(find.byType(SuperEditor));
        expect(viewport.bottom - firstReveal.bottom, closeTo(8, 1));

        await tester.pumpAndSettle();
        expect(caretRect(tester), firstReveal);
      },
      variant: const TargetPlatformVariant({
        TargetPlatform.android,
        TargetPlatform.windows,
      }),
    );

    testWidgets('Down from the top steps by a line and keeps a margin', (
      tester,
    ) async {
      await pumpEditor(
        tester,
        text: mixedDraft,
        selection: const TextSelection.collapsed(offset: 0),
      );
      expect(scrollOffset(tester), 0);
      final lineHeight = caretRect(tester).height;
      await press(tester, LogicalKeyboardKey.arrowDown);
      expect(scrollOffset(tester), 0);
      await press(tester, LogicalKeyboardKey.arrowDown);
      final scrolled = scrollOffset(tester);
      expect(scrolled, greaterThan(0));
      expect(scrolled, lessThan(lineHeight));
      expectCaretVisible(tester);
      final field = tester.getRect(find.byType(SuperEditor));
      expect(field.bottom - caretRect(tester).bottom, closeTo(8, 1));
      for (var i = 0; i < 5; i++) {
        final before = scrollOffset(tester);
        await press(tester, LogicalKeyboardKey.arrowDown);
        final moved = scrollOffset(tester) - before;
        expect(moved, greaterThanOrEqualTo(0));
        expect(moved, lessThanOrEqualTo(lineHeight + 0.5));
        expectCaretVisible(tester);
      }
    });

    testWidgets('every vertical step in a Persian note stays in view', (
      tester,
    ) async {
      final persianDraft = List.generate(
        12,
        (i) => 'خط شماره $i — $persian',
      ).join('\n');
      await pumpEditor(tester, text: persianDraft);
      final lineHeight = caretRect(tester).height;
      for (var i = 0; i < 8; i++) {
        final before = scrollOffset(tester);
        await press(tester, LogicalKeyboardKey.arrowUp);
        final moved = (scrollOffset(tester) - before).abs();
        expect(moved, lessThanOrEqualTo(lineHeight + 0.5));
        expectCaretVisible(tester);
      }
      for (var i = 0; i < 8; i++) {
        final before = scrollOffset(tester);
        await press(tester, LogicalKeyboardKey.arrowDown);
        final moved = (scrollOffset(tester) - before).abs();
        expect(moved, lessThanOrEqualTo(lineHeight + 0.5));
        expectCaretVisible(tester);
      }
    });
  });

  group('behaviour the field must keep', () {
    testWidgets('a controller with no caret stays untouched on mount', (
      tester,
    ) async {
      // The field's fallback caret is internal until the caller gives one:
      // opening a form must not mark it as edited.
      final controller = await pumpEditor(
        tester,
        text: mixedDraft,
        autofocus: false,
      );
      expect(controller.selection.isValid, isFalse);
    });

    testWidgets('a compound emoji still moves as one letter', (tester) async {
      final controller = await pumpEditor(
        tester,
        text: 'a👩‍💻b',
        selection: const TextSelection.collapsed(offset: 1),
      );
      await press(tester, LogicalKeyboardKey.arrowRight);
      expect(controller.selection.extentOffset, 6);
      await press(tester, LogicalKeyboardKey.arrowRight);
      expect(controller.selection.extentOffset, 7);
      await press(tester, LogicalKeyboardKey.arrowLeft);
      expect(controller.selection.extentOffset, 6);
      await press(tester, LogicalKeyboardKey.arrowLeft);
      expect(controller.selection.extentOffset, 1);
    });
  });
}
