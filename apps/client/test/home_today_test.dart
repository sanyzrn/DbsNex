import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_ai/cloud.dart';
import 'package:nex_client/l10n/app_localizations.dart';
import 'package:nex_client/platform/nex_services.dart';
import 'package:nex_client/screens/home_layout_sheet.dart';
import 'package:nex_client/screens/note_detail_sheet.dart';
import 'package:nex_client/screens/timeline_screen.dart';
import 'package:nex_client/widgets/nex_brand.dart';
import 'package:nex_client/widgets/search_field_header.dart';
import 'package:nex_ui/nex_ui.dart';

import 'support/home_menu_flows.dart';
import 'support/nex_harness.dart';

/// The home screen as it is since 2.8.0: one header for the day — the date,
/// the greeting, the smart summary, the pinned tools — the search field in
/// the app bar, and the notes under a row that says what narrows them and
/// how they are laid out.
void main() {
  late NexTestHarness h;

  setUp(() async {
    h = await NexTestHarness.create(name: 'nex_home_today_');
    await h.preferences.setShowDamavand(true);
  });
  tearDown(() => h.dispose());

  Future<void> open(WidgetTester tester) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(h.app());
    await tester.pumpAndSettle();
  }

  testWidgets('a line the app wrote from a note opens that note', (
    tester,
  ) async {
    // The report style writes its own lines and needs no provider.
    await h.preferences.setBriefStyle(NexBriefStyle.report);
    final note = (await h.services.captureText('renew the passport'))!;
    await h.services.setDueAt(
      note.id,
      DateTime.now().add(const Duration(hours: 5)),
    );
    await h.services.captureText('an ordinary thought');
    await open(tester);

    await tester.tap(find.byKey(const ValueKey('home-page-switch')));
    await tester.pumpAndSettle();
    final recap = find.byKey(const ValueKey('timeline-recap'));
    expect(recap, findsOneWidget);
    final line = find.descendant(
      of: recap,
      matching: find.textContaining('renew the passport'),
    );
    expect(line, findsOneWidget);
    // It says it leads somewhere, at its end.
    expect(
      find.descendant(
        of: recap,
        matching: find.byIcon(Icons.navigate_next_rounded),
      ),
      findsWidgets,
    );
    expect(find.byType(NoteDetailSheet), findsNothing);

    await tester.tap(line);
    await tester.pumpAndSettle();
    expect(find.byType(NoteDetailSheet), findsOneWidget);
    expect(
      tester.widget<NoteDetailSheet>(find.byType(NoteDetailSheet)).noteId,
      note.id,
    );
    // Opening a line is not a fold: the card is as open as it was.
    expect(h.preferences.daySummaryFolded, isFalse);
  });

  testWidgets('greeting and brief share a slot above the pins and tags', (
    tester,
  ) async {
    await h.preferences.setBriefStyle(NexBriefStyle.report);
    await h.preferences.setDisplayName('Saeed');
    await h.preferences.togglePinnedTool('vault.message');
    final note = (await h.services.captureText('a tagged note'))!;
    await h.services.addTag(noteId: note.id, name: 'work');
    await open(tester);

    double top(Finder finder) => tester.getRect(finder).top;
    final greeting = find.textContaining('Saeed');
    final recap = find.byKey(const ValueKey('timeline-recap'));
    final tools = find.byKey(const ValueKey('pinned-tool-vault.message'));
    final tags = find.byType(TagFilterRow);
    final card = find.byType(NoteCard);
    expect(greeting, findsOneWidget);
    final switcher = find.byKey(const ValueKey('home-page-switch'));
    final tagY = top(tags);
    expect(top(greeting), lessThan(top(switcher)));
    expect(tools, findsNothing);
    await tester.tap(switcher);
    await tester.pumpAndSettle();
    expect(top(recap), lessThan(top(switcher)));
    expect(top(tags), tagY);
    await tester.tap(find.byKey(const ValueKey('home-tools')));
    await tester.pumpAndSettle();
    expect(tools, findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(top(tags), tagY);
    expect(top(tags), lessThan(top(card)));
  });

  testWidgets('showing the recap in Home layout refreshes it on dismissal', (
    tester,
  ) async {
    await h.preferences.setShowDaySummary(false);
    await h.preferences.setBriefStyle(NexBriefStyle.report);
    await h.services.captureText('A thought for the recap');
    await open(tester);
    final home = tester.state<TimelineScreenState>(find.byType(TimelineScreen));
    final passes = home.debugBriefPasses;
    await openFullHomeLayout(tester);
    await tester.ensureVisible(find.byKey(const ValueKey('layout-summary')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('layout-summary')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('home-page-switch')), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(home.debugBriefPasses, greaterThan(passes));
  });

  testWidgets('the wordmark gives the bar to the field while searching', (
    tester,
  ) async {
    await h.services.captureText('a note about rockets');
    await open(tester);

    final bar = find.byType(AppBar);
    final mark = find.descendant(
      of: bar,
      matching: find.byType(NexLivingLogotype),
    );
    final pill = find.byType(NexSearchPill);
    expect(mark, findsOneWidget);
    final resting = tester.getSize(pill).width;

    await tester.tap(find.byType(TextField));
    await tester.pumpAndSettle();
    expect(mark, findsNothing);
    expect(tester.getSize(pill).width, greaterThan(resting + 60));
    // The layout button is the home screen's, not a search's.
    expect(find.byTooltip('Profile menu'), findsNothing);

    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    expect(mark, findsOneWidget);
    expect(tester.getSize(pill).width, closeTo(resting, 0.5));
    expect(homeProfileMenu(tester), findsOneWidget);
  });

  testWidgets('a narrow home keeps the whole date at large text size', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 540);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await h.preferences.setSolarCalendar(false);
    await tester.pumpWidget(
      MaterialApp(
        theme: nexSoftLightTheme(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: TimelineScreen(
          services: h.services,
          preferences: h.preferences,
          clock: () => DateTime(2026, 12, 17, 12),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final date = tester.widget<Text>(find.text('17 December 2026'));
    expect(date.semanticsLabel, 'Thursday, 17 December 2026');
  });

  testWidgets('large Persian greeting wraps and an empty report stays hidden', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await h.preferences.setLocale('fa');
    await h.preferences.setDisplayName('سعید رضایی');
    await h.preferences.setBriefStyle(NexBriefStyle.report);
    await tester.pumpWidget(h.app());
    await tester.pumpAndSettle();
    final greeting = find.byWidgetPredicate(
      (widget) => widget is Text && widget.style?.fontFamily == 'DastkhatBar',
    );
    expect(greeting, findsOneWidget);
    expect(
      tester.renderObject<RenderParagraph>(greeting).didExceedMaxLines,
      isFalse,
    );
    expect(find.byKey(const ValueKey('timeline-recap')), findsNothing);
    final footer = find.text(
      AppLocalizations.of(tester.element(greeting)).emptyAi,
    );
    final dock = find.byType(FloatingActionButton);
    for (
      var i = 0;
      i < 10 && tester.getBottomLeft(footer).dy >= tester.getTopLeft(dock).dy;
      i++
    ) {
      await tester.dragFrom(const Offset(160, 400), const Offset(0, -320));
      await tester.pumpAndSettle();
    }
    expect(footer, findsOneWidget);
    expect(
      tester.getBottomLeft(footer).dy,
      lessThan(tester.getTopLeft(dock).dy),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('pins live on Arrange now, not in the home layout sheet; '
      'a pin shows on the home screen at once (2.8.3)', (tester) async {
    await h.services.captureText('a note');
    await open(tester);
    await openFullHomeLayout(tester);
    await tester.pumpAndSettle();
    expect(find.byType(HomeLayoutSheet), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (w) =>
            w.key is ValueKey<String> &&
            (w.key! as ValueKey<String>).value.startsWith('layout-pin-'),
      ),
      findsNothing,
    );
    Navigator.of(tester.element(find.byType(HomeLayoutSheet))).pop();
    await tester.pumpAndSettle();

    await h.preferences.togglePinnedTool('vault.message');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('home-tools')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(
        const ValueKey('pinned-tool-vault.message'),
        skipOffstage: false,
      ),
      findsOneWidget,
    );
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await h.preferences.togglePinnedTool('vault.message');
    await tester.pumpAndSettle();
    expect(
      find.byKey(
        const ValueKey('pinned-tool-vault.message'),
        skipOffstage: false,
      ),
      findsNothing,
    );
  });

  testWidgets('the day chip waits for the row to be held at the top, and '
      'does not repeat a heading on screen', (tester) async {
    for (var i = 0; i < 30; i++) {
      await h.services.captureText('note number $i');
    }
    await h.preferences.setBriefStyle(NexBriefStyle.report);
    await h.preferences.setDisplayName('Saeed');
    await h.services.refreshTimeline();
    await open(tester);

    String? chip() {
      final text = find.descendant(
        of: find.byType(TimelineStickyDay),
        matching: find.byType(Text),
      );
      return text.evaluate().isEmpty
          ? null
          : tester.widget<Text>(text.last).data;
    }

    final list = find.byType(CustomScrollView);
    final header = find.text('Today');
    expect(header, findsOneWidget);
    expect(chip(), isNull);

    // Past where the chip used to appear (160), with the day's header still
    // on its way up and the heading in full view: nothing to add.
    final lead = tester.getRect(header).top - tester.getRect(list).top;
    expect(lead, greaterThan(170), reason: 'the header is taller than 160');
    await tester.drag(list, Offset(0, -(lead - 60)));
    await tester.pumpAndSettle();
    expect(header, findsOneWidget);
    expect(chip(), isNull, reason: 'the heading on screen already says it');

    // Well into the day, its heading gone: now the chip names it.
    await tester.drag(list, const Offset(0, -700));
    await tester.pumpAndSettle();
    expect(chip(), 'Today');
    // The one "Today" left on screen is the chip's own.
    expect(header, findsOneWidget);
    expect(
      find.descendant(of: find.byType(TimelineStickyDay), matching: header),
      findsOneWidget,
    );
    await tester.tap(find.byType(NexLivingLogotype));
    await tester.pumpAndSettle();
    final view = tester.widget<CustomScrollView>(list);
    expect(view.controller!.offset, view.controller!.position.minScrollExtent);
    expect(chip(), isNull);
  });

  testWidgets('a narrow home keeps the bar whole and search usable', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await h.services.captureText('a note to search under a narrow bar');
    await h.services.refreshTimeline();

    Future<void> pumpAt(double width) async {
      tester.view.physicalSize = Size(width, 700);
      await tester.pumpWidget(h.app());
      await tester.pumpAndSettle();
    }

    final bar = find.byType(AppBar);
    final mark = find.descendant(
      of: bar,
      matching: find.byType(NexLivingLogotype),
    );
    final pill = find.byType(NexSearchPill);

    // Ordinary phones keep the wordmark beside a field with room to type.
    for (final width in [412.0, 360.0]) {
      await pumpAt(width);
      expect(mark, findsOneWidget, reason: 'the mark stays at $width');
      expect(tester.takeException(), isNull, reason: 'no overflow at $width');
    }

    // On a 320dp phone the mark steps aside so the field is not left with a
    // handful of pixels, and every narrower bar still lays out whole.
    for (final width in [320.0, 280.0, 260.0, 240.0, 200.0]) {
      await pumpAt(width);
      expect(mark, findsNothing, reason: 'the mark steps aside at $width');
      expect(pill, findsOneWidget);
      final pillRect = tester.getRect(pill);
      expect(pillRect.left, greaterThanOrEqualTo(0));
      expect(pillRect.right, lessThanOrEqualTo(width));
      expect(tester.takeException(), isNull, reason: 'no overflow at $width');

      // Search opens, still has its way out, and comes back cleanly.
      await tester.tap(find.byType(TextField));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'searching at $width');
      expect(find.byTooltip('Close'), findsOneWidget);
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'closed at $width');
    }
  });
}
