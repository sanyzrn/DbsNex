import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/platform/hold_menu.dart';
import 'package:nex_client/widgets/note_context_menu.dart';
import 'package:nex_ui/nex_ui.dart';

import 'package:nex_client/l10n/app_localizations.dart';

/// The two item menus — a card's hold menu and the detail sheet's More
/// Actions menu — separate themselves from the page with the same quiet
/// scrim and the same lifted surface.
void main() {
  Widget app(Widget home) => MaterialApp(
    locale: const Locale('en'),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: home,
  );

  bool hasScrim(WidgetTester tester) => tester
      .widgetList<ModalBarrier>(find.byType(ModalBarrier))
      .any((barrier) => barrier.color == nexMenuScrim);

  bool hasMenuSurface(WidgetTester tester) => tester
      .widgetList<Material>(find.byType(Material))
      .any((material) => material.elevation == nexMenuElevation);

  testWidgets('a card hold menu opens over a scrim on a lifted surface', (
    tester,
  ) async {
    await tester.pumpWidget(
      app(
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
    expect(hasScrim(tester), isTrue);
    expect(hasMenuSurface(tester), isTrue);

    // The scrim is a barrier, not decoration: a tap outside closes the menu.
    await tester.tapAt(const Offset(4, 4));
    await tester.pumpAndSettle();
    expect(find.text('Copy'), findsNothing);
  });

  testWidgets('the More Actions menu opens over the same scrim', (
    tester,
  ) async {
    await tester.pumpWidget(
      app(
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
                    nexMenuItem(
                      value: 'delete',
                      icon: Icons.delete_outline,
                      label: 'Delete',
                      destructive: true,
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
    expect(hasScrim(tester), isTrue);
    expect(hasMenuSurface(tester), isTrue);

    await tester.tapAt(const Offset(4, 4));
    await tester.pumpAndSettle();
    expect(find.text('Share'), findsNothing);
  });
}
