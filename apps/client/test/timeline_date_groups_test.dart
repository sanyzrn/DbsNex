import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/l10n/app_localizations.dart';
import 'package:nex_client/platform/nex_services.dart';
import 'package:nex_client/screens/timeline/timeline_date_groups.dart';
import 'package:nex_client/screens/timeline_screen.dart';
import 'package:nex_core/nex_core.dart';

import 'support/nex_harness.dart';

Note _note(DateTime updatedAt, {bool pinned = false}) => Note(
  id: 'test',
  type: NoteType.text,
  content: 'Test',
  createdAt: DateTime(2020),
  updatedAt: updatedAt.toUtc(),
  pinnedAt: pinned ? updatedAt.toUtc() : null,
  deviceId: 'test',
  rev: 1,
  syncState: SyncState.pending,
);

void main() {
  final en = lookupAppLocalizations(const Locale('en'));
  final fa = lookupAppLocalizations(const Locale('fa'));

  test('last seven civil days win over the month, except pinned notes', () {
    final today = DateTime(2026, 9, 3, 0, 5);
    for (final solar in [true, false]) {
      final g = NexTimelineDateGroups(today, en, solar: solar);
      expect(g.bucketFor(_note(DateTime(2026, 9, 3, 0, 1))).$1, 'today');
      expect(g.bucketFor(_note(DateTime(2026, 9, 2, 23, 55))).$1, 'yesterday');
      expect(g.bucketFor(_note(DateTime(2026, 8, 28, 23, 59))), (
        'week',
        'Last 7 days',
      ));
      expect(
        g.bucketFor(_note(DateTime(2026, 8, 27, 23, 59))).$1,
        isNot('week'),
      );
      expect(g.bucketFor(_note(DateTime(2024), pinned: true)).$1, 'pinned');
    }
  });

  test('month membership uses the chosen calendar, labels use UI language', () {
    final now = DateTime(2026, 12, 16);
    final endAug = _note(DateTime(2026, 8, 31, 12));
    final startSep = _note(DateTime(2026, 9, 1, 12));
    expect(NexTimelineDateGroups(now, en, solar: false).bucketFor(endAug), (
      'date:gregorian:2026:8',
      'August',
    ));
    expect(NexTimelineDateGroups(now, fa, solar: false).bucketFor(startSep), (
      'date:gregorian:2026:9',
      'سپتامبر',
    ));
    final solar = NexTimelineDateGroups(now, fa, solar: true);
    expect(solar.bucketFor(endAug), ('date:jalali:1405:6', 'شهریور'));
    expect(solar.bucketFor(startSep), solar.bucketFor(endAug));
    expect(
      solar.bucketFor(_note(nexGregorianDate(1405, 6, 31))).$1,
      'date:jalali:1405:6',
    );
    expect(
      solar.bucketFor(_note(nexGregorianDate(1405, 7, 1))).$1,
      'date:jalali:1405:7',
    );
    expect(solar.bucketFor(_note(nexGregorianDate(1404, 6, 10))), (
      'date:jalali:1404:6',
      'شهریور ۱۴۰۴',
    ));
    expect(
      NexTimelineDateGroups(
        now,
        en,
        solar: true,
      ).bucketFor(_note(nexGregorianDate(1404, 7, 1))).$2,
      'Mehr 1404',
    );
    expect(solar.bucketFor(_note(DateTime(500, 7))).$1, 'date:gregorian:500:7');
  });

  for (final (locale, grid) in [('en', false), ('fa', true)]) {
    testWidgets(
      'open date headings have the shared count in $locale grid=$grid',
      (tester) async {
        tester.view.physicalSize = const Size(390, 1800);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final harness = await NexTestHarness.create(
          preferences: {
            'appearance.locale': locale,
            'appearance.timeline_grid': grid,
            'appearance.solar_calendar': false,
            'home.day_summary': false,
            'home.greeting': false,
          },
        );
        addTearDown(harness.dispose);
        final today = DateTime.now();
        final recent = DateTime(today.year, today.month, today.day - 3, 12);
        final prior = DateTime(today.year - 1, today.month, 1, 12);
        for (final (text, date) in [
          ('first recent', recent),
          ('second recent', recent),
          ('older note', prior),
        ]) {
          final note = (await harness.services.captureText(text))!;
          harness.db.backdate(note.id, date);
        }
        await harness.services.refreshTimeline();
        await tester.pumpWidget(harness.app());
        await tester.pumpAndSettle();
        final l10n = lookupAppLocalizations(Locale(locale));
        final headers = find.byWidgetPredicate(
          (w) => w.runtimeType.toString() == '_GroupHeader',
        );
        final recentHeader = find.ancestor(
          of: find.text(l10n.timelineGroupRecentDays),
          matching: headers,
        );
        Finder countIn(Finder header, int count) => find.descendant(
          of: header,
          matching: find.text(l10n.timelineGroupCount(count)),
        );
        expect(headers, findsNWidgets(2));
        expect(countIn(recentHeader, 2), findsOneWidget);
        expect(countIn(headers.last, 1), findsOneWidget);
        final count = tester.widget<Text>(countIn(recentHeader, 2));
        final theme = Theme.of(tester.element(recentHeader));
        expect(
          count.style,
          theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.outline),
        );
        await tester.tap(find.text(l10n.timelineGroupRecentDays));
        await tester.pumpAndSettle();
        expect(find.text('first recent'), findsNothing);
        expect(countIn(recentHeader, 2), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('open home regroups at midnight without a note changing', (
    tester,
  ) async {
    final harness = await NexTestHarness.create(
      preferences: {
        'appearance.solar_calendar': false,
        'home.day_summary': false,
        'home.greeting': false,
      },
    );
    addTearDown(harness.dispose);
    final latest = (await harness.services.captureText('Current note'))!;
    final oldest = (await harness.services.captureText('Six days old'))!;
    harness.db.backdate(latest.id, DateTime(2026, 9, 1, 12));
    harness.db.backdate(oldest.id, DateTime(2026, 8, 26, 12));
    await harness.services.refreshTimeline();
    final start = tester.binding.clock.now();
    final beforeMidnight = DateTime(2026, 9, 1, 23, 59, 45);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: TimelineScreen(
          services: harness.services,
          preferences: harness.preferences,
          clock: () =>
              beforeMidnight.add(tester.binding.clock.now().difference(start)),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text(en.timelineGroupToday), findsOneWidget);
    expect(find.text(en.timelineGroupRecentDays), findsOneWidget);

    await tester.pump(const Duration(seconds: 16));
    await tester.pumpAndSettle();
    expect(find.text(en.timelineGroupToday), findsNothing);
    expect(find.text(en.timelineGroupRecentDays), findsNothing);
    expect(find.text(en.timelineGroupYesterday), findsOneWidget);
    expect(find.text('August'), findsOneWidget);
  });

  testWidgets('an empty home still turns its date and greeting at midnight', (
    tester,
  ) async {
    final harness = await NexTestHarness.create(
      preferences: {
        'appearance.solar_calendar': false,
        'home.day_summary': false,
      },
    );
    addTearDown(harness.dispose);
    final start = tester.binding.clock.now();
    final beforeMidnight = DateTime(2026, 9, 1, 23, 59, 45);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: TimelineScreen(
          services: harness.services,
          preferences: harness.preferences,
          clock: () =>
              beforeMidnight.add(tester.binding.clock.now().difference(start)),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Tuesday, 1 September 2026'), findsOneWidget);

    // Nothing is written at midnight; the date line and greeting still move
    // on because the screen armed its own boundary timer rather than waiting
    // for a note to arrive first.
    await tester.pump(const Duration(seconds: 16));
    await tester.pumpAndSettle();
    expect(find.text('Tuesday, 1 September 2026'), findsNothing);
    expect(find.text('Wednesday, 2 September 2026'), findsOneWidget);
  });

  for (final grid in [false, true]) {
    testWidgets('a live calendar switch regroups home (grid=$grid)', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(840, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final harness = await NexTestHarness.create(
        preferences: {
          'appearance.locale': 'fa',
          'appearance.solar_calendar': false,
        },
      );
      addTearDown(harness.dispose);
      await harness.preferences.setTimelineGrid(grid);
      final newer = (await harness.services.captureText('یادداشت دوم'))!;
      final older = (await harness.services.captureText('یادداشت اول'))!;
      harness.db.backdate(newer.id, DateTime(2024, 9, 1, 12));
      harness.db.backdate(older.id, DateTime(2024, 8, 31, 12));
      await harness.services.refreshTimeline();
      await tester.pumpWidget(harness.app());
      await tester.pumpAndSettle();
      expect(find.text('سپتامبر ۲۰۲۴'), findsOneWidget);
      expect(find.text('اوت ۲۰۲۴'), findsOneWidget);
      expect(find.text('شهریور ۱۴۰۳'), findsNothing);

      await harness.preferences.setSolarCalendar(true);
      await tester.pumpAndSettle();
      expect(find.text('شهریور ۱۴۰۳'), findsOneWidget);
      expect(find.text('سپتامبر ۲۰۲۴'), findsNothing);
      expect(find.text('اوت ۲۰۲۴'), findsNothing);
      final second = find.text('یادداشت دوم');
      final first = find.text('یادداشت اول');
      expect(second, findsOneWidget);
      expect(first, findsOneWidget);
      final secondAt = tester.getTopRight(second);
      final firstAt = tester.getTopRight(first);
      expect(
        secondAt.dy < firstAt.dy || (grid && secondAt.dx > firstAt.dx),
        isTrue,
      );
      await tester.tap(find.text('شهریور ۱۴۰۳'));
      await tester.pumpAndSettle();
      expect(second, findsNothing);
      expect(first, findsNothing);
      expect(
        harness.preferences.collapsedTimelineGroups,
        contains('date:jalali:1403:6'),
      );

      await harness.preferences.setSolarCalendar(false);
      await tester.pumpAndSettle();
      expect(find.text('سپتامبر ۲۰۲۴'), findsOneWidget);
      expect(find.text('اوت ۲۰۲۴'), findsOneWidget);
      expect(second, findsOneWidget);
      expect(first, findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
