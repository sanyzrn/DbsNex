import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/l10n/app_localizations.dart';
import 'package:nex_client/widgets/nex_banner.dart';
import 'package:nex_client/widgets/note_grid_card.dart';
import 'package:nex_client/platform/nex_services.dart';
import 'package:nex_ui/nex_ui.dart';

import 'support/nex_harness.dart';

/// W7.5: picking several notes from a card's hold menu, and doing one thing
/// to all of them from the bar that takes the dock's place.
void main() {
  late NexTestHarness harness;
  late List<String> clipboard;

  setUp(() async {
    harness = await NexTestHarness.create(name: 'nex_bulk_select_');
    for (final text in ['alpha note', 'beta note', 'gamma note']) {
      await harness.services.captureText(text);
    }
    await harness.services.refreshTimeline();
    clipboard = [];
  });

  tearDown(() => harness.dispose());

  Future<void> open(WidgetTester tester, {double width = 1080 / 2.75}) async {
    tester.view.devicePixelRatio = 2.75;
    tester.view.physicalSize = Size(width * 2.75, 2340);
    addTearDown(tester.view.reset);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'Clipboard.setData') {
            clipboard.add((call.arguments as Map)['text'] as String);
          }
          return null;
        });
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null),
    );
    await tester.pumpWidget(harness.app());
    await tester.pumpAndSettle();
  }

  Finder card(String text) =>
      find.ancestor(of: find.text(text), matching: find.byType(NoteCard));

  bool? selectedOf(WidgetTester tester, String text) =>
      tester.widget<NoteCard>(card(text)).selected;

  Future<void> select(WidgetTester tester, String text) async {
    await tester.longPress(card(text));
    await tester.pumpAndSettle();
    final entry = find.text('Select');
    expect(entry, findsOneWidget);
    await tester.tap(entry);
    await tester.pumpAndSettle();
  }

  Finder bar() => find.byKey(const ValueKey('selection-bar'));
  Finder count(String text) => find.descendant(
    of: find.byKey(const ValueKey('selection-count')),
    matching: find.text(text),
  );

  testWidgets('the dock turns into the selection bar, not a cut', (
    tester,
  ) async {
    await open(tester);
    final dock = find.byType(NexNavigationDock);
    expect(dock, findsOneWidget);

    await tester.longPress(card('alpha note'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Select'));
    // Partway through: the two bars are both on screen, the arriving one
    // still narrower than it will be.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));
    expect(dock, findsOneWidget);
    expect(bar(), findsOneWidget);
    final partway = tester.getRect(bar()).width;
    final buttons = find.descendant(
      of: bar(),
      matching: find.byType(IconButton),
    );
    final early = tester.widget<FadeTransition>(
      find
          .ancestor(of: buttons.last, matching: find.byType(FadeTransition))
          .first,
    );
    expect(early.opacity.value, lessThan(1), reason: 'buttons land after');

    await tester.pumpAndSettle();
    expect(dock, findsNothing);
    final settled = tester.getRect(bar()).width;
    expect(partway, lessThan(settled));
    for (final button in buttons.evaluate()) {
      final fade = tester.widget<FadeTransition>(
        find
            .ancestor(
              of: find.byWidget(button.widget),
              matching: find.byType(FadeTransition),
            )
            .first,
      );
      expect(fade.opacity.value, 1);
    }
  });

  testWidgets('with reduced motion the bars swap at once', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await open(tester);
    final swap = tester.widget<AnimatedSwitcher>(
      find
          .ancestor(
            of: find.byType(NexNavigationDock),
            matching: find.byType(AnimatedSwitcher),
          )
          .first,
    );
    expect(swap.duration, Duration.zero);
    expect(swap.reverseDuration, Duration.zero);
  });

  testWidgets('the bar keeps every button whole on a narrow phone', (
    tester,
  ) async {
    // UX-02: at 360dp (and narrower) the margins used to leave less room
    // than the buttons need, and the last one hung past the capsule.
    await open(tester, width: 320);
    await select(tester, 'alpha note');
    expect(tester.takeException(), isNull);
    final buttons = find.descendant(
      of: bar(),
      matching: find.byType(IconButton),
    );
    final barRect = tester.getRect(bar());
    expect(barRect.width, greaterThanOrEqualTo(6 * nexMinTapTarget));
    for (final button in buttons.evaluate()) {
      final rect = tester.getRect(find.byWidget(button.widget));
      expect(rect.width, greaterThanOrEqualTo(nexMinTapTarget));
      expect(barRect.left - 0.5, lessThanOrEqualTo(rect.left));
      expect(rect.right, lessThanOrEqualTo(barRect.right + 0.5));
    }
  });

  testWidgets('Select from the hold menu; taps pick; none left ends it', (
    tester,
  ) async {
    await open(tester);
    expect(bar(), findsNothing);
    expect(selectedOf(tester, 'alpha note'), isNull);

    await select(tester, 'alpha note');
    expect(bar(), findsOneWidget);
    expect(
      find.byTooltip('Capture'),
      findsNothing,
      reason: 'the dock gives way',
    );
    expect(count('1 selected'), findsOneWidget);
    expect(selectedOf(tester, 'alpha note'), isTrue);
    expect(selectedOf(tester, 'beta note'), isFalse);

    // A tap picks instead of opening.
    await tester.tap(card('beta note'));
    await tester.pumpAndSettle();
    expect(count('2 selected'), findsOneWidget);
    expect(find.text('Edit'), findsNothing, reason: 'no note opened');

    await tester.tap(card('beta note'));
    await tester.pumpAndSettle();
    expect(count('1 selected'), findsOneWidget);
    await tester.tap(card('alpha note'));
    await tester.pumpAndSettle();
    expect(bar(), findsNothing, reason: 'the last one put back ends it');
    expect(find.byTooltip('Capture'), findsOneWidget);
    expect(selectedOf(tester, 'alpha note'), isNull);
  });

  testWidgets('close and Back both end it', (tester) async {
    await open(tester);
    await select(tester, 'alpha note');
    await tester.tap(find.byTooltip('Stop selecting'));
    await tester.pumpAndSettle();
    expect(bar(), findsNothing);

    await select(tester, 'alpha note');
    final popped = await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(popped, isTrue);
    expect(bar(), findsNothing);
    expect(find.text('alpha note'), findsOneWidget, reason: 'still home');
  });

  testWidgets('a tap below the list clears all selected cards', (tester) async {
    await open(tester);
    await select(tester, 'alpha note');
    final beta = tester.widget<NoteCard>(card('beta note')).note;
    await tester.tap(find.byKey(ValueKey('pick-shield-${beta.id}')));
    await tester.pumpAndSettle();
    expect(count('2 selected'), findsOneWidget);

    final last = tester.getRect(find.byType(NoteCard).last);
    final blank = Offset(last.center.dx, last.bottom + 12);
    await tester.dragFrom(blank, const Offset(0, -60));
    await tester.pumpAndSettle();
    expect(count('2 selected'), findsOneWidget);
    await tester.tapAt(blank);
    await tester.pumpAndSettle();
    expect(bar(), findsNothing);
    expect(selectedOf(tester, 'alpha note'), isNull);
    expect(selectedOf(tester, 'beta note'), isNull);
  });

  testWidgets('a pinch cannot fold away a selected card', (tester) async {
    await open(tester);
    await select(tester, 'gamma note');
    final center = tester.getCenter(card('gamma note'));
    final left = await tester.startGesture(
      center - const Offset(80, 0),
      pointer: 1,
    );
    final right = await tester.startGesture(
      center + const Offset(80, 0),
      pointer: 2,
    );
    await left.moveBy(const Offset(38, 0));
    await right.moveBy(const Offset(-38, 0));
    await left.up();
    await right.up();
    await tester.pumpAndSettle();
    expect(harness.preferences.collapsedTimelineGroups, isEmpty);
    expect(selectedOf(tester, 'gamma note'), isTrue);
    expect(bar(), findsOneWidget);
  });

  for (final grid in [false, true]) {
    testWidgets('a near miss keeps the selection, grid=$grid', (tester) async {
      await harness.preferences.setTimelineGrid(grid);
      await open(tester);

      final cards = grid ? find.byType(NexNoteGridCard) : find.byType(NoteCard);
      final last = cards.last;
      final id = grid
          ? tester.widget<NexNoteGridCard>(last).note.id
          : tester.widget<NoteCard>(last).note.id;
      await tester.tap(find.byKey(ValueKey('note-pick-$id')));
      await tester.pumpAndSettle();
      expect(count('1 selected'), findsOneWidget);

      final rect = tester.getRect(last);
      // The final grid row has one card, so its neighbouring slot is empty.
      // Under the final list card there is room for both touch positions.
      final near = grid
          ? Offset(rect.right + 9, rect.center.dy)
          : Offset(rect.center.dx, rect.bottom + 9);
      final far = grid
          ? Offset(rect.right + 24, rect.center.dy)
          : Offset(rect.center.dx, rect.bottom + 24);
      expect(rect.contains(near), isFalse);
      await tester.tapAt(near);
      await tester.pumpAndSettle();
      expect(count('1 selected'), findsOneWidget);

      final first = cards.first;
      final otherId = grid
          ? tester.widget<NexNoteGridCard>(first).note.id
          : tester.widget<NoteCard>(first).note.id;
      await tester.tap(find.byKey(ValueKey('pick-shield-$otherId')));
      await tester.pumpAndSettle();
      expect(count('2 selected'), findsOneWidget);

      await tester.tapAt(far);
      await tester.pumpAndSettle();
      expect(bar(), findsNothing);
    });
  }

  testWidgets('a tap between four grid cards keeps the selection', (
    tester,
  ) async {
    await harness.services.captureText('delta note');
    await harness.services.refreshTimeline();
    await harness.preferences.setTimelineGrid(true);
    await open(tester);

    final cards = find.byType(NexNoteGridCard);
    expect(cards, findsNWidgets(4));
    final upper = [tester.getRect(cards.at(0)), tester.getRect(cards.at(1))]
      ..sort((a, b) => a.left.compareTo(b.left));
    final lower = [tester.getRect(cards.at(2)), tester.getRect(cards.at(3))]
      ..sort((a, b) => a.left.compareTo(b.left));
    final gap = Offset(
      (upper.first.right + upper.last.left) / 2,
      (upper.first.bottom + lower.first.top) / 2,
    );
    expect([...upper, ...lower].any((rect) => rect.contains(gap)), isFalse);

    final ids = tester
        .widgetList<NexNoteGridCard>(cards)
        .map((card) => card.note.id)
        .toList();
    for (final id in ids) {
      await tester.tap(find.byKey(ValueKey('note-pick-$id')));
      await tester.pumpAndSettle();
      expect(count('1 selected'), findsOneWidget);
      await tester.tapAt(gap);
      await tester.pumpAndSettle();
      expect(count('1 selected'), findsOneWidget);
      await tester.tap(find.byKey(ValueKey('pick-shield-$id')));
      await tester.pumpAndSettle();
      expect(bar(), findsNothing);
    }
  });

  testWidgets('copy puts every picked note on the clipboard', (tester) async {
    await open(tester);
    await select(tester, 'alpha note');
    await tester.tap(card('gamma note'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(of: bar(), matching: find.byTooltip('Copy')),
    );
    await tester.pumpAndSettle();
    expect(clipboard.single, 'alpha note\n\ngamma note');
    expect(bar(), findsNothing);
    nexHideBanner();
    await tester.pumpAndSettle();
  });

  testWidgets(
    'folder cancel keeps selection, save groups both, remove restores both',
    (tester) async {
      await open(tester);
      await select(tester, 'alpha note');
      await tester.tap(card('beta note'));
      await tester.pumpAndSettle();
      final action = find.descendant(
        of: bar(),
        matching: find.byTooltip('Folder'),
      );
      expect(
        find.descendant(of: bar(), matching: find.byTooltip('Pin')),
        findsNothing,
      );
      await tester.tap(action);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('folder-name')), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(selectedOf(tester, 'alpha note'), isTrue);
      expect(selectedOf(tester, 'beta note'), isTrue);
      expect(harness.services.homeFolders.folders, isEmpty);
      await tester.tap(action);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('folder-name')),
        'Research',
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('folder-save')));
      await tester.pumpAndSettle();
      expect(bar(), findsNothing);
      expect(card('alpha note'), findsNothing);
      expect(card('beta note'), findsNothing);
      expect(card('gamma note'), findsOneWidget);
      await tester.tap(find.text('Research'));
      await tester.pumpAndSettle();
      expect(card('alpha note'), findsOneWidget);
      await select(tester, 'alpha note');
      await tester.tap(card('beta note'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Remove from folder'));
      await tester.pumpAndSettle();
      expect(find.text('This folder is empty'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Research'), findsOneWidget);
      expect(card('alpha note'), findsOneWidget);
      expect(card('beta note'), findsOneWidget);
    },
  );

  testWidgets('delete takes them all, and one Undo brings them all back', (
    tester,
  ) async {
    await open(tester);
    await select(tester, 'alpha note');
    await tester.tap(card('beta note'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(of: bar(), matching: find.byTooltip('Delete')),
    );
    await tester.pumpAndSettle();
    expect(find.text('alpha note'), findsNothing);
    expect(find.text('beta note'), findsNothing);
    expect(find.text('gamma note'), findsOneWidget);
    expect(find.text('2 notes deleted'), findsOneWidget);
    expect(bar(), findsNothing);

    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(find.text('alpha note'), findsOneWidget);
    expect(find.text('beta note'), findsOneWidget);
    nexHideBanner();
    await tester.pumpAndSettle();
  });

  testWidgets('a tag goes on every picked note', (tester) async {
    await harness.services.addTag(
      noteId: (await harness.services.timeline()).last.id,
      name: 'work',
    );
    await harness.services.refreshTimeline();
    await open(tester);
    await select(tester, 'beta note');
    await tester.tap(card('gamma note'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(of: bar(), matching: find.byTooltip('Add tag')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Work').last);
    await tester.pumpAndSettle();
    // Tags are collected in a single picker visit, then committed on Add.
    await tester.tap(find.text('Add').last);
    await tester.pumpAndSettle();
    final notes = await harness.services.timeline();
    for (final text in ['beta note', 'gamma note']) {
      final note = notes.firstWhere((n) => n.content == text);
      expect(
        note.tags.map((t) => t.name.toLowerCase()),
        contains('work'),
        reason: text,
      );
    }
    nexHideBanner();
    await tester.pumpAndSettle();
  });

  // 2.6.27: the card's round mark picks the note in one touch, the way a
  // mail list's avatar does, and the same touch puts it back.
  testWidgets('a tap on the icon picks the note, a second puts it back', (
    tester,
  ) async {
    await open(tester);
    final id = tester.widget<NoteCard>(card('alpha note')).note.id;
    expect(selectedOf(tester, 'alpha note'), isNull);

    await tester.tap(find.byKey(ValueKey('note-pick-$id')));
    await tester.pumpAndSettle();
    expect(selectedOf(tester, 'alpha note'), isTrue);
    expect(selectedOf(tester, 'beta note'), isFalse);
    expect(bar(), findsOneWidget);
    // It picked; it did not open the note as well.
    expect(find.byType(NoteCard), findsNWidgets(3));

    await tester.tap(find.byKey(ValueKey('note-pick-$id')));
    await tester.pumpAndSettle();
    expect(selectedOf(tester, 'alpha note'), isNull);
    expect(bar(), findsNothing);
  });

  testWidgets('the grid view shows tiles that open and pick like cards', (
    tester,
  ) async {
    await harness.preferences.setTimelineGrid(true);
    await open(tester);
    expect(find.byType(NoteCard), findsNothing);
    final tiles = find.byType(NexNoteGridCard);
    expect(tiles, findsNWidgets(3));
    final first = tester.getRect(tiles.at(0));
    final second = tester.getRect(tiles.at(1));
    expect(second.top, first.top, reason: 'two to a row');

    final id = tester.widget<NexNoteGridCard>(tiles.first).note.id;
    await tester.tap(find.byKey(ValueKey('note-pick-$id')));
    await tester.pumpAndSettle();
    expect(tester.widget<NexNoteGridCard>(tiles.first).selected, isTrue);
    expect(bar(), findsOneWidget);

    // The third tile starts a new row. Tap the empty slot beside it.
    final blank = Offset(second.center.dx, tester.getCenter(tiles.last).dy);
    expect(tester.getRect(tiles.last).contains(blank), isFalse);
    await tester.tapAt(blank);
    await tester.pumpAndSettle();
    expect(bar(), findsNothing);
    expect(tester.widget<NexNoteGridCard>(tiles.first).selected, isNull);
  });

  for (final grid in [false, true]) {
    testWidgets('picking keeps the date heading and cards still in '
        '${grid ? 'the Persian grid' : 'the English list'}', (tester) async {
      await harness.preferences.setTimelineGrid(grid);
      if (grid) await harness.preferences.setLocale('fa');
      await open(tester);

      final heading = find.byWidgetPredicate(
        (widget) => widget.runtimeType.toString() == '_GroupHeader',
      );
      final chevron = find.descendant(
        of: heading,
        matching: find.byIcon(Icons.expand_more),
      );
      final l10n = AppLocalizations.of(tester.element(heading));
      final menu = find.byTooltip(l10n.groupActions);
      final cards = find.byType(grid ? NexNoteGridCard : NoteCard);
      final note = (await harness.services.timeline()).first;
      final headingBefore = tester.getRect(heading);
      final chevronBefore = tester.getRect(chevron);
      final cardsBefore = cards.evaluate().map((card) {
        return tester.getRect(find.byWidget(card.widget));
      }).toList();
      final scroll = tester.state<ScrollableState>(
        find.byType(Scrollable).first,
      );
      final offsetBefore = scroll.position.pixels;
      expect(menu.hitTestable(), findsOneWidget);

      void expectStableLayout() {
        expect(tester.getRect(heading), headingBefore);
        expect(tester.getRect(chevron), chevronBefore);
        for (var i = 0; i < cardsBefore.length; i++) {
          expect(tester.getRect(cards.at(i)), cardsBefore[i]);
        }
        expect(scroll.position.pixels, offsetBefore);
      }

      await tester.tap(find.byKey(ValueKey('note-pick-${note.id}')));
      await tester.pumpAndSettle();
      expect(bar(), findsOneWidget);
      expectStableLayout();
      expect(menu.hitTestable(), findsNothing);

      await tester.tap(chevron);
      await tester.pumpAndSettle();
      expect(cards, findsNothing);
      await tester.tap(chevron);
      await tester.pumpAndSettle();
      expectStableLayout();

      await tester.tap(find.byTooltip(l10n.selectionClose));
      await tester.pumpAndSettle();
      expect(bar(), findsNothing);
      expectStableLayout();
      expect(menu.hitTestable(), findsOneWidget);
    });
  }

  testWidgets('while picking, a hold picks too and the header is inert', (
    tester,
  ) async {
    await open(tester);
    final searchFocus = tester
        .widget<TextField>(find.byType(TextField))
        .focusNode!;
    expect(searchFocus.canRequestFocus, isTrue);
    await select(tester, 'alpha note');
    expect(searchFocus.canRequestFocus, isFalse);
    expect(selectedOf(tester, 'beta note'), isFalse);
    // No menu of one note's actions in the middle of a choice (2.8.6).
    await tester.longPress(card('beta note'));
    await tester.pumpAndSettle();
    expect(find.text('Select'), findsNothing);
    expect(find.text('Delete'), findsNothing);
    expect(selectedOf(tester, 'beta note'), isTrue);
    expect(count('2 selected'), findsOneWidget);
    // And again, to put it back.
    await tester.longPress(card('beta note'));
    await tester.pumpAndSettle();
    expect(selectedOf(tester, 'beta note'), isFalse);
    // The dock (now hosting the profile menu) waits until choice is made.
    final l10n = AppLocalizations.of(tester.element(bar()));
    final profileMenu = find.byTooltip(l10n.homeProfileMenu);
    expect(profileMenu.hitTestable(), findsNothing);
    expect(find.text(l10n.settings), findsNothing);
    expect(
      find.byWidgetPredicate(
        (w) => w is IgnorePointer && w.ignoring && w.child is AnimatedOpacity,
      ),
      findsWidgets,
    );
    await tester.tap(find.byTooltip(l10n.selectionClose));
    await tester.pumpAndSettle();
    expect(profileMenu.hitTestable(), findsOneWidget);
    await tester.tap(profileMenu);
    await tester.pumpAndSettle();
    expect(find.text(l10n.settings), findsOneWidget);
  });
}
