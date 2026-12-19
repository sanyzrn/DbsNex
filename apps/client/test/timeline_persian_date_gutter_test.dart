import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/l10n/app_localizations.dart';
import 'package:nex_client/platform/nex_services.dart';
import 'package:nex_client/platform/timeline_shelves.dart';
import 'package:nex_ui/nex_ui.dart';

import 'support/nex_harness.dart';

void main() {
  for (final (locale, grid) in [('en', false), ('fa', false), ('fa', true)]) {
    testWidgets(
      'date and shelf marks mirror balanced edges in $locale grid=$grid',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final h = await NexTestHarness.create(
          preferences: {
            'appearance.locale': locale,
            'appearance.timeline_grid': grid,
          },
        );
        addTearDown(h.dispose);
        await h.preferences.setShowGreeting(false);
        final note = (await h.services.captureText('A sample note'))!;
        await h.services.addTag(
          noteId: note.id,
          name: 'Work',
          color: '#E11D48',
        );
        await h.services.refreshTimeline();
        await tester.pumpWidget(h.app());
        await tester.pumpAndSettle();
        final frame = find.byKey(const ValueKey('timeline-viewport-frame'));
        final l10n = AppLocalizations.of(tester.element(frame));
        final rtl = locale == 'fa';
        final bounds = tester.getRect(frame);
        final headings = find.byWidgetPredicate(
          (widget) => widget.runtimeType.toString() == '_GroupHeader',
        );

        void check(Finder row, Finder leading) {
          final headingTap = tester.widget<InkWell>(
            find.ancestor(of: leading, matching: find.byType(InkWell)).first,
          );
          expect(headingTap.splashFactory, NoSplash.splashFactory);
          expect(headingTap.highlightColor, Colors.transparent);
          expect(headingTap.hoverColor, Colors.transparent);
          expect(headingTap.focusColor?.a, greaterThan(0));
          expect(headingTap.onTap, isNotNull);
          final menu = find.descendant(
            of: row,
            matching: find.byTooltip(l10n.groupActions),
          );
          final dots = find.descendant(
            of: menu,
            matching: find.byIcon(Icons.more_horiz),
          );
          final leadingRect = tester.getRect(leading);
          final dotsRect = tester.getRect(dots);
          final leadingInset = rtl
              ? bounds.right - leadingRect.right
              : leadingRect.left - bounds.left;
          final menuInset = rtl
              ? dotsRect.left - bounds.left
              : bounds.right - dotsRect.right;
          expect(leadingInset, NexSpacing.md * 2);
          // The Icon widget has a little blank space before the first painted dot.
          expect(leadingInset - menuInset, inInclusiveRange(0, 3));
          expect((leadingRect.center.dx > dotsRect.center.dx), rtl);
        }

        check(headings.first, find.text(l10n.timelineGroupToday));
        await tester.tap(
          find.descendant(
            of: headings.first,
            matching: find.byTooltip(l10n.groupActions),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text(l10n.groupDelete), findsOneWidget);
        expect(find.text('A sample note'), findsOneWidget);
        await tester.tapAt(const Offset(20, 800));
        await tester.pumpAndSettle();

        await h.preferences.setTimelineArrangement(NexTimelineArrangement.type);
        await tester.pumpAndSettle();
        check(
          headings.first,
          find.descendant(
            of: headings.first,
            matching: find.byIcon(nexNoteTypeIcon('text')),
          ),
        );

        await h.preferences.setTimelineArrangement(NexTimelineArrangement.tag);
        await tester.pumpAndSettle();
        final slottedDot = find.descendant(
          of: headings.first,
          matching: find.byWidgetPredicate(
            (w) =>
                w is Container &&
                w.decoration is BoxDecoration &&
                (w.decoration! as BoxDecoration).color ==
                    const Color(0xFFE11D48),
          ),
        );
        check(headings.first, slottedDot);

        expect(await h.services.pinNote(note.id), isTrue);
        await h.services.refreshTimeline();
        await tester.pumpAndSettle();
        final pinned = find
            .ancestor(
              of: find.text(l10n.timelineGroupPinned),
              matching: headings,
            )
            .first;
        check(
          pinned,
          find.descendant(
            of: pinned,
            matching: find.byIcon(Icons.push_pin_outlined),
          ),
        );
        expect(tester.takeException(), isNull);
      },
    );
  }
}
