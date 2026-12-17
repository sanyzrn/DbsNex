import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/l10n/app_localizations.dart';
import 'package:nex_client/platform/hold_menu.dart';
import 'package:nex_client/widgets/note_context_menu.dart';
import 'package:nex_ui/nex_ui.dart';

/// Every floating menu wears the same surface, in every visual style:
/// a backdrop behind it, elevation 8 with the soft menu shadow and a
/// hairline `outlineVariant` edge in light, dark and minimal, and the glass
/// surface (zero elevation, no extra edge) in the glass style.
void main() {
  ThemeData themeFor(String mode) {
    switch (mode) {
      case 'light':
        return nexLightTheme();
      case 'dark':
        return nexDarkTheme();
      case 'minimal':
        final base = nexLightTheme();
        final style = base.extension<NexVisualStyle>()!;
        return base.copyWith(extensions: [style.copyWith(minimal: true)]);
      case 'glass':
        return nexLightTheme(liquidGlass: true);
    }
    throw ArgumentError(mode);
  }

  for (final above in [true, false]) {
    testWidgets(
      'menu reveals from its anchor and retracts back (above: $above)',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Center(
                child: Builder(
                  builder: (context) => above
                      ? TextButton(
                          onPressed: () => nexShowMenuAbove<String>(
                            context: context,
                            items: [nexMenuItem(value: 'one', label: 'Action')],
                          ),
                          child: const Text('Trigger'),
                        )
                      : NexPopupMenuButton<String>(
                          revealBelow: true,
                          itemBuilder: (_) => [
                            nexMenuItem(value: 'one', label: 'Action'),
                          ],
                          child: const Text('Trigger'),
                        ),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Trigger'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 80));
        final reveal = find.byWidgetPredicate(
          (widget) =>
              widget is ClipRect && widget.clipper is NexMenuRevealClipper,
        );
        final size = tester.getSize(reveal);
        // The reveal clips the menu panel itself, not the entire viewport.
        expect(size, tester.getSize(find.byType(NexMenuPanel)));
        final clipper = tester.widget<ClipRect>(reveal).clipper!;
        final clip = clipper.getClip(size);
        expect(clip.height, greaterThan(0));
        expect(clip.height, lessThan(size.height));
        expect(
          above ? clip.bottom : clip.top,
          closeTo(above ? size.height : 0, 0.001),
        );
        await tester.pump(const Duration(milliseconds: 220));
        expect(tester.widget<ClipRect>(reveal).clipBehavior, Clip.none);
        await tester.tapAt(const Offset(20, 20));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 60));
        final reverse = tester.widget<ClipRect>(reveal).clipper!.getClip(size);
        expect(reverse.height, lessThan(size.height));
        expect(reverse.height, greaterThan(0));
        expect(
          above ? reverse.bottom : reverse.top,
          closeTo(above ? size.height : 0, 0.001),
        );
        await tester.pump(const Duration(milliseconds: 120));
        await tester.pumpAndSettle();
        expect(reveal, findsNothing);
      },
    );
  }

  const modes = ['light', 'dark', 'minimal', 'glass'];

  testWidgets('a menu near the system inset uses the open side', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.bottomRight,
            child: NexPopupMenuButton<String>(
              revealBelow: true,
              itemBuilder: (_) => [
                nexMenuItem(value: 'one', label: 'Open item'),
              ],
              child: const SizedBox(
                height: 48,
                width: 100,
                child: Center(child: Text('Menu')),
              ),
            ),
          ),
        ),
      ),
    );
    final trigger = tester.getRect(find.byType(NexPopupMenuButton<String>));
    await tester.tap(find.text('Menu'));
    await tester.pumpAndSettle();
    expect(
      tester.getRect(find.byType(NexMenuPanel)).bottom,
      lessThan(trigger.top),
    );
    final item = find.text('Open item');
    expect(item.hitTestable(), findsOneWidget);
    await tester.tap(item);
    await tester.pumpAndSettle();
    expect(item, findsNothing);
  });

  Widget app(String mode, Widget home, {bool reduceMotion = false}) =>
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(disableAnimations: reduceMotion),
          child: child!,
        ),
        theme: themeFor(mode),
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: home,
      );

  /// A route puts its scrim on a [ModalBarrier]; the hold menu paints it in
  /// an overlay instead, so both count.
  bool hasScrim(WidgetTester tester, Color color) =>
      tester
          .widgetList<ModalBarrier>(find.byType(ModalBarrier))
          .any((barrier) => barrier.color == color) ||
      tester
          .widgetList<ColoredBox>(find.byType(ColoredBox))
          .any((box) => box.color == color);

  /// The menu's own surface: the only rounded one carrying the menu shadow.
  Material menuSurface(WidgetTester tester) => tester
      .widgetList<Material>(find.byType(Material))
      .firstWhere(
        (material) =>
            material.shadowColor == nexMenuShadow &&
            material.shape is RoundedRectangleBorder,
      );

  void expectSurface(WidgetTester tester, String mode, {bool hold = false}) {
    final theme = themeFor(mode);
    final scheme = theme.colorScheme;
    final glass = mode == 'glass';
    final flat = glass || mode == 'minimal';
    final surface = menuSurface(tester);
    final shape = surface.shape! as RoundedRectangleBorder;

    expect(
      hasScrim(tester, hold ? nexHoldMenuScrim : nexMenuScrim),
      isTrue,
      reason: '$mode has no menu scrim',
    );
    expect(
      surface.elevation,
      flat ? 0 : nexMenuElevation,
      reason: '$mode menu has the wrong elevation',
    );
    expect(surface.shadowColor, nexMenuShadow);
    expect(
      surface.color,
      glass ? Colors.transparent : scheme.surfaceContainerHigh,
      reason: '$mode menu is not on the shared surface colour',
    );
    if (glass) {
      expect(shape.side, BorderSide.none);
    } else {
      expect(shape.side.width, 0.5);
      expect(shape.side.color, scheme.outlineVariant.withValues(alpha: 0.5));
    }
  }

  Future<void> dismiss(WidgetTester tester) async {
    await tester.tapAt(const Offset(4, 4));
    await tester.pumpAndSettle();
  }

  for (final reduced in [false, true]) {
    testWidgets('both note menus respect reduced motion ($reduced)', (
      tester,
    ) async {
      await tester.pumpWidget(
        app(
          'light',
          Scaffold(
            body: Column(
              children: [
                NoteContextMenu(
                  entries: [NoteMenuEntry(NexHoldAction.copy, () {})],
                  child: const Center(child: Text('Hold this')),
                ),
                Builder(
                  builder: (context) => TextButton(
                    onPressed: () => nexShowMenuAbove<String>(
                      context: context,
                      items: [
                        nexMenuItem(
                          value: 'share',
                          icon: Icons.share,
                          label: 'Share',
                        ),
                      ],
                    ),
                    child: const Text('More'),
                  ),
                ),
              ],
            ),
          ),
          reduceMotion: reduced,
        ),
      );
      await tester.longPress(find.text('Hold this'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 32));
      final strength = tester
          .widget<NexHoldMenuBackdrop>(find.byType(NexHoldMenuBackdrop))
          .strength;
      expect(strength, reduced ? equals(1.0) : inExclusiveRange(0, 1));
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(750, 400));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 32));
      expect(find.text('Copy'), reduced ? findsNothing : findsOneWidget);
      if (!reduced) {
        expect(hasScrim(tester, nexHoldMenuScrim), isFalse);
      }
      await tester.pumpAndSettle();

      await tester.tap(find.text('More'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 32));
      final fade = find
          .ancestor(
            of: find.text('Share'),
            matching: find.byType(FadeTransition),
          )
          .first;
      final opacity = tester.widget<FadeTransition>(fade).opacity.value;
      if (reduced) {
        expect(opacity, 1);
      } else {
        expect(opacity, inExclusiveRange(0, 1));
      }
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(750, 400));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 32));
      expect(find.text('Share'), reduced ? findsNothing : findsOneWidget);
      await tester.pumpAndSettle();
      expect(find.text('Share'), findsNothing);
    });
  }

  for (final mode in modes) {
    testWidgets('the hold menu shares one surface — $mode', (tester) async {
      await tester.pumpWidget(
        app(
          mode,
          Scaffold(
            body: Center(
              child: NoteContextMenu(
                entries: [NoteMenuEntry(NexHoldAction.copy, () {})],
                child: const SizedBox(
                  width: 200,
                  height: 160,
                  child: Center(child: Text('note')),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.longPress(find.text('note'));
      await tester.pumpAndSettle();
      expect(find.text('Copy'), findsOneWidget);
      expectSurface(tester, mode, hold: true);
      final tint = find.byWidgetPredicate(
        (widget) => widget is ColoredBox && widget.color == nexHoldMenuScrim,
      );
      final backdrop = find.ancestor(
        of: tint,
        matching: find.byType(BackdropFilter),
      );
      expect(backdrop, findsOneWidget);
      // The actual card is painted above the blurred timeline. Its clip
      // keeps the area outside the rounded corners dim, too.
      final clip = find
          .ancestor(of: find.text('note'), matching: find.byType(ClipRRect))
          .first;
      final shape = tester
          .widget<ClipRRect>(clip)
          .clipper!
          .getClip(tester.getSize(clip));
      expect(shape.contains(shape.center), isTrue);
      expect(shape.contains(const Offset(1, 1)), isFalse);
      expect(
        find.ancestor(
          of: find.text('note'),
          matching: find.byType(BackdropFilter),
        ),
        findsNothing,
      );
      expect(
        tester.getRect(clip),
        tester.getRect(find.byType(NoteContextMenu)),
      );
      await dismiss(tester);
      expect(find.text('Copy'), findsNothing);
    });

    testWidgets('the link context menu shares one surface — $mode', (
      tester,
    ) async {
      String? chosen;
      await tester.pumpWidget(
        app(
          mode,
          Scaffold(
            body: Builder(
              builder: (context) => Center(
                child: TextButton(
                  onPressed: () => nexShowContextMenu<String>(
                    context: context,
                    position: const RelativeRect.fromLTRB(20, 80, 20, 400),
                    items: [
                      nexMenuItem(
                        value: 'open',
                        icon: Icons.open_in_new,
                        label: 'Open link',
                      ),
                    ],
                  ).then((value) => chosen = value),
                  child: const Text('link'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('link'));
      await tester.pumpAndSettle();
      expect(find.text('Open link'), findsOneWidget);
      expectSurface(tester, mode);
      // The scrim is behind the menu: a menu line still receives its tap.
      await tester.tap(find.text('Open link'));
      await tester.pumpAndSettle();
      expect(chosen, 'open');
      expect(find.text('Open link'), findsNothing);
    });

    testWidgets('the More actions menu shares one surface — $mode', (
      tester,
    ) async {
      await tester.pumpWidget(
        app(
          mode,
          Scaffold(
            body: Builder(
              builder: (context) => Center(
                child: TextButton(
                  onPressed: () => nexShowMenuAbove<String>(
                    context: context,
                    items: [
                      nexMenuItem(
                        value: 'share',
                        icon: Icons.ios_share,
                        label: 'Share',
                      ),
                    ],
                  ),
                  child: const Text('More'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('More'));
      await tester.pumpAndSettle();
      expect(find.text('Share'), findsOneWidget);
      expectSurface(tester, mode);
      await dismiss(tester);
      expect(find.text('Share'), findsNothing);
    });

    testWidgets('page overflow menus share one surface — $mode', (
      tester,
    ) async {
      String? chosen;
      await tester.pumpWidget(
        app(
          mode,
          Scaffold(
            appBar: AppBar(
              actions: [
                NexPopupMenuButton<String>(
                  tooltip: 'More actions',
                  itemBuilder: (context) => [
                    nexMenuItem(
                      value: 'edit',
                      icon: Icons.edit_outlined,
                      label: 'Edit',
                    ),
                  ],
                  onSelected: (value) => chosen = value,
                  child: const Padding(
                    padding: EdgeInsets.all(NexSpacing.sm),
                    child: Icon(Icons.more_vert),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.tap(find.byIcon(Icons.more_vert));
      await tester.pumpAndSettle();
      expect(find.text('Edit'), findsOneWidget);
      expectSurface(tester, mode);
      // The scrim is behind the menu: a menu line still receives its tap.
      await tester.tap(find.text('Edit'));
      await tester.pumpAndSettle();
      expect(chosen, 'edit');
      expect(find.text('Edit'), findsNothing);
    });
  }

  testWidgets('hold menu dims without blur in high contrast', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(highContrast: true),
          child: child!,
        ),
        theme: themeFor('light'),
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: Center(
            child: NoteContextMenu(
              entries: [NoteMenuEntry(NexHoldAction.copy, () {})],
              child: const SizedBox(
                width: 200,
                height: 120,
                child: Center(child: Text('note')),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.longPress(find.text('note'));
    await tester.pumpAndSettle();
    expect(find.text('Copy'), findsOneWidget);
    expect(hasScrim(tester, nexHoldMenuScrim), isTrue);
    expect(find.byType(BackdropFilter), findsNothing);
    await dismiss(tester);
    expect(find.text('Copy'), findsNothing);
  });

  testWidgets('hold menu preview respects directional cardInsets in RTL', (
    tester,
  ) async {
    const insets = EdgeInsetsDirectional.fromSTEB(24, 8, 12, 8);
    await tester.pumpWidget(
      MaterialApp(
        theme: themeFor('light'),
        locale: const Locale('fa'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: Center(
            child: NoteContextMenu(
              cardInsets: insets,
              cardRadius: NexRadius.lg,
              entries: [NoteMenuEntry(NexHoldAction.copy, () {})],
              child: const SizedBox(
                width: 240,
                height: 120,
                child: Center(child: Text('یادداشت')),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.longPress(find.text('یادداشت'));
    await tester.pumpAndSettle();
    final tint = find.byWidgetPredicate(
      (widget) => widget is ColoredBox && widget.color == nexHoldMenuScrim,
    );
    final backdrop = find.ancestor(
      of: tint,
      matching: find.byType(BackdropFilter),
    );
    expect(backdrop, findsOneWidget);
    final clip = find
        .ancestor(of: find.text('یادداشت'), matching: find.byType(ClipRRect))
        .first;
    final shape = tester
        .widget<ClipRRect>(clip)
        .clipper!
        .getClip(tester.getSize(clip));
    // In RTL, start=24 is on the right, end=12 is on the left.
    expect(shape.outerRect, const Rect.fromLTRB(12, 8, 216, 112));
    expect(
      tester.getRect(find.byType(NexMenuPanel)).right,
      tester.getRect(clip).right - 24,
    );
    await dismiss(tester);
  });

  testWidgets('hold menu hides scrim synchronously under reduced motion', (
    tester,
  ) async {
    await tester.pumpWidget(
      app(
        'light',
        Scaffold(
          body: Center(
            child: NoteContextMenu(
              entries: [NoteMenuEntry(NexHoldAction.copy, () {})],
              child: const SizedBox(
                width: 200,
                height: 120,
                child: Center(child: Text('note')),
              ),
            ),
          ),
        ),
        reduceMotion: true,
      ),
    );
    await tester.longPress(find.text('note'));
    await tester.pump();
    expect(find.text('Copy'), findsOneWidget);
    expect(hasScrim(tester, nexHoldMenuScrim), isTrue);
    await tester.tapAt(const Offset(4, 4));
    await tester.pump();
    expect(find.text('Copy'), findsNothing);
    expect(hasScrim(tester, nexHoldMenuScrim), isFalse);
  });
}
