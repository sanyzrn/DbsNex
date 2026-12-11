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

  const modes = ['light', 'dark', 'minimal', 'glass'];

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
      await tester.pumpAndSettle();
      expect(
        tester.widget<MenuAnchor>(find.byType(MenuAnchor)).animated,
        !reduced,
      );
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
      final mask = find.ancestor(of: backdrop, matching: find.byType(ClipPath));
      final card = tester.getRect(find.byType(NoteContextMenu));
      final overlayOrigin = tester.getTopLeft(mask);
      final path = tester
          .widget<ClipPath>(mask)
          .clipper!
          .getClip(tester.getSize(mask));
      expect(path.contains(card.center - overlayOrigin), isFalse);
      // The area right beside the card and outside its rounded corner is
      // shaded and blurred, not a clear rectangle around the card.
      expect(
        path.contains(card.centerLeft - overlayOrigin - const Offset(2, 0)),
        isTrue,
      );
      expect(
        path.contains(card.topLeft - overlayOrigin + const Offset(1, 1)),
        isTrue,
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

  testWidgets('hold menu cutout respects directional cardInsets in RTL', (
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
    final mask = find.ancestor(of: backdrop, matching: find.byType(ClipPath));
    final box = tester.getRect(find.byType(NoteContextMenu));
    final overlayOrigin = tester.getTopLeft(mask);
    final path = tester
        .widget<ClipPath>(mask)
        .clipper!
        .getClip(tester.getSize(mask));
    // In RTL, start=24 is on the right, end=12 is on the left.
    expect(path.contains(box.center - overlayOrigin), isFalse);
    expect(
      path.contains(box.centerRight - overlayOrigin - const Offset(20, 0)),
      isTrue,
    );
    expect(
      path.contains(box.centerLeft - overlayOrigin + const Offset(16, 0)),
      isFalse,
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
