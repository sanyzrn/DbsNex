import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/l10n/app_localizations.dart';
import 'package:nex_client/widgets/capture_sheet.dart';
import 'package:nex_client/widgets/nex_dialog.dart';
import 'package:nex_client/widgets/nex_text_field.dart';
import 'package:nex_client/widgets/nex_paragraph_editor.dart';
import 'package:nex_ui/nex_ui.dart';

import 'support/nex_harness.dart';
import 'support/text_input.dart';

void main() {
  late NexTestHarness harness;

  setUp(() async {
    harness = await NexTestHarness.create(name: 'nex_capture_kinds_');
  });

  tearDown(() async {
    await harness.dispose();
  });

  Future<void> open(WidgetTester tester, {String language = 'en'}) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: nexLightTheme(),
        locale: Locale(language),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () => nexShowSheet<void>(
                  context: context,
                  builder: (_) => CaptureSheet(
                    services: harness.services,
                    preferences: harness.preferences,
                    onCamera: () {},
                    onGallery: () {},
                    onFile: () {},
                  ),
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    // The keyboard is up for the whole round trip.
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    addTearDown(tester.view.resetViewInsets);
    await tester.pumpAndSettle();
  }

  for (final language in ['fa', 'en']) {
    testWidgets('empty capture keeps the same box across modes ($language)', (
      tester,
    ) async {
      await open(tester, language: language);
      final sheet = find.byType(CaptureSheet);
      final l10n = AppLocalizations.of(tester.element(sheet));
      final row = find.byType(NexTextField);
      final initial = tester.getRect(row);
      final box = find.byKey(const ValueKey('capture-composer-box'));
      final initialBox = tester.getRect(box);
      for (final label in [
        l10n.checklist,
        l10n.link,
        l10n.code,
        l10n.captureKindNote,
      ]) {
        await tester.tap(
          find.descendant(of: sheet, matching: find.text(label)),
        );
        await tester.pumpAndSettle();
        final rtl = language == 'fa' && label != l10n.code;
        final expected = language == 'fa' && label == l10n.code
            ? initial.translate(-NexSpacing.md, 0)
            : initial;
        expect(tester.getRect(row), expected, reason: label);
        expect(tester.getRect(box), initialBox, reason: label);
        final logicalStart = rtl
            ? initialBox.right - expected.right
            : expected.left - initialBox.left;
        expect(logicalStart, NexSpacing.md + 1);
        if (label == l10n.code) {
          final input = tester.widget<NexTextField>(row);
          expect(input.textDirection, TextDirection.ltr);
          expect(input.decoration.hintText, 'Paste or type code');
        }
      }
    });
  }

  for (final language in ['fa', 'en']) {
    testWidgets(
      'draft bin uses only the trailing gutter in every kind ($language)',
      (tester) async {
        await open(tester, language: language);
        final sheet = find.byType(CaptureSheet);
        final l10n = AppLocalizations.of(tester.element(sheet));
        final row = find.byType(NexTextField);
        final box = find.byKey(const ValueKey('capture-composer-box'));
        final discard = find.byKey(const ValueKey('capture-discard-draft'));
        for (final label in [
          l10n.captureKindNote,
          l10n.checklist,
          l10n.link,
          l10n.code,
        ]) {
          await tester.tap(
            find.descendant(of: sheet, matching: find.text(label)),
          );
          await tester.pumpAndSettle();
          final empty = tester.getRect(row);
          final outer = tester.getRect(box);
          final rtl = language == 'fa' && label != l10n.code;
          expect(empty.top - outer.top, NexSpacing.xs + 1);
          expect(outer.bottom - empty.bottom, NexSpacing.xs + 1);
          expect(
            rtl ? outer.right - empty.right : empty.left - outer.left,
            NexSpacing.md + 1,
          );
          expect(
            rtl ? empty.left - outer.left : outer.right - empty.right,
            nexMinTapTarget - NexSpacing.md + 1,
          );
          await enterNexText(tester, nexInputs(), 'Test');
          await tester.pumpAndSettle();
          final typedRect = tester.getRect(row);
          final typedBox = tester.getRect(box);
          expect(typedRect.size, empty.size);
          expect(typedRect.left - typedBox.left, empty.left - outer.left);
          expect(discard, findsOneWidget);
          final target = tester.getRect(discard);
          expect(target.size, const Size.square(nexMinTapTarget));
          expect(target.overlaps(typedRect), isFalse);
          final glyph = tester.getRect(
            find.descendant(
              of: discard,
              matching: find.byIcon(Icons.delete_outline_rounded),
            ),
          );
          expect(typedBox.contains(glyph.topLeft), isTrue);
          expect(typedBox.contains(glyph.bottomRight), isTrue);
          expect(
            glyph.top - typedBox.top,
            lessThanOrEqualTo(NexSpacing.sm + 2),
          );
          if (rtl) {
            expect(glyph.right, lessThanOrEqualTo(typedRect.left));
          } else {
            expect(glyph.left, greaterThanOrEqualTo(typedRect.right));
          }
          await enterNexText(tester, nexInputs(), '');
          await tester.pumpAndSettle();
          expect(discard, findsNothing);
          expect(tester.getSize(row), empty.size);
        }
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('capture kinds keep the text, caret and keyboard', (
    tester,
  ) async {
    await open(tester);
    final l10n = AppLocalizations.of(tester.element(find.byType(CaptureSheet)));
    final row = find.byType(NexTextField);
    final field = find.byType(NexTextField);
    NexTextField input() => tester.widget<NexTextField>(field);

    await enterNexText(tester, nexInputs(), 'سلام!\nHello.');
    await tester.pumpAndSettle();
    final controller = input().controller;
    const selection = TextSelection.collapsed(offset: 8);
    controller.selection = selection;
    await tester.pumpAndSettle();
    final layout = tester.getRect(row);

    for (final label in [
      l10n.code,
      l10n.captureKindNote,
      l10n.checklist,
      l10n.link,
      l10n.captureKindNote,
    ]) {
      tester.testTextInput.log.clear();
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
      expect(input().controller, same(controller));
      expect(controller.text, 'سلام!\nHello.');
      expect(controller.selection, selection, reason: label);
      expect(input().focusNode!.hasFocus, isTrue, reason: label);
      expect(
        tester.testTextInput.log.map((call) => call.method),
        isNot(contains('TextInput.hide')),
        reason: label,
      );
      final now = tester.getRect(row);
      expect(now.size, layout.size, reason: label);
      expect(now.bottom, lessThanOrEqualTo(500));
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('wrapped input keeps its capture box size on mode switches', (
    tester,
  ) async {
    await open(tester);
    final l10n = AppLocalizations.of(tester.element(find.byType(CaptureSheet)));
    final row = find.byType(NexTextField);
    final emptyHeight = tester.getSize(row).height;
    await enterNexText(tester, nexInputs(), '${'سلام Hello World ' * 6}🙂');
    await tester.pumpAndSettle();
    final initial = tester.getSize(row);
    expect(initial.height, greaterThan(emptyHeight));
    for (final label in [
      l10n.code,
      l10n.checklist,
      l10n.link,
      l10n.captureKindNote,
    ]) {
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
      expect(tester.getSize(row), initial, reason: label);
    }
    await enterNexText(tester, nexInputs(), 'Hello');
    await tester.pumpAndSettle();
    expect(tester.getSize(row).height, emptyHeight);
  });

  testWidgets('a Code box is a code field, and stops being one', (
    tester,
  ) async {
    await open(tester);
    final l10n = AppLocalizations.of(tester.element(find.byType(CaptureSheet)));
    TextField widget() => tester.widget<TextField>(find.byType(TextField));
    NexTextField field() =>
        tester.widget<NexTextField>(find.byType(NexTextField));
    bool code() => widget().inputFormatters != null;

    expect(find.byType(NexParagraphEditor), findsOneWidget);

    await tester.tap(find.text(l10n.code));
    await tester.pumpAndSettle();
    expect(
      code(),
      isTrue,
      reason: 'the editor pairs and indents only when told it is code',
    );
    expect(field().monospace, isTrue);
    expect(field().textDirection, TextDirection.ltr);

    await tester.tap(find.text(l10n.captureKindNote));
    await tester.pumpAndSettle();
    expect(find.byType(NexParagraphEditor), findsOneWidget);
    expect(field().textDirection, isNull);
  });
}
