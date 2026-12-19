import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/l10n/app_localizations.dart';
import 'package:nex_client/platform/nex_services.dart';
import 'package:nex_client/screens/timeline_screen.dart';

import 'support/nex_harness.dart';

void main() {
  testWidgets('list deletion paints transient dust and Undo clears it', (
    tester,
  ) async {
    final h = await NexTestHarness.create(
      preferences: {'appearance.timeline_grid': false},
    );
    addTearDown(h.dispose);
    final note = (await h.services.captureText('Delete me'))!;
    await h.services.captureText('Keep me');
    await tester.pumpWidget(h.app());
    await tester.pumpAndSettle();
    final timeline = tester.state<TimelineScreenState>(
      find.byType(TimelineScreen),
    );
    final removed = find.text('Delete me');
    final dust = find.byKey(const ValueKey('timeline-delete-dust'));
    expect(removed, findsOneWidget);
    expect(dust, findsNothing);
    await timeline.deleteWithUndo(note);
    await tester.pump();
    expect(dust, findsOneWidget);
    expect(
      find.ancestor(
        of: removed,
        matching: find.byWidgetPredicate(
          (widget) => widget is Opacity && widget.opacity == 0,
        ),
      ),
      findsOneWidget,
    );
    await tester.pump(const Duration(milliseconds: 220));
    expect(dust, findsOneWidget);
    final undo = AppLocalizations.of(timeline.context).undo;
    await tester.tap(find.text(undo));
    await tester.pump();
    expect(dust, findsNothing);
    await tester.pumpAndSettle();
    expect(removed, findsOneWidget);
    expect(find.text('Keep me'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
