import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/l10n/app_localizations.dart';
import 'package:nex_client/platform/hold_menu.dart';
import 'package:nex_client/widgets/note_context_menu.dart';
import 'package:nex_client/widgets/note_emoji_picker.dart';
import 'package:nex_ui/nex_ui.dart';

/// The note's hold menu, which a tap outside must only close.
///
/// It was Flutter's stock menu, which closes on an outside tap and then lets
/// that tap carry on to whatever is underneath — opening another note, or
/// pressing a button — where the date heading's menu does nothing but close.
void main() {
  for (final reduced in [false, true]) {
    testWidgets(
      'hold and reaction motion use their own timing (reduced=$reduced)',
      (tester) async {
        tester.platformDispatcher.accessibilityFeaturesTestValue =
            FakeAccessibilityFeatures(disableAnimations: reduced);
        addTearDown(
          tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
        );
        await tester.pumpWidget(
          MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: NoteContextMenu(
                entries: [NoteMenuEntry(NexHoldAction.copy, () {})],
                onEmoji: (_) {},
                child: const SizedBox(height: 80, child: Text('Hold this')),
              ),
            ),
          ),
        );
        await tester.longPress(find.text('Hold this'));
        await tester.pumpAndSettle();
        final backdrop = find.byType(NexHoldMenuBackdrop);
        final motion = tester
            .widgetList<AnimatedBuilder>(
              find.ancestor(
                of: backdrop,
                matching: find.byType(AnimatedBuilder),
              ),
            )
            .map((builder) => builder.animation)
            .whereType<AnimationController>()
            .single;
        expect(motion.duration, Duration(milliseconds: reduced ? 0 : 220));
        expect(
          motion.reverseDuration,
          Duration(milliseconds: reduced ? 0 : 150),
        );
        await tester.tap(find.byKey(const ValueKey('note-emoji-more')));
        await tester.pump();
        final strip = find.byType(NoteEmojiStrip);
        final expansion = tester.widget<TweenAnimationBuilder<double>>(
          find.ancestor(
            of: strip,
            matching: find.byType(TweenAnimationBuilder<double>),
          ),
        );
        expect(expansion.duration, Duration(milliseconds: reduced ? 0 : 190));
        await tester.pumpAndSettle();
        expect(tester.widget<NoteEmojiStrip>(strip).progress, 1);
        // Generic transitions still use their original shared motion language.
        expect(NexMotion.enter, const Duration(milliseconds: 300));
        expect(NexMotion.standard, const Duration(milliseconds: 180));
        expect(NexMotion.pop, const Duration(milliseconds: 260));
      },
    );
  }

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

  testWidgets('opening and closing keeps the layout slot in place', (
    tester,
  ) async {
    var copies = 0;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: NoteContextMenu(
            entries: [NoteMenuEntry(NexHoldAction.copy, () => copies++)],
            child: const SizedBox(
              height: 80,
              width: double.infinity,
              child: Center(child: Text('A note')),
            ),
          ),
        ),
      ),
    );
    final note = find.byType(NoteContextMenu);
    final original = tester.getRect(note);
    await tester.longPress(find.text('A note'));
    await tester.pumpAndSettle();
    expect(find.text('Copy'), findsOneWidget);
    expect(tester.getRect(note), original);
    expect(find.byType(AnimatedScale), findsNothing);

    expect(find.byType(NexHoldMenuBackdrop), findsOneWidget);
    await tester.tap(find.text('Copy'));
    await tester.pump();
    // The first frame delivers MenuItemButton's callback. A second tap
    // during the return animation must not repeat it.
    expect(copies, 1);
    await tester.tap(find.text('Copy'));
    await tester.pump(const Duration(milliseconds: 32));
    expect(find.text('Copy'), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.text('Copy'), findsNothing);
    expect(copies, 1);
    expect(tester.getRect(note), original);
  });

  for (final reduced in [false, true]) {
    testWidgets('an action survives removal of its card (reduced=$reduced)', (
      tester,
    ) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          FakeAccessibilityFeatures(disableAnimations: reduced);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      var calls = 0;
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: NoteContextMenu(
              entries: [NoteMenuEntry(NexHoldAction.pin, () => calls++)],
              child: const Text('Pin this note'),
            ),
          ),
        ),
      );
      await tester.longPress(find.text('Pin this note'));
      await tester.pumpAndSettle();
      expect(calls, 0);
      await tester.tap(find.text('Pin'));
      await tester.pump();
      // A timeline refresh can remove the anchor before reverse completes.
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      expect(calls, 1);
    });
  }
}
