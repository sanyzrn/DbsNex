import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:nex_client/app.dart';
import 'package:nex_client/platform/editor_drafts.dart';
import 'package:nex_client/platform/nex_preferences.dart';
import 'package:nex_client/platform/nex_services.dart';
import 'package:nex_client/widgets/capture_sheet.dart';

import 'support/nex_harness.dart';
import 'support/text_input.dart';

final _field = find.descendant(
  of: find.byType(CaptureSheet),
  matching: nexInputs(),
);

/// Its Send — the + button behind it is called Capture too.
final _send = find.descendant(
  of: find.byType(CaptureSheet),
  matching: find.byTooltip('Capture'),
);

void main() {
  late NexTestHarness harness;
  late NexServices services;
  late NexPreferences preferences;

  setUp(() async {
    harness = await NexTestHarness.create(
      name: 'nex_capture_',
      onboarded: false,
    );
    services = harness.services;
    preferences = harness.preferences;
    preferences = await NexPreferences.load();
    await preferences.setLocale('en');
    await preferences.completeOnboarding();
    await preferences.completeTour();
  });

  tearDown(() => harness.dispose());

  Future<void> openComposer(WidgetTester tester) async {
    await tester.pumpWidget(
      NexApp(services: services, preferences: preferences),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.add));
    await tester.pumpAndSettle();
  }

  Future<void> waitForLinkRetirement(WidgetTester tester) async {
    // Journal files use real I/O, while the widget and database fixtures
    // settle in the test zone. Advance both until the draft is retired.
    for (var frame = 0; frame < 100; frame++) {
      if (preferences.editorDrafts!.read('link-new') == null) break;
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 5)),
      );
      await tester.pump();
    }
    await tester.pumpAndSettle();
  }

  for (final exit in ['Back', 'swipe', 'teardown']) {
    for (final withReminder in [false, true]) {
      testWidgets('Link settlement on $exit (reminder=$withReminder)', (
        tester,
      ) async {
        const url = 'https://example.com/entry';
        final due = DateTime.now().toUtc().add(const Duration(days: 2));
        preferences.editorDrafts = EditorDrafts(harness.root.path);
        await preferences.setOnlineLinkPreviews(false);
        await openComposer(tester);
        if (withReminder) {
          await enterNexText(tester, _field, 'A caption');
          await tester.pumpAndSettle();
          final provisional = (await services.timeline(limit: 5)).single;
          await services.setDueAt(provisional.id, due);
        }
        await tester.tap(find.byTooltip('Link'));
        await tester.pumpAndSettle();
        await enterNexText(tester, _field, 'A caption $url');
        await tester.pumpAndSettle();

        switch (exit) {
          case 'Back':
            await tester.binding.handlePopRoute();
          case 'swipe':
            await tester.drag(
              find.byKey(const ValueKey('nex-sheet-handle')),
              const Offset(0, 400),
            );
          case 'teardown':
            await tester.pumpWidget(const SizedBox.shrink());
        }
        await waitForLinkRetirement(tester);
        final notes = await services.timeline(limit: 5);
        expect(find.byType(CaptureSheet), findsNothing);
        expect(notes.single.linkUrl, url);
        expect(notes.single.caption, 'A caption');
        expect(notes.single.dueAt, withReminder ? due : null);
        expect(preferences.editorDrafts!.read('link-new'), isNull);
      });
    }
  }

  testWidgets('a recovered Link checkpoint retires the same reminder draft', (
    tester,
  ) async {
    const request = 'interrupted-capture';
    const url = 'https://example.com/checkpoint';
    final due = DateTime.now().toUtc().add(const Duration(days: 2));
    final draft = (await services.captureDraft(request, 'Previous caption'))!;
    await services.setDueAt(draft.id, due);
    preferences.editorDrafts = EditorDrafts(harness.root.path)
      ..write('link-new', {
        'text': 'Recovered caption $url',
        'sourceDraft': request,
        'request': 'link-checkpoint',
      });
    final made = (await services.captureLinkRequest(
      'link-link-checkpoint',
      url,
      caption: 'Recovered caption',
    )).note!;

    await openComposer(tester);
    expect(nexInputController(tester, _field).text, 'Recovered caption $url');
    await tester.tap(_send);
    await tester.pump();
    await waitForLinkRetirement(tester);
    final updated = (await services.timeline(limit: 5)).single;
    expect((updated.id, updated.dueAt), (made.id, due));
    expect(preferences.editorDrafts!.read('link-new'), isNull);
  });

  testWidgets('teardown of a duplicate keeps the draft without prompting', (
    tester,
  ) async {
    const url = 'https://example.com/existing';
    final original = (await services.captureLink(url))!;
    preferences.editorDrafts = EditorDrafts(harness.root.path);
    await openComposer(tester);
    await tester.tap(find.byTooltip('Link'));
    await tester.pumpAndSettle();
    await enterNexText(tester, _field, 'New caption $url');
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect((await services.timeline(limit: 5)).single.id, original.id);
    expect(
      preferences.editorDrafts!.read('link-new')?['text'],
      'New caption $url',
    );
  });
}
