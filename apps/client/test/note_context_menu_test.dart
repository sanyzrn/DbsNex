import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/l10n/app_localizations.dart';
import 'package:nex_client/platform/hold_menu.dart';
import 'package:nex_client/widgets/note_context_menu.dart';
import 'package:nex_ui/nex_ui.dart';

/// The note's hold menu, which a tap outside must only close.
///
/// It was Flutter's stock menu, which closes on an outside tap and then lets
/// that tap carry on to whatever is underneath — opening another note, or
/// pressing a button — where the date heading's menu does nothing but close.
void main() {
  testWidgets('a tap outside the hold menu only closes it', (tester) async {
    var pressed = 0;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: Column(
            children: [
              NoteContextMenu(
                entries: [
                  NoteMenuEntry(NexHoldAction.copy, () {}),
                  NoteMenuEntry(NexHoldAction.caption, () {}),
                  NoteMenuEntry(NexHoldAction.delete, () {}),
                ],
                child: const SizedBox(
                  height: 80,
                  width: double.infinity,
                  child: Center(child: Text('A note')),
                ),
              ),
              const SizedBox(height: 400),
              TextButton(
                onPressed: () => pressed++,
                child: const Text('Something else'),
              ),
            ],
          ),
        ),
      ),
    );

    await tester.longPress(find.text('A note'));
    await tester.pumpAndSettle();
    expect(find.text('Copy'), findsOneWidget);
    expect(find.text('Caption'), findsOneWidget);
    // Every item carries an icon now, Delete included.
    expect(
      find.descendant(
        of: find.widgetWithText(MenuItemButton, 'Delete'),
        matching: find.byIcon(Icons.delete_outline),
      ),
      findsOneWidget,
    );

    await tester.tap(find.text('Something else'), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(find.text('Copy'), findsNothing);
    expect(pressed, 0);

    await tester.tap(find.text('Something else'));
    await tester.pumpAndSettle();
    expect(pressed, 1);
  });

  testWidgets('a tap on the note that owns the open menu only closes it', (
    tester,
  ) async {
    var opened = 0;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: NoteContextMenu(
            entries: [
              NoteMenuEntry(NexHoldAction.copy, () {}),
              NoteMenuEntry(NexHoldAction.delete, () {}),
            ],
            child: InkWell(
              onTap: () => opened++,
              child: const SizedBox(
                height: 80,
                width: double.infinity,
                child: Center(child: Text('A note')),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.longPress(find.text('A note'));
    await tester.pumpAndSettle();
    expect(find.text('Copy'), findsOneWidget);

    // The card sits inside the menu's own tap region, so this tap used to
    // leave the menu open and open the note's details underneath it. The
    // card absorbs the tap on purpose, hence no hit-test warning.
    await tester.tap(find.text('A note'), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(find.text('Copy'), findsNothing);
    expect(opened, 0);

    await tester.tap(find.text('A note'));
    await tester.pumpAndSettle();
    expect(opened, 1);
  });

  testWidgets('inside a screen guard the menu takes the screen\'s rule', (
    tester,
  ) async {
    // W4.5: one guard for the screen. Opening the menu puts away whatever
    // else was open (a swiped card), and a guarded control beside it only
    // closes the menu.
    final guard = NexTapGuardController();
    var swipeClosed = 0;
    var folded = 0;
    guard.open('swiped card', close: () => swipeClosed++);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: NexTapGuard(
            controller: guard,
            child: Column(
              children: [
                NoteContextMenu(
                  entries: [NoteMenuEntry(NexHoldAction.copy, () {})],
                  child: const SizedBox(
                    height: 80,
                    width: double.infinity,
                    child: Center(child: Text('A note')),
                  ),
                ),
                NexTapGuarded(
                  child: TextButton(
                    onPressed: () => folded++,
                    child: const Text('Yesterday'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    await tester.longPress(find.text('A note'));
    await tester.pumpAndSettle();
    expect(swipeClosed, 1);
    expect(find.text('Copy'), findsOneWidget);
    expect(guard.isOpen, isTrue);

    await tester.tap(find.text('Yesterday'), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(find.text('Copy'), findsNothing);
    expect(folded, 0);
    expect(guard.isOpen, isFalse);
  });

  testWidgets('hold pulse settles with menu still open', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: NoteContextMenu(
            entries: [NoteMenuEntry(NexHoldAction.copy, () {})],
            child: const SizedBox(
              height: 80,
              width: double.infinity,
              child: Center(child: Text('A note')),
            ),
          ),
        ),
      ),
    );
    double scaleOf() =>
        tester.widget<AnimatedScale>(find.byType(AnimatedScale)).scale;

    expect(scaleOf(), 1.0);
    await tester.longPress(find.text('A note'));
    await tester.pumpAndSettle();
    expect(find.text('Copy'), findsOneWidget);
    // A transient tap response returns to the original geometry after
    // the animation settles, while the actual menu stays visible.
    expect(scaleOf(), 1.0);

    expect(tester.widget<MenuAnchor>(find.byType(MenuAnchor)).animated, isTrue);
    await tester.tap(find.text('Copy'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 32));
    expect(find.text('Copy'), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.text('Copy'), findsNothing);
    expect(scaleOf(), 1.0);
  });
}
