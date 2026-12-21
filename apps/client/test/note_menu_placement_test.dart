import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/l10n/app_localizations.dart';
import 'package:nex_client/platform/hold_menu.dart';
import 'package:nex_client/platform/nex_services.dart';
import 'package:nex_client/widgets/note_context_menu.dart';
import 'package:nex_client/widgets/note_emoji_picker.dart';
import 'package:nex_ui/nex_ui.dart';

import 'support/nex_harness.dart';

void main() {
  void phone(WidgetTester tester) {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 720);
    tester.view.viewPadding = const FakeViewPadding(top: 30, bottom: 24);
    addTearDown(tester.view.reset);
  }

  void separated(WidgetTester tester, Rect card, {required bool above}) {
    final menu = tester.getRect(find.byType(NexMenuPanel));
    for (final rect in [card, menu]) {
      expect(rect.top, greaterThanOrEqualTo(30));
      expect(rect.bottom, lessThanOrEqualTo(696));
      expect(rect.left, greaterThanOrEqualTo(0));
      expect(rect.right, lessThanOrEqualTo(390));
    }
    final gap = above ? card.top - menu.bottom : menu.top - card.bottom;
    expect(gap, greaterThanOrEqualTo(NexSpacing.sm - 0.01));
  }

  for (final grid in [false, true]) {
    for (final lang in ['en', 'fa']) {
      testWidgets('timeline edges in ${grid ? "grid" : "list"} ($lang)', (
        tester,
      ) async {
        phone(tester);
        final h = await NexTestHarness.create(
          preferences: {
            'appearance.locale': lang,
            'appearance.timeline_grid': grid,
          },
        );
        addTearDown(h.dispose);
        for (var i = 0; i < 24; i++) {
          await h.services.captureText(lang == 'fa' ? 'یادداشت $i' : 'Note $i');
        }
        await h.services.refreshTimeline();
        await tester.pumpWidget(h.app());
        await tester.pumpAndSettle();

        // Move the scenic header away so the grid has cards on both sides
        // of the midpoint, including at the short viewport used here.
        if (grid) {
          await tester.drag(
            find.byType(CustomScrollView),
            const Offset(0, -180),
          );
          await tester.pumpAndSettle();
        }
        for (final above in [false, true]) {
          final visible = find.byType(NoteContextMenu).hitTestable();
          final anchor = above ? visible.last : visible.first;
          final widget = tester.widget<NoteContextMenu>(anchor);
          final child = find.byWidget(widget.child);
          final original = tester.getRect(child);
          final element = tester.element(child);
          expect(
            above ? original.center.dy > 360 : original.center.dy < 360,
            isTrue,
          );
          final context = tester.element(anchor);
          final insets = widget.cardInsets.resolve(Directionality.of(context));
          final l10n = AppLocalizations.of(context);
          await tester.longPress(anchor);
          await tester.pumpAndSettle();
          expect(find.text(l10n.copy), findsOneWidget);
          final panel = tester.getRect(find.byType(NexMenuPanel));
          final strip = tester.getRect(find.byType(NoteEmojiStrip));
          expect(panel.width, inInclusiveRange(180, 198));
          expect(strip.width, 192);
          expect(strip.center.dx, closeTo(panel.center.dx, .01));
          expect(strip.bottom, lessThan(panel.top));
          expect(tester.element(child), same(element));
          separated(
            tester,
            insets.deflateRect(tester.getRect(child)),
            above: above,
          );
          final lifted = tester.getRect(child);
          final more = find.byKey(const ValueKey('note-emoji-more'));
          final fire = tester.getCenter(
            find.byKey(const ValueKey('note-emoji-quick-🔥')),
          );
          await tester.tap(more);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 60));
          final opening = tester.getRect(find.byType(NoteEmojiStrip));
          expect(opening.topLeft, strip.topLeft);
          expect(opening.height, greaterThan(strip.height));
          await tester.pumpAndSettle();
          final expanded = tester.getRect(find.byType(NoteEmojiStrip));
          expect(expanded.topLeft, strip.topLeft);
          expect(expanded.width, strip.width);
          expect(expanded.height, 5 * nexMinTapTarget);
          expect(
            tester.getCenter(find.byKey(const ValueKey('note-emoji-pick-🔥'))),
            fire,
          );
          expect(tester.getRect(child), lifted);
          expect(tester.element(child), same(element));
          expect(find.byType(BottomSheet), findsNothing);
          expect(find.byType(MenuItemButton).hitTestable(), findsNothing);
          expect(
            find.byKey(const ValueKey('note-emoji-pick-🎉')).hitTestable(),
            findsOneWidget,
          );
          if (above) {
            await tester.binding.handlePopRoute();
          } else {
            // The faded menu should not dispatch the action underneath.
            await tester.tapAt(Offset(panel.center.dx, panel.bottom - 24));
          }
          await tester.pumpAndSettle();
          expect(tester.getRect(find.byType(NoteEmojiStrip)), strip);
          expect(tester.getRect(find.byType(NexMenuPanel)), panel);
          expect(more.hitTestable(), findsOneWidget);
          expect(find.text(l10n.copy).hitTestable(), findsOneWidget);
          await tester.tapAt(const Offset(4, 350));
          await tester.pumpAndSettle();
          expect(find.byType(NexMenuPanel), findsNothing);
          expect(tester.getRect(child), original);
          expect(tester.element(child), same(element));
        }
      });
    }
  }

  for (final above in [false, true]) {
    for (final reduced in [false, true]) {
      testWidgets(
        'clipped card moves and returns (above=$above, reduced=$reduced)',
        (tester) async {
          phone(tester);
          const key = ValueKey('selected');
          await tester.pumpWidget(
            MaterialApp(
              locale: const Locale('fa'),
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(disableAnimations: reduced),
                child: child!,
              ),
              home: Scaffold(
                body: Stack(
                  children: [
                    Positioned(
                      top: above ? 620 : -40,
                      left: 16,
                      child: NoteContextMenu(
                        entries: [
                          for (final action in NexHoldAction.defaults)
                            NoteMenuEntry(action, () {}),
                        ],
                        child: const SizedBox(
                          key: key,
                          width: 175,
                          height: 140,
                          child: ColoredBox(color: Colors.green),
                        ),
                      ),
                    ),
                    Positioned(
                      top: above ? 692 : 0,
                      left: 0,
                      right: 0,
                      child: const SizedBox(
                        height: 26,
                        child: ColoredBox(color: Colors.red),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
          final card = find.byKey(key);
          final start = tester.getRect(card);
          await tester.longPress(card);
          await tester.pump();
          if (!reduced) {
            await tester.pump(NexMotion.fast ~/ 2);
            final clip = find
                .ancestor(
                  of: find.byType(NexMenuPanel),
                  matching: find.byType(ClipRect),
                )
                .first;
            final size = tester.getSize(clip);
            final shown = tester.widget<ClipRect>(clip).clipper!.getClip(size);
            expect(shown.height, inExclusiveRange(0, size.height));
            if (above) {
              expect(shown.bottom, closeTo(size.height, 0.01));
            } else {
              expect(shown.top, 0);
            }
            expect(tester.getRect(card), isNot(start));
            await tester.pump(NexMotion.enter);
          }
          final settled = tester.getRect(card);
          separated(tester, settled, above: above);
          expect(settled.size, start.size);
          await tester.tapAt(const Offset(350, 340));
          await tester.pump();
          if (!reduced) {
            await tester.pump(NexMotion.standard ~/ 2);
            final position = tester.getRect(card).top;
            expect(
              position,
              inExclusiveRange(
                above ? settled.top : start.top,
                above ? start.top : settled.top,
              ),
            );
            await tester.pumpAndSettle();
          }
          expect(find.byType(NexMenuPanel), findsNothing);
          expect(tester.getRect(card), start);
        },
      );
    }
  }

  testWidgets('a short menu scrolls all emoji in place with motion disabled', (
    tester,
  ) async {
    phone(tester);
    final picks = <String?>[];
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: true),
          child: child!,
        ),
        home: Scaffold(
          body: Center(
            child: NoteContextMenu(
              onEmoji: picks.add,
              emoji: '🎉',
              entries: [
                NoteMenuEntry(
                  NexHoldAction.select,
                  () => fail('hidden action'),
                ),
              ],
              child: const Text('hold'),
            ),
          ),
        ),
      ),
    );
    await tester.longPress(find.text('hold'));
    await tester.pumpAndSettle();
    final strip = find.byType(NoteEmojiStrip);
    final origin = tester.getTopLeft(strip);
    await tester.tap(find.byKey(const ValueKey('note-emoji-more')));
    await tester.pump();
    expect(tester.getTopLeft(strip), origin);
    expect(tester.widget<NoteEmojiStrip>(strip).progress, 1);
    final last = find.byKey(const ValueKey('note-emoji-pick-🎉'));
    await tester.ensureVisible(last);
    await tester.pumpAndSettle();
    await tester.tap(last);
    await tester.pumpAndSettle();
    expect(picks, [null]);
    expect(strip, findsNothing);
  });

  testWidgets('oversized preview fits and all actions stay reachable at 2x', (
    tester,
  ) async {
    phone(tester);
    const key = ValueKey('tall');
    var deleted = false;
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('fa'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(2)),
          child: child!,
        ),
        home: Scaffold(
          body: Align(
            alignment: Alignment.bottomCenter,
            child: NoteContextMenu(
              onEmoji: (_) {},
              entries: [
                for (final action in NexHoldAction.values)
                  NoteMenuEntry(
                    action,
                    () => deleted = action == NexHoldAction.delete,
                  ),
              ],
              child: const SizedBox(
                key: key,
                width: 350,
                height: 570,
                child: ColoredBox(color: Colors.green),
              ),
            ),
          ),
        ),
      ),
    );
    final card = find.byKey(key);
    final start = tester.getRect(card);
    await tester.longPress(card);
    await tester.pumpAndSettle();
    final preview = tester.getRect(card);
    expect(preview.height, lessThan(start.height));
    expect(preview.size.aspectRatio, closeTo(start.size.aspectRatio, .001));
    separated(tester, preview, above: true);
    final last = find.byType(MenuItemButton).last;
    await tester.ensureVisible(last);
    await tester.pumpAndSettle();
    await tester.tap(last);
    await tester.pumpAndSettle();
    expect(deleted, isTrue);
    expect(tester.getRect(card), start);
    expect(tester.takeException(), isNull);
  });
}
