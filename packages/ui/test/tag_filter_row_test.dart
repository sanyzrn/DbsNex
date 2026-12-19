import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_core/nex_core.dart';
import 'package:nex_ui/nex_ui.dart';

/// What the row of pills promises now that more than one can be on.
///
/// The old row held a single id, so picking a second tag silently dropped the
/// first and the row could not answer "these two". Toggling lives inside the
/// widget rather than at each call site, so that everyone gets the same
/// answer to the one question with two plausible answers: what happens when
/// the last selected tag is turned off.
void main() {
  Tag tag(String id, String name) =>
      Tag(id: id, name: name, createdAt: DateTime.utc(2026));

  final tags = [tag('a', 'Work'), tag('b', 'Home'), tag('c', 'Idea')];

  for (final dark in [false, true]) {
    for (final comfort in [false, true]) {
      for (final seed in [null, const Color(0xFFFFD24A)]) {
        testWidgets('selected filter is readable: dark=$dark comfort=$comfort '
            'custom=${seed != null}', (tester) async {
          final theme = dark
              ? nexDarkTheme(comfortMode: comfort, accentSeed: seed)
              : nexLightTheme(comfortMode: comfort, accentSeed: seed);
          await tester.pumpWidget(
            MaterialApp(
              theme: theme,
              home: Directionality(
                textDirection: comfort ? TextDirection.rtl : TextDirection.ltr,
                child: Scaffold(
                  body: TagFilterRow(
                    tags: tags,
                    selectedTagIds: const {'a'},
                    onSelected: (_) {},
                  ),
                ),
              ),
            ),
          );
          final label = find.text('Work');
          final pill = find.ancestor(
            of: label,
            matching: find.byType(NexTappable),
          );
          // The pill's fill is an AnimatedContainer since the visual audit
          // (F-18): read the target decoration straight off the widget —
          // an implicit animation exposes what it is animating *to*.
          final container = tester.widget<AnimatedContainer>(
            find.descendant(of: pill, matching: find.byType(AnimatedContainer)),
          );
          final fill = (container.decoration as BoxDecoration).color!;
          final foreground = tester.widget<Text>(label).style!.color!;
          final background = Color.alphaBlend(
            fill,
            theme.scaffoldBackgroundColor,
          );
          expect(
            nexContrast(foreground, background),
            greaterThanOrEqualTo(4.5),
          );
          expect(fill, theme.colorScheme.primary.withValues(alpha: .12));
          expect(tester.takeException(), isNull);
        });
      }
    }
  }

  /// Pumps the row and hands back the last selection it reported.
  Future<Set<String>? Function()> pump(
    WidgetTester tester,
    Set<String> selected,
  ) async {
    Set<String>? latest;
    await tester.pumpWidget(
      MaterialApp(
        theme: nexLightTheme(),
        home: Scaffold(
          body: TagFilterRow(
            tags: tags,
            selectedTagIds: selected,
            allLabel: 'All',
            onSelected: (value) => latest = value,
          ),
        ),
      ),
    );
    return () => latest;
  }

  testWidgets('counts remain tiny, muted, and independent of selection', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: nexLightTheme(),
        home: Scaffold(
          body: TagFilterRow(
            tags: tags.take(2).toList(),
            tagCounts: const {'a': 4, 'b': 3},
            selectedTagIds: const {'a'},
            onSelected: (_) {},
          ),
        ),
      ),
    );
    expect(find.text('Work'), findsOneWidget);
    expect(find.text('Home'), findsOneWidget);
    expect(find.text('4'), findsOneWidget);
    expect(find.text('3'), findsOneWidget);
    // At the theme's own caption floor with full alpha (V-10): the count is
    // a real number a person reads to judge a filter — the 10px/60% label
    // it was measured 2.35:1 in Light.
    final style = tester.widget<Text>(find.text('4')).style!;
    expect(style.fontSize, 12);
    expect(style.color, nexLightTheme().colorScheme.onSurfaceVariant);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a second tag joins the first rather than replacing it', (
    tester,
  ) async {
    final reported = await pump(tester, {'a'});
    await tester.tap(find.text('Home'));
    expect(reported(), {'a', 'b'});
  });

  testWidgets('tapping a selected tag turns it off', (tester) async {
    final reported = await pump(tester, {'a', 'b'});
    await tester.tap(find.text('Work'));
    expect(reported(), {'b'});
  });

  testWidgets('turning the last one off is the same as All', (tester) async {
    final reported = await pump(tester, {'a'});
    await tester.tap(find.text('Work'));
    expect(
      reported(),
      isEmpty,
      reason: 'an empty set is what "no filter" is spelled as',
    );
  });

  testWidgets('All clears the lot, and cannot put one back', (tester) async {
    final reported = await pump(tester, {'a', 'c'});
    await tester.tap(find.text('All'));
    expect(reported(), isEmpty);

    // Already clear: tapping the absence of a filter cannot create one.
    final again = await pump(tester, const {});
    await tester.tap(find.text('All'));
    expect(again(), isEmpty);
  });

  testWidgets('every selected pill is drawn as selected, not just one', (
    tester,
  ) async {
    await pump(tester, {'a', 'c'});
    // `NexTappable.selected` is what the pill paints from, and it is the only
    // thing that says "you are looking through this one".
    Set<String> lit() => {
      for (final t in tags)
        if (tester
            .widget<NexTappable>(
              find.ancestor(
                of: find.text(t.name),
                matching: find.byType(NexTappable),
              ),
            )
            .selected)
          t.id,
    };
    expect(lit(), {'a', 'c'});
  });

  testWidgets('the caller is never handed the set it gave', (tester) async {
    // Mutating the incoming set in place would change the caller's state
    // without a rebuild, and `const {}` would throw outright.
    const given = <String>{'a'};
    final reported = await pump(tester, given);
    await tester.tap(find.text('Home'));
    expect(given, {'a'});
    expect(reported(), isNot(same(given)));
  });

  testWidgets('a Latin tag reads left-to-right under a Persian row', (
    tester,
  ) async {
    // `C++` worn by an RTL row of pills used to render as `++C` — the
    // glyphs followed the row's direction instead of the name's own. The
    // count beside a label already took its own direction; the label now
    // does too.
    await tester.pumpWidget(
      MaterialApp(
        theme: nexLightTheme(),
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            body: TagFilterRow(
              tags: [tag('c', 'C++')],
              selectedTagIds: {},
              onSelected: (_) {},
            ),
          ),
        ),
      ),
    );
    final label = tester.widget<Text>(find.text('C++'));
    expect(label.textDirection, TextDirection.ltr);
    expect(tester.takeException(), isNull);
  });
  for (final look in ['light', 'dark', 'glass']) {
    for (final rtl in [false, true]) {
      for (final scale in [1.0, 1.8]) {
        testWidgets(
          'filter matches tag surface ($look, rtl=$rtl, scale=$scale)',
          (tester) async {
            var opened = false;
            await tester.pumpWidget(
              MaterialApp(
                theme: look == 'dark'
                    ? nexDarkTheme()
                    : nexLightTheme(liquidGlass: look == 'glass'),
                home: MediaQuery(
                  data: MediaQueryData(textScaler: TextScaler.linear(scale)),
                  child: Directionality(
                    textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
                    child: Scaffold(
                      body: TagFilterRow(
                        tags: [tag('work', rtl ? 'کار' : 'Work')],
                        selectedTagIds: const {},
                        leading: NexTagFilterButton(
                          label: 'Filters',
                          onTap: () => opened = true,
                        ),
                        onSelected: (_) {},
                      ),
                    ),
                  ),
                ),
              ),
            );
            final filter = find.descendant(
              of: find.byType(NexTagFilterButton),
              matching: find.byType(NexGlassSurface),
            );
            final pill = find.descendant(
              of: find.ancestor(
                of: find.text(rtl ? 'کار' : 'Work'),
                matching: find.byType(NexTappable),
              ),
              matching: find.byType(NexGlassSurface),
            );
            expect(
              tester.getSize(filter).height,
              closeTo(tester.getSize(pill).height, 0.6),
            );
            final target = find.descendant(
              of: find.byType(NexTagFilterButton),
              matching: find.byType(NexTappable),
            );
            expect(
              tester.getSize(target).height,
              greaterThanOrEqualTo(nexMinTapTarget),
            );
            await tester.tap(find.byType(NexTagFilterButton));
            expect(opened, isTrue);
            expect(tester.takeException(), isNull);
          },
        );
      }
    }
  }
  testWidgets('an icon pill wears the glyph it is given and turns a new one '
      'over into place', (tester) async {
    // The list-or-grid switch at the end of the timeline's tag row (2.8.0)
    // is the filter's own pill with another glyph.
    var grid = false;
    late StateSetter rebuild;
    await tester.pumpWidget(
      MaterialApp(
        theme: nexLightTheme(),
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) {
              rebuild = setState;
              return NexTagFilterButton(
                label: 'View',
                icon: grid
                    ? Icons.view_agenda_outlined
                    : Icons.grid_view_rounded,
                onTap: () {},
              );
            },
          ),
        ),
      ),
    );
    expect(find.byIcon(Icons.grid_view_rounded), findsOneWidget);
    expect(find.byIcon(Icons.tune), findsNothing);
    expect(
      tester.getSize(find.byType(NexTappable)).height,
      greaterThanOrEqualTo(nexMinTapTarget),
    );

    rebuild(() => grid = true);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    // Mid-change both glyphs are there: one leaving, one arriving.
    expect(find.byIcon(Icons.view_agenda_outlined), findsOneWidget);
    expect(find.byIcon(Icons.grid_view_rounded), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.grid_view_rounded), findsNothing);
    expect(find.bySemanticsLabel('View'), findsOneWidget);
  });

  testWidgets('tag counts use Persian digits in Persian locale', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: nexLightTheme(),
        home: Builder(
          builder: (context) => Localizations.override(
            context: context,
            locale: const Locale('fa'),
            child: Directionality(
              textDirection: TextDirection.rtl,
              child: Scaffold(
                body: TagFilterRow(
                  tags: tags.take(2).toList(),
                  tagCounts: const {'a': 4, 'b': 13},
                  selectedTagIds: const {},
                  onSelected: (_) {},
                ),
              ),
            ),
          ),
        ),
      ),
    );
    expect(find.text('۴'), findsOneWidget);
    expect(find.text('۱۳'), findsOneWidget);
  });

  testWidgets(
    'a long rail builds only nearby pills and keeps selection motion',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final many = List.generate(300, (i) => tag('$i', 'Tag $i'));
      Set<String> selected = {};
      await tester.pumpWidget(
        MaterialApp(
          theme: nexLightTheme(),
          home: Scaffold(
            body: StatefulBuilder(
              builder: (_, setState) => TagFilterRow(
                tags: many,
                selectedTagIds: selected,
                onSelected: (value) => setState(() => selected = value),
              ),
            ),
          ),
        ),
      );
      expect(find.byType(NexTappable).evaluate().length, lessThan(20));
      final pill = find.ancestor(
        of: find.text('Tag 0'),
        matching: find.byType(NexTappable),
      );
      final fill = find.descendant(
        of: pill,
        matching: find.byType(AnimatedContainer),
      );
      final identity = tester.element(fill);
      await tester.tap(find.text('Tag 0'));
      await tester.pump();
      expect(tester.element(fill), same(identity));
      expect(selected, {'0'});
      await tester.pumpAndSettle();
      await tester.drag(find.byType(ListView), const Offset(-700, 0));
      await tester.pumpAndSettle();
      expect(find.text('Tag 0'), findsNothing);
      expect(find.byType(NexTappable).evaluate().length, lessThan(25));
      expect(tester.takeException(), isNull);
    },
  );
}
