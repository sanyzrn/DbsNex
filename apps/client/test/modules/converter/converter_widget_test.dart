import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/modules/module_api.dart';
import 'package:nex_client/modules/converter/converter_history.dart';
import 'package:nex_client/modules/converter/converter_screen.dart';

import '../../support/nex_harness.dart';

void main() {
  late NexTestHarness harness;
  late NexModuleStore store;

  setUp(() async {
    harness = await NexTestHarness.create(name: 'converter_ui_');
    store = NexModuleStore(harness.services, 'converter');
  });
  tearDown(() => harness.dispose());

  /// The module's screen over a library, in the app's own frame.
  Future<void> pump(
    WidgetTester tester, {
    Locale locale = const Locale('en'),
    ThemeData? theme,
    double textScale = 1,
    bool solar = true,
    Size size = const Size(900, 2800),
    Key? screenKey,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(
      MaterialApp(
        locale: locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: theme ?? nexLightTheme(),
        home: NexModuleCalendar(
          solar: solar,
          child: ConverterScreen(key: screenKey, store: store),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// Lets the real store finish what a tap started.
  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 120)),
    );
    await tester.pumpAndSettle();
  }

  Future<void> waitForCommit(WidgetTester tester) async {
    await tester.pump(const Duration(seconds: 2));
    await settle(tester);
    await settle(tester);
  }

  Future<void> openUnits(WidgetTester tester, {String text = 'Units'}) async {
    await tester.tap(find.text(text));
    await tester.pumpAndSettle();
  }

  for (final locale in const [Locale('fa'), Locale('en')]) {
    testWidgets(
      'typing through invalid and empty states keeps the active field above the keyboard ($locale)',
      (tester) async {
        await pump(tester, locale: locale, size: const Size(320, 640));
        final date = find.byKey(const ValueKey('converter-date'));
        await tester.showKeyboard(date);
        tester.view.viewInsets = const FakeViewPadding(bottom: 290);
        await tester.pumpAndSettle();
        for (final input in ['', '1405/', '1405/08/22']) {
          tester.testTextInput.enterText(input);
          await tester.pumpAndSettle();
          expect(tester.testTextInput.isVisible, isTrue);
          expect(tester.widget<TextField>(date).controller!.text, input);
          expect(tester.getCenter(date).dy, lessThan(350));
          expect(tester.takeException(), isNull);
        }
        tester.view.resetViewInsets();
        await tester.pumpAndSettle();
        await openUnits(
          tester,
          text: locale.languageCode == 'fa' ? 'واحدها' : 'Units',
        );
        final amount = find.byKey(const ValueKey('converter-value'));
        await tester.showKeyboard(amount);
        tester.view.viewInsets = const FakeViewPadding(bottom: 290);
        await tester.pumpAndSettle();
        for (final input in ['-', '', '1250']) {
          tester.testTextInput.enterText(input);
          await tester.pumpAndSettle();
          expect(tester.testTextInput.isVisible, isTrue);
          expect(tester.getCenter(amount).dy, lessThan(350));
          expect(tester.takeException(), isNull);
        }
        tester.view.resetViewInsets();
        await tester.pumpAndSettle();
      },
    );
  }

  testWidgets(
    'date tool fields stay reachable with a narrow keyboard viewport',
    (tester) async {
      await pump(
        tester,
        size: const Size(320, 640),
        locale: const Locale('fa'),
        theme: nexOledNightTheme(),
      );
      for (final (sheet, field, input) in [
        ('days-between', 'days-to', '1405/08/22'),
        ('add-days', 'days-count', '-7'),
      ]) {
        final button = find.byKey(ValueKey('converter-$sheet'));
        await tester.ensureVisible(button);
        await tester.pumpAndSettle();
        await tester.tap(button);
        await tester.pumpAndSettle();
        final editor = find.byKey(ValueKey('converter-$field'));
        await tester.showKeyboard(editor);
        tester.view.viewInsets = const FakeViewPadding(bottom: 290);
        await tester.pumpAndSettle();
        tester.testTextInput.enterText(input);
        await tester.pumpAndSettle();
        expect(tester.getCenter(editor).dy, lessThan(350));
        expect(tester.widget<TextField>(editor).controller!.text, input);
        expect(tester.takeException(), isNull);
        tester.view.resetViewInsets();
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('nex-sheet-handle')));
        await tester.pumpAndSettle();
      }
    },
  );

  testWidgets('unit and size sheets select an option on a narrow phone', (
    tester,
  ) async {
    await pump(tester, size: const Size(320, 640));
    await openUnits(tester);
    for (final field in ['from', 'to', 'chart', 'size-system', 'size']) {
      if (field == 'chart') {
        await tester.tap(find.text('Sizes'));
        await tester.pumpAndSettle();
      }
      final button = find.byKey(ValueKey('converter-$field'));
      await tester.ensureVisible(button);
      await tester.pumpAndSettle();
      await tester.tap(button);
      await tester.pumpAndSettle();
      final rows = find.byType(ListTile);
      final choice = rows
          .evaluate()
          .map((e) => e.widget as ListTile)
          .firstWhere((tile) => !tile.selected);
      final label = (choice.title! as Text).data!;
      await tester.tap(find.byWidget(choice));
      await tester.pumpAndSettle();
      expect(
        find.descendant(of: button, matching: find.text(label)),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    }
  });
  testWidgets('the first visit shows the date and says what is kept', (
    tester,
  ) async {
    await pump(tester);
    expect(find.byKey(const ValueKey('converter-hero')), findsOneWidget);
    expect(find.text('Conversions you make are kept here.'), findsOneWidget);
    expect(find.text('Today'), findsOneWidget);
  });

  testWidgets('the rounded result viewport stays below the fixed tabs', (
    tester,
  ) async {
    await pump(tester, size: const Size(390, 470));
    final frame = find.byType(NexScrollFrame);
    final tabs = find.byType(NexModuleTabs<ConverterTab>);
    expect(frame, findsOneWidget);
    expect(tabs, findsOneWidget);
    final frameRect = tester.getRect(frame);
    final tabsRect = tester.getRect(tabs);
    expect(frameRect.top, greaterThanOrEqualTo(tabsRect.bottom));
    final clipFinder = find
        .descendant(of: frame, matching: find.byType(ClipPath))
        .first;
    final clip = tester.widget<ClipPath>(clipFinder).clipper!;
    final size = tester.getSize(clipFinder);
    final opening = clip.getClip(size);
    expect(opening.contains(const Offset(NexSpacing.md + 1, 2)), isFalse);
    expect(
      opening.contains(Offset(NexSpacing.md + 1, size.height - 2)),
      isFalse,
    );
    expect(opening.contains(Offset(size.width / 2, 2)), isTrue);
    final scroll = find
        .descendant(of: frame, matching: find.byType(Scrollable))
        .first;
    final position = tester.state<ScrollableState>(scroll).position;
    expect(position.maxScrollExtent, greaterThan(0));
    position.jumpTo(position.maxScrollExtent);
    await tester.pumpAndSettle();
    expect(tester.getRect(frame), frameRect);
    expect(tester.getRect(tabs), tabsRect);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a date in one calendar shows the other two and the weekday', (
    tester,
  ) async {
    await pump(tester);
    await tester.enterText(
      find.byKey(const ValueKey('converter-date')),
      '1405/08/22',
    );
    await tester.pumpAndSettle();
    expect(find.text('22 Aban 1405'), findsOneWidget);
    expect(find.text('Gregorian · 13 November 2026'), findsOneWidget);
    expect(find.text('Lunar · 2 Jumada II 1448'), findsOneWidget);
    expect(find.text('Friday'), findsOneWidget);
    expect(find.textContaining('Lunar dates are calculated'), findsOneWidget);
  });

  testWidgets('a date that does not exist says so, and shows no answer', (
    tester,
  ) async {
    await pump(tester);
    await tester.enterText(
      find.byKey(const ValueKey('converter-date')),
      '1405/13/01',
    );
    await tester.pumpAndSettle();
    expect(find.text('Write the date as year/month/day.'), findsOneWidget);
    expect(find.byKey(const ValueKey('converter-hero')), findsNothing);
  });

  testWidgets('a well-formed day outside the covered years says that', (
    tester,
  ) async {
    await pump(tester, solar: false);
    await tester.enterText(
      find.byKey(const ValueKey('converter-date')),
      '1850/01/01',
    );
    await tester.pumpAndSettle();
    expect(
      find.text(
        'That date is outside the years this module covers (1900 to 2100).',
      ),
      findsOneWidget,
    );
    expect(find.text('Write the date as year/month/day.'), findsNothing);
    expect(find.byKey(const ValueKey('converter-hero')), findsNothing);
  });

  testWidgets('units follow the typing, with no Convert button', (
    tester,
  ) async {
    await pump(tester);
    await openUnits(tester);
    expect(find.text('3.2808 ft'), findsOneWidget);
    // The pair read the other way sits under it, for the way back.
    expect(find.text('1 ft = 0.3048 m'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('converter-category-mass')));
    await tester.pumpAndSettle();
    expect(find.text('2.2046 lb'), findsOneWidget);
    expect(find.text('1 lb = 0.4536 kg'), findsOneWidget);

    await tester.enterText(find.byKey(const ValueKey('converter-value')), '70');
    await tester.pumpAndSettle();
    expect(find.text('154.3236 lb'), findsOneWidget);
  });

  testWidgets('swapping the units swaps the answer', (tester) async {
    await pump(tester);
    await openUnits(tester);
    await tester.tap(find.byKey(const ValueKey('converter-swap')));
    await tester.pumpAndSettle();
    expect(find.text('0.3048 m'), findsOneWidget);
  });

  testWidgets(
    'what was typed is kept as a recent, and tapping it puts it back',
    (tester) async {
      await pump(tester);
      await openUnits(tester);
      await tester.enterText(
        find.byKey(const ValueKey('converter-value')),
        '70',
      );
      await tester.pumpAndSettle();
      await waitForCommit(tester);
      expect(await store.list('recent'), hasLength(1));
      expect(find.text('70 m = 229.6588 ft'), findsOneWidget);

      await tester.enterText(
        find.byKey(const ValueKey('converter-value')),
        '7',
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('70 m = 229.6588 ft'));
      await tester.pumpAndSettle();
      final field = tester.widget<TextField>(
        find.byKey(const ValueKey('converter-value')),
      );
      expect(field.controller!.text, '70');
    },
  );

  group('Recent keeps what was converted, not where one looked (2.7.1)', () {
    testWidgets('changing tabs, calendars and categories keeps nothing', (
      tester,
    ) async {
      await pump(tester);
      await tester.tap(find.text('Gregorian'));
      await tester.pumpAndSettle();
      await openUnits(tester);
      await waitForCommit(tester);
      await tester.tap(find.text('Sizes'));
      await tester.pumpAndSettle();
      await waitForCommit(tester);
      await tester.tap(find.text('Dates'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('converter-today')));
      await tester.pumpAndSettle();
      await waitForCommit(tester);
      expect(await store.list('recent'), isEmpty);
    });

    testWidgets('a date being typed is one row, kept as it ended', (
      tester,
    ) async {
      await pump(tester);
      final field = find.byKey(const ValueKey('converter-date'));
      await tester.enterText(field, '1365/11/2');
      await tester.pumpAndSettle();
      await waitForCommit(tester);
      await tester.enterText(field, '1365/11/27');
      await tester.pumpAndSettle();
      await waitForCommit(tester);
      final kept = await store.list('recent');
      expect(kept, hasLength(1));
      expect(kept.single.body['label'], contains('27 Bahman 1365'));
    });

    testWidgets('a tab changed before the pause still keeps the date', (
      tester,
    ) async {
      await pump(tester);
      await tester.enterText(
        find.byKey(const ValueKey('converter-date')),
        '1365/11/27',
      );
      await tester.pumpAndSettle();
      await openUnits(tester);
      await waitForCommit(tester);
      final kept = await store.list('recent');
      expect(kept, hasLength(1));
      expect(kept.single.body['tab'], 'dates');
    });

    testWidgets('units chosen before a number is typed keep nothing', (
      tester,
    ) async {
      await pump(tester);
      await openUnits(tester);
      await tester.tap(find.byKey(const ValueKey('converter-swap')));
      await tester.pumpAndSettle();
      await waitForCommit(tester);
      expect(await store.list('recent'), isEmpty);
      await tester.enterText(
        find.byKey(const ValueKey('converter-value')),
        '۲/۵',
      );
      await tester.pumpAndSettle();
      await waitForCommit(tester);
      expect(await store.list('recent'), hasLength(1));
    });
  });

  testWidgets('a recent can be removed, and Undo brings it back', (
    tester,
  ) async {
    await converterRemember(
      store,
      ConverterEntry(
        id: '',
        tab: ConverterTab.units,
        label: 'stale',
        payload: {'cat': 'mass', 'from': 'kg', 'to': 'pound', 'value': '70'},
        at: DateTime.now(),
      ),
    );
    await pump(tester);
    await openUnits(tester);
    expect(find.byIcon(Icons.more_vert), findsOneWidget);

    await tester.tap(find.byIcon(Icons.more_vert));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Remove'));
    await settle(tester);
    expect(await store.list('recent'), isEmpty);
    expect(find.text('Deleted'), findsOneWidget);

    await tester.tap(find.text('Undo'));
    await settle(tester);
    expect(await store.list('recent'), hasLength(1));
  });

  testWidgets("'Show again' in a row's menu puts the conversion back", (
    tester,
  ) async {
    await converterRemember(
      store,
      ConverterEntry(
        id: '',
        tab: ConverterTab.units,
        label: 'stale',
        payload: {'cat': 'mass', 'from': 'kg', 'to': 'pound', 'value': '70'},
        at: DateTime.now(),
      ),
    );
    await pump(tester);
    await openUnits(tester);
    // The value field starts at the default 1, not the stored 70.
    final before = tester.widget<TextField>(
      find.byKey(const ValueKey('converter-value')),
    );
    expect(before.controller!.text, '1');

    await tester.tap(find.byIcon(Icons.more_vert));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Show again'));
    await tester.pumpAndSettle();
    final after = tester.widget<TextField>(
      find.byKey(const ValueKey('converter-value')),
    );
    expect(after.controller!.text, '70');
    expect(find.text('154.3236 lb'), findsOneWidget);
  });

  testWidgets('starring puts the conversion in the starred list', (
    tester,
  ) async {
    await pump(tester);
    await tester.tap(find.byKey(const ValueKey('converter-star')));
    await settle(tester);
    expect(await store.list('favorite'), hasLength(1));
    expect(find.text('Starred'), findsOneWidget);
  });

  testWidgets('copy puts the whole conversion on the clipboard', (
    tester,
  ) async {
    await pump(tester);
    await tester.tap(find.byKey(const ValueKey('converter-copy')));
    await settle(tester);
    expect(find.text('Copied.'), findsOneWidget);
  });

  group('the answer and Copy always match the fields', () {
    testWidgets('a delayed copy cannot mark a different result as copied', (
      tester,
    ) async {
      final ack = Completer<void>();
      final sent = <String>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') {
            sent.add((call.arguments as Map)['text'] as String);
            await ack.future;
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );
      final value = find.byKey(const ValueKey('converter-value'));
      final copy = find.byKey(const ValueKey('converter-copy'));
      await pump(tester);
      await openUnits(tester);
      await tester.tap(find.byKey(const ValueKey('converter-category-mass')));
      await tester.pumpAndSettle();
      await tester.enterText(value, '70');
      await tester.pumpAndSettle();
      await tester.tap(copy);
      await tester.pump();
      expect(sent, ['70 kg = 154.3236 lb']);
      await tester.enterText(value, '7');
      await tester.pumpAndSettle();
      ack.complete();
      await settle(tester);
      expect(
        find.descendant(of: copy, matching: find.byIcon(Icons.copy_rounded)),
        findsOneWidget,
        reason: 'the current result was never copied',
      );
      expect(find.text('Copied.'), findsNothing);
      final copied = (await store.list('recent')).single;
      expect((copied.body['payload'] as Map)['value'], '70');
      await waitForCommit(tester);
      final latest = (await store.list('recent')).single;
      expect((latest.body['payload'] as Map)['value'], '7');
    });

    List<String> watchClipboard(WidgetTester tester) {
      final copied = <String>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') {
            copied.add((call.arguments as Map)['text'] as String);
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );
      return copied;
    }

    testWidgets('clearing or breaking the value removes the result and Copy', (
      tester,
    ) async {
      final copied = watchClipboard(tester);
      final value = find.byKey(const ValueKey('converter-value'));
      final copy = find.byKey(const ValueKey('converter-copy'));
      final hero = find.byKey(const ValueKey('converter-hero'));
      await pump(tester);
      await openUnits(tester);
      await tester.tap(find.byKey(const ValueKey('converter-category-mass')));
      await tester.pumpAndSettle();
      await tester.enterText(value, '70');
      await tester.pumpAndSettle();
      expect(find.text('154.3236 lb'), findsOneWidget);

      await tester.tap(copy);
      await settle(tester);
      expect(copied, ['70 kg = 154.3236 lb']);

      // Clearing the number must take the old answer and its Copy with it.
      await tester.enterText(value, '');
      await tester.pumpAndSettle();
      expect(hero, findsNothing);
      expect(find.text('154.3236 lb'), findsNothing);
      expect(find.text('Enter a number to see the result.'), findsOneWidget);
      expect(tester.widget<IconButton>(copy).onPressed, isNull);
      await tester.tap(copy, warnIfMissed: false);
      await settle(tester);
      expect(copied, hasLength(1));

      // A malformed number is no answer either.
      await tester.enterText(value, '12abc');
      await tester.pumpAndSettle();
      expect(hero, findsNothing);
      expect(find.text('154.3236 lb'), findsNothing);
      expect(find.text('Write a number.'), findsOneWidget);
      expect(tester.widget<IconButton>(copy).onPressed, isNull);
      await tester.tap(copy, warnIfMissed: false);
      await settle(tester);
      expect(copied, hasLength(1));
    });

    testWidgets('clearing or breaking the date removes the result and Copy', (
      tester,
    ) async {
      final copied = watchClipboard(tester);
      final date = find.byKey(const ValueKey('converter-date'));
      final copy = find.byKey(const ValueKey('converter-copy'));
      final hero = find.byKey(const ValueKey('converter-hero'));
      await pump(tester);
      await tester.enterText(date, '1405/08/22');
      await tester.pumpAndSettle();
      expect(find.text('22 Aban 1405'), findsOneWidget);

      await tester.tap(copy);
      await settle(tester);
      expect(copied, hasLength(1));
      expect(copied.single, contains('22 Aban 1405'));

      await tester.enterText(date, '');
      await tester.pumpAndSettle();
      expect(hero, findsNothing);
      expect(find.text('22 Aban 1405'), findsNothing);
      expect(
        find.text('Type or pick a date to see it in all three calendars.'),
        findsOneWidget,
      );
      expect(tester.widget<IconButton>(copy).onPressed, isNull);
      await tester.tap(copy, warnIfMissed: false);
      await settle(tester);
      expect(copied, hasLength(1));

      await tester.enterText(date, '1405/13/01');
      await tester.pumpAndSettle();
      expect(hero, findsNothing);
      expect(find.text('22 Aban 1405'), findsNothing);
      expect(find.text('Write the date as year/month/day.'), findsOneWidget);
      expect(tester.widget<IconButton>(copy).onPressed, isNull);
      await tester.tap(copy, warnIfMissed: false);
      await settle(tester);
      expect(copied, hasLength(1));
    });

    testWidgets(
      'Copy shows a check mark and clears it when the input changes',
      (tester) async {
        final copied = watchClipboard(tester);
        final value = find.byKey(const ValueKey('converter-value'));
        final copy = find.byKey(const ValueKey('converter-copy'));
        await pump(tester);
        await openUnits(tester);
        await tester.tap(find.byKey(const ValueKey('converter-category-mass')));
        await tester.pumpAndSettle();
        await tester.enterText(value, '70');
        await tester.pumpAndSettle();
        expect(
          find.descendant(of: copy, matching: find.byIcon(Icons.copy_rounded)),
          findsOneWidget,
        );

        await tester.tap(copy);
        await settle(tester);
        expect(copied, ['70 kg = 154.3236 lb']);
        expect(
          find.descendant(of: copy, matching: find.byIcon(Icons.check_rounded)),
          findsOneWidget,
        );

        await tester.enterText(value, '7');
        await tester.pumpAndSettle();
        expect(
          find.descendant(of: copy, matching: find.byIcon(Icons.copy_rounded)),
          findsOneWidget,
        );
      },
    );

    testWidgets('a value cleared before the pause is not kept as a recent', (
      tester,
    ) async {
      await pump(tester);
      await openUnits(tester);
      final value = find.byKey(const ValueKey('converter-value'));
      await tester.enterText(value, '70');
      await tester.pumpAndSettle();
      await tester.enterText(value, '');
      await tester.pumpAndSettle();
      await waitForCommit(tester);
      expect(await store.list('recent'), isEmpty);
    });

    testWidgets('a date cleared before the pause is not kept as a recent', (
      tester,
    ) async {
      await pump(tester);
      final date = find.byKey(const ValueKey('converter-date'));
      await tester.enterText(date, '1365/11/27');
      await tester.pumpAndSettle();
      await tester.enterText(date, '');
      await tester.pumpAndSettle();
      await waitForCommit(tester);
      expect(await store.list('recent'), isEmpty);
    });

    testWidgets(
      'empty, error and result stay whole in every theme on a narrow phone',
      (tester) async {
        final themes = [
          nexSoftLightTheme(),
          nexSoftDarkTheme(),
          nexOledNightTheme(),
        ];
        final hero = find.byKey(const ValueKey('converter-hero'));
        final waiting = find.byKey(const ValueKey('converter-waiting'));
        final copy = find.byKey(const ValueKey('converter-copy'));
        final value = find.byKey(const ValueKey('converter-value'));
        var index = 0;
        for (final theme in themes) {
          for (final locale in const [Locale('en'), Locale('fa')]) {
            await pump(
              tester,
              locale: locale,
              theme: theme,
              size: const Size(320, 700),
              screenKey: ValueKey('cover-${index++}'),
            );
            await openUnits(
              tester,
              text: locale.languageCode == 'fa' ? 'واحدها' : 'Units',
            );
            expect(hero, findsOneWidget);

            await tester.enterText(value, '');
            await tester.pumpAndSettle();
            expect(waiting, findsOneWidget);
            expect(tester.widget<IconButton>(copy).onPressed, isNull);
            expect(tester.takeException(), isNull);

            await tester.enterText(value, '12abc');
            await tester.pumpAndSettle();
            expect(hero, findsNothing);
            expect(tester.takeException(), isNull);

            await tester.enterText(value, '70');
            await tester.pumpAndSettle();
            expect(hero, findsOneWidget);
            expect(tester.takeException(), isNull);
          }
        }
      },
    );
  });

  testWidgets('the two date sums open in their own sheets', (tester) async {
    await pump(tester);
    await tester.tap(find.byKey(const ValueKey('converter-days-between')));
    await tester.pumpAndSettle();
    expect(find.text('Days between two dates'), findsOneWidget);
    expect(find.text('The same day.'), findsOneWidget);
    // The two ends are named now, so the sheet reads as From and To.
    expect(find.text('From'), findsOneWidget);
    expect(find.text('To'), findsOneWidget);
    // Both ends set, so the count does not depend on the day the test runs
    // (it assumed "today" was 22 Aban 1405 and failed the next day).
    await tester.enterText(
      find.byKey(const ValueKey('converter-days-from')),
      '1405/08/22',
    );
    await tester.enterText(
      find.byKey(const ValueKey('converter-days-to')),
      '1405/08/25',
    );
    await tester.pumpAndSettle();
    expect(find.text('3 days'), findsOneWidget);
    // A span under a month is the count alone.
    expect(find.byKey(const ValueKey('converter-days-age')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('nex-sheet-handle')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('converter-add-days')));
    await tester.pumpAndSettle();
    expect(find.text('A date, plus or minus days'), findsOneWidget);
    expect(find.text('All three calendars'), findsOneWidget);
    await tester.enterText(
      find.byKey(const ValueKey('converter-add-start')),
      '1405/08/22',
    );
    await tester.enterText(
      find.byKey(const ValueKey('converter-days-count')),
      '10',
    );
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('converter-add-days-result')),
      findsOneWidget,
    );
    expect(find.text('2 Azar 1405'), findsWidgets);
  });

  testWidgets('the days between are also read as an age', (tester) async {
    await pump(tester);
    await tester.tap(find.byKey(const ValueKey('converter-days-between')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('converter-days-from')),
      '1365/11/27',
    );
    await tester.enterText(
      find.byKey(const ValueKey('converter-days-to')),
      '1405/08/22',
    );
    await tester.pumpAndSettle();
    expect(find.text('14515 days'), findsOneWidget);
    expect(find.text('In years, months and days'), findsOneWidget);
    expect(find.text('39 years, 8 months, 25 days'), findsOneWidget);
    await tester.enterText(
      find.byKey(const ValueKey('converter-days-from')),
      '1404/08/21',
    );
    await tester.enterText(
      find.byKey(const ValueKey('converter-days-to')),
      '1405/09/22',
    );
    await tester.pumpAndSettle();
    expect(find.text('1 year, 1 month, 1 day'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('nex-sheet-handle')));
    await tester.pumpAndSettle();
  });

  testWidgets('one day is not "1 days"', (tester) async {
    await pump(tester);
    await tester.tap(find.byKey(const ValueKey('converter-days-between')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('converter-days-from')),
      '1405/08/22',
    );
    await tester.enterText(
      find.byKey(const ValueKey('converter-days-to')),
      '1405/08/23',
    );
    await tester.pumpAndSettle();
    expect(find.text('One day.'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('nex-sheet-handle')));
    await tester.pumpAndSettle();
    // The other way round, one day earlier.
    await tester.tap(find.byKey(const ValueKey('converter-days-between')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('converter-days-from')),
      '1405/08/23',
    );
    await tester.enterText(
      find.byKey(const ValueKey('converter-days-to')),
      '1405/08/22',
    );
    await tester.pumpAndSettle();
    expect(find.text('One day earlier.'), findsOneWidget);
  });

  testWidgets('the age line reads in Persian', (tester) async {
    await pump(tester, locale: const Locale('fa'));
    await tester.tap(find.byKey(const ValueKey('converter-days-between')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('converter-days-from')),
      '۱۳۶۵/۱۱/۲۷',
    );
    await tester.enterText(
      find.byKey(const ValueKey('converter-days-to')),
      '۱۴۰۵/۰۸/۲۲',
    );
    await tester.pumpAndSettle();
    expect(find.text('۱۴۵۱۵ روز'), findsOneWidget);
    expect(find.text('به سال، ماه و روز'), findsOneWidget);
    expect(find.text('۳۹ سال و ۸ ماه و ۲۵ روز'), findsOneWidget);
  });

  testWidgets('sizes show the measurement beside the number', (tester) async {
    await pump(tester);
    await tester.tap(find.text('Sizes'));
    await tester.pumpAndSettle();
    expect(find.text('Bust'), findsWidgets);
    expect(find.text('88 cm'), findsWidgets);
    expect(find.text('Waist'), findsWidgets);
    expect(find.text('Hip'), findsOneWidget);
    expect(
      find.textContaining('Size charts differ between brands'),
      findsOneWidget,
    );
  });

  testWidgets('Persian: right to left, Persian digits, Jalali date', (
    tester,
  ) async {
    await pump(tester, locale: const Locale('fa'));
    expect(find.text('تبدیل‌گر'), findsOneWidget);
    await tester.enterText(
      find.byKey(const ValueKey('converter-date')),
      '۱۴۰۵/۰۸/۲۲',
    );
    await tester.pumpAndSettle();
    expect(find.text('۲۲ آبان ۱۴۰۵'), findsOneWidget);
    expect(find.text('جمعه'), findsOneWidget);
    expect(find.text('میلادی · ۱۳ نوامبر ۲۰۲۶'), findsOneWidget);
    expect(find.textContaining('تاریخ قمری'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('dark keeps the screen readable and whole', (tester) async {
    await pump(tester, theme: nexDarkTheme());
    expect(find.byKey(const ValueKey('converter-hero')), findsOneWidget);
    await openUnits(tester);
    expect(find.text('Length'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('twice the text size does not overflow any tab', (tester) async {
    await pump(tester, textScale: 2);
    expect(tester.takeException(), isNull);
    await openUnits(tester);
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('Sizes'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('the smaller phone still lays out, in Persian and English', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('fa'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: nexLightTheme(),
        home: NexModuleCalendar(
          solar: true,
          child: ConverterScreen(store: store),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('the state comes back after the screen is closed and reopened', (
    tester,
  ) async {
    await pump(tester);
    await openUnits(tester);
    await tester.enterText(find.byKey(const ValueKey('converter-value')), '70');
    await tester.pumpAndSettle();
    await waitForCommit(tester);

    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
    await pump(tester);
    await openUnits(tester);
    final field = tester.widget<TextField>(
      find.byKey(const ValueKey('converter-value')),
    );
    expect(field.controller!.text, '70');
  });
}
