import 'package:nex_client/screens/timeline_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/platform/db_worker.dart';
import 'package:nex_client/platform/nex_services.dart';
import 'package:nex_data/nex_data.dart';

import 'support/nex_harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late NexTestHarness h;
  late NexServices s;
  setUp(() async {
    h = await NexTestHarness.create();
    s = h.services;
  });
  tearDown(() => h.dispose());

  Future<HomeFolder> create(String id, List<String> ids) async {
    expect(
      await s.changeFolder(
        FolderChange(
          FolderAction.create,
          HomeFolder(id, 'Project $id'),
          selection: s.homeFolders.selection(ids),
        ),
      ),
      isNotNull,
    );
    return s.homeFolders.find(id)!;
  }

  testWidgets('live filters include members once across layouts and locales', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await h.preferences.setShowSearchField(false);
    await h.preferences.setShowTagRow(false);
    final note = (await s.captureText('inside'))!;
    await s.setDueAt(note.id, DateTime.now().add(const Duration(days: 1)));
    await create('a', [note.id]);
    await s.captureText('outside');
    await tester.pumpWidget(h.app());
    await tester.pumpAndSettle();
    final model = tester
        .state<TimelineScreenState>(find.byType(TimelineScreen))
        .model;
    Future<void> tap(String key) async {
      await tester.tap(find.byKey(ValueKey('home-content-$key')));
      await tester.pumpAndSettle();
    }

    for (final locale in ['fa', 'en']) {
      await h.preferences.setLocale(locale);
      for (final grid in [true, false]) {
        await h.preferences.setTimelineGrid(grid);
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('home-filter-in-bar')));
        await tester.pumpAndSettle();
        await tap('folders');
        expect(model.homeNotes, isEmpty);
        expect(find.byKey(const ValueKey('folder-a')), findsOneWidget);
        await tap('text');
        expect(model.homeNotes, hasLength(2));
        expect(find.byKey(const ValueKey('folder-a')), findsNothing);
        await tap('reminder');
        expect(model.notes, hasLength(2));
        await tap('text');
        expect(model.notes.single.id, note.id);
        await tap('reminder');
        expect(model.filtering, isFalse);
        expect(model.homeNotes, hasLength(1));
        await tap('folders');
        await tap('all');
        expect(model.filtering, isFalse);
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
      }
    }
  });
}
