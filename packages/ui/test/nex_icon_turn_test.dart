import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_ui/nex_ui.dart';

Widget _app(IconData icon, {bool reduceMotion = false}) => MaterialApp(
  home: MediaQuery(
    data: MediaQueryData(disableAnimations: reduceMotion),
    child: Center(child: NexIconTurn(icon: icon)),
  ),
);

void main() {
  testWidgets('list to grid keeps the original icon turn', (tester) async {
    await tester.pumpWidget(_app(Icons.view_agenda_outlined));
    await tester.pumpWidget(_app(Icons.grid_view_rounded));
    await tester.pump(const Duration(milliseconds: 75));
    final incoming = find.byIcon(Icons.grid_view_rounded);
    expect(find.byIcon(Icons.view_agenda_outlined), findsOneWidget);
    for (final kind in [RotationTransition, ScaleTransition, FadeTransition]) {
      expect(
        find.ancestor(of: incoming, matching: find.byType(kind)),
        findsWidgets,
      );
    }
    final rotation = tester.widget<RotationTransition>(
      find
          .ancestor(of: incoming, matching: find.byType(RotationTransition))
          .first,
    );
    expect(rotation.turns.value, isNot(1.0));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.view_agenda_outlined), findsNothing);
    expect(incoming, findsOneWidget);
  });

  testWidgets('reduced motion swaps icons immediately', (tester) async {
    await tester.pumpWidget(
      _app(Icons.view_agenda_outlined, reduceMotion: true),
    );
    await tester.pumpWidget(_app(Icons.grid_view_rounded, reduceMotion: true));
    expect(find.byIcon(Icons.view_agenda_outlined), findsNothing);
    expect(find.byIcon(Icons.grid_view_rounded), findsOneWidget);
    expect(find.byType(AnimatedSwitcher), findsNothing);
  });
}
