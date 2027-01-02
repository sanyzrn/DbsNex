import 'package:flutter/services.dart';
import 'package:nex_client/widgets/nex_dialog.dart' show NexNoteDepthSurface;
import 'package:nex_client/screens/timeline_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/platform/hold_menu.dart';
import 'package:nex_client/platform/nex_services.dart';
import 'package:nex_client/platform/nex_preferences.dart';
import 'package:nex_client/platform/timeline_shelves.dart';
import 'package:nex_client/widgets/home_folder_actions.dart';
import 'package:nex_client/widgets/note_grid_card.dart';
import 'package:nex_core/nex_core.dart';
import 'package:nex_data/nex_data.dart';
import 'package:nex_ui/nex_ui.dart';

import 'support/nex_harness.dart';
import 'support/text_input.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late NexTestHarness h;
  late NexServices services;
  late Note member;
  final tile = find.byKey(const ValueKey('folder-a'));
  final panel = find.byKey(const ValueKey('folder-panel'));
  Future<void> start(
    WidgetTester t, {
    String by = 'time',
    bool expand = false,
    bool mixed = false,
  }) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    h = await NexTestHarness.create(
      preferences: {'appearance.timeline_arrange': by},
    );
    addTearDown(h.dispose);
    services = h.services;
    await h.preferences.setLocale('en');
    await h.preferences.setShowDamavand(false);
    await h.preferences.setShowDaySummary(false);
    await h.preferences.setTimelineGrid(false);
    await h.preferences.setCardDensity(
      expand ? NexCardDensity.standard : NexCardDensity.readable,
    );
    await h.preferences.setHoldMenuActions([
      NexHoldAction.expand,
      NexHoldAction.folder,
      NexHoldAction.delete,
    ]);
    member = (await services.captureText(
      expand
          ? List.filled(15, 'Long text for full display').join('\n')
          : 'Inside project',
    ))!;
    final keys = [member.id];
    if (mixed) {
      keys.add(
        (await services.captureChecklist([
          const ChecklistItem(text: 'Review', done: false),
        ]))!.id,
      );
    }
    await services.changeFolder(
      FolderChange(
        FolderAction.create,
        HomeFolder('a', 'Project', byType: mixed),
        selection: services.homeFolders.selection(keys),
      ),
    );
    await services.captureText('Outside project');
    await t.pumpWidget(h.app());
    await t.pumpAndSettle();
  }

  Future<void> tap(WidgetTester t, Finder f) async {
    await t.ensureVisible(f);
    await t.tap(f);
    await t.pumpAndSettle();
  }

  testWidgets('folder names limit new input and preserve a legacy name', (
    t,
  ) async {
    await start(t);
    final field = find.byKey(const ValueKey('folder-name'));
    final save = find.byKey(const ValueKey('folder-save'));
    final legacy = 'a' * 50;
    final editing = askHomeFolderName(t.element(tile), initial: legacy);
    await t.pumpAndSettle();
    expect(t.widget<TextField>(field).controller!.text, legacy);
    await enterNexText(t, field, '${legacy}b');
    await t.pump();
    expect(t.widget<FilledButton>(save).onPressed, isNull);
    await tap(t, find.text('Cancel'));
    expect(field, findsNothing);
    expect(await editing, isNull);
    final creating = askHomeFolderName(t.element(tile));
    await t.pumpAndSettle();
    await enterNexText(t, field, legacy);
    await t.pumpAndSettle();
    expect(t.widget<TextField>(field).controller!.text, 'a' * 32);
    await tap(t, save);
    expect(field, findsNothing);
    expect(await creating, 'a' * 32);
    await t.pumpWidget(const SizedBox());
  });

  for (final grid in [true, false]) {
    testWidgets(
      'folder remembers viewed card and clears picks on blank space grid=$grid',
      (t) async {
        await start(t, mixed: true);
        await h.preferences.setTimelineGrid(grid);
        await t.pumpAndSettle();
        await tap(t, tile);
        await tap(
          t,
          find.descendant(of: panel, matching: find.byKey(ValueKey(member.id))),
        );
        await t.binding.handlePopRoute();
        await t.pumpAndSettle();
        expect(
          find.byKey(ValueKey('last-viewed-highlight-${member.id}')),
          findsOneWidget,
        );
        await tap(t, find.byKey(ValueKey('note-pick-${member.id}')));
        expect(find.text('1 of 2'), findsOneWidget);
        await t.tapAt(t.getRect(panel).bottomCenter - const Offset(0, 5));
        await t.pumpAndSettle();
        expect(find.text('1 of 2'), findsNothing);
        expect(panel, findsOneWidget);
        await t.pumpWidget(const SizedBox());
      },
    );
  }

  testWidgets('short notes keep their adaptive row beside a folder', (t) async {
    await start(t, expand: true);
    await h.preferences.setTimelineGrid(true);
    await t.pumpAndSettle();
    final note = find.byType(NexNoteGridCard);
    expect(t.getSize(note).height, 152);
    expect(t.getSize(tile).height, 152);
    t.view.physicalSize = const Size(320, 844);
    t.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    await h.preferences.setCardDensity(NexCardDensity.compact);
    await t.pumpAndSettle();
    expect(t.getSize(tile).width, greaterThan(130));
    expect(t.getSize(tile), t.getSize(note));
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('folder grid follows Home row sizing when density changes', (
    t,
  ) async {
    await start(t);
    await h.preferences.setCardDensity(NexCardDensity.standard);
    await h.preferences.setTimelineGrid(true);
    await t.pumpAndSettle();
    final homeHeight = t.getSize(find.byType(NexNoteGridCard)).height;
    expect(homeHeight, 152);
    await tap(t, tile);
    final card = find.descendant(
      of: panel,
      matching: find.byType(NexNoteGridCard),
    );
    expect(t.getSize(card).height, homeHeight);
    await h.preferences.setCardDensity(NexCardDensity.readable);
    await t.pumpAndSettle();
    expect(t.getSize(card).height, 248);
    await h.preferences.setCardDensity(NexCardDensity.standard);
    await t.pumpAndSettle();
    expect(t.getSize(card).height, homeHeight);
    await t.pumpWidget(const SizedBox());
  });

  Future<void> selectMember(WidgetTester t) async {
    await start(t);
    await h.preferences.setCardDensity(NexCardDensity.standard);
    await h.preferences.setHoldMenuActions([
      NexHoldAction.select,
      NexHoldAction.folder,
      NexHoldAction.delete,
    ]);
    await t.pumpAndSettle();
    await tap(t, tile);
    await t.longPress(
      find.descendant(of: panel, matching: find.byType(NoteCard)),
    );
    await t.pumpAndSettle();
    await tap(t, find.text('Select'));
    expect(find.text('1 of 1'), findsOneWidget);
  }

  Future<void> choose(WidgetTester t, String label) async {
    await tap(
      t,
      find.descendant(of: panel, matching: find.byTooltip('More actions')),
    );
    await tap(t, find.text(label));
  }

  testWidgets(
    'folder copy keeps selection on failure and exits after writing text',
    (t) async {
      await selectMember(t);
      final messenger = t.binding.defaultBinaryMessenger;
      var fail = true;
      String? copied;
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') {
          if (fail) throw PlatformException(code: 'clipboard');
          copied = (call.arguments as Map)['text'] as String;
        }
        return null;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
      );
      await choose(t, 'Copy');
      expect(copied, isNull);
      expect(find.text('1 of 1'), findsOneWidget);
      fail = false;
      await choose(t, 'Copy');
      expect(copied, 'Inside project');
      expect(find.text('1 of 1'), findsNothing);
      await t.pumpWidget(const SizedBox());
    },
  );

  testWidgets('folder share distinguishes dismissal from handoff', (t) async {
    await selectMember(t);
    const channel = MethodChannel('dev.fluttercommunity.plus/share');
    final messenger = t.binding.defaultBinaryMessenger;
    var result = '';
    String? shared;
    messenger.setMockMethodCallHandler(channel, (call) async {
      shared = (call.arguments as Map)['text'] as String;
      return result;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    // Linux has no platform share button. Exercise the same selection handler.
    Future<void> share() async {
      final menu = find.descendant(
        of: panel,
        matching: find.byType(NexPopupMenuButton<String>),
      );
      t.widget<NexPopupMenuButton<String>>(menu).onSelected!('share');
      await t.pumpAndSettle();
    }

    await share();
    expect(shared, 'Inside project');
    expect(find.text('1 of 1'), findsOneWidget);
    result = 'target';
    await share();
    expect(find.text('1 of 1'), findsNothing);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('folder tag selection ends only after applying a tag', (t) async {
    await selectMember(t);
    final outside = (await services.timeline()).firstWhere(
      (n) => n.id != member.id,
    );
    await services.addTag(noteId: outside.id, name: 'work');
    await choose(t, 'Add tag');
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(find.text('1 of 1'), findsOneWidget);
    await choose(t, 'Add tag');
    await tap(t, find.text('Work').last);
    await tap(t, find.text('Add').last);
    expect(
      (await h.db.getById(member.id))!.tags.single.name.toLowerCase(),
      'work',
    );
    expect(find.text('1 of 1'), findsNothing);
    await t.pumpWidget(const SizedBox());
  });

  for (final by in [NexTimelineArrangement.type, NexTimelineArrangement.tag]) {
    testWidgets('Grouping by ${by.name} shows original notes', (t) async {
      await start(t, by: by.name);
      expect(tile, findsNothing);
      expect(find.text('Inside project'), findsOneWidget);
      expect(find.text('Outside project'), findsOneWidget);
      await t.pumpWidget(const SizedBox());
    });
  }
  testWidgets('editing a member moves the folder above newer loose notes', (
    t,
  ) async {
    await start(t);
    final outside = find.text('Outside project');
    expect(t.getTopLeft(tile).dy, greaterThan(t.getTopLeft(outside).dy));
    await services.updateNote(member.id, 'Updated project');
    await services.refreshTimeline();
    await t.pumpAndSettle();
    expect(t.getTopLeft(tile).dy, lessThan(t.getTopLeft(outside).dy));
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('members hide pin actions but the folder can still be pinned', (
    t,
  ) async {
    await start(t);
    await h.preferences.setCardDensity(NexCardDensity.standard);
    await h.preferences.setSwipeAction(
      isLeading: true,
      action: SwipeAction.pin,
    );
    await h.preferences.setHoldMenuActions([
      NexHoldAction.pin,
      NexHoldAction.folder,
      NexHoldAction.delete,
    ]);
    await t.pumpAndSettle();
    await tap(t, tile);
    final card = find.descendant(of: panel, matching: find.byType(NoteCard));
    await t.longPress(card);
    await t.pumpAndSettle();
    expect(find.text('Pin'), findsNothing);
    expect(find.text('Remove from folder'), findsOneWidget);
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    final memberSwipe = t.widget<SwipeableNoteCard>(
      find.descendant(of: panel, matching: find.byType(SwipeableNoteCard)),
    );
    for (final leading in [true, false]) {
      expect(
        memberSwipe.resolveAction(isLeading: leading)?.action,
        isNot(NexSwipeAction.pin),
      );
    }
    await tap(t, card);
    await tap(t, find.byTooltip('More actions').last);
    expect(find.text('Pin'), findsNothing);
    expect(find.text('Remove from folder'), findsOneWidget);
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    await choose(t, 'Pin');
    expect(services.homeFolders.find('a')!.pinned, isTrue);
    expect((await h.db.getById(member.id))!.pinnedAt, isNull);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('Expand in a folder resizes the member card', (t) async {
    await start(t, expand: true);
    await tap(t, tile);
    final card = find.descendant(of: panel, matching: find.byType(NoteCard));
    final before = t.getSize(card);
    await t.longPress(card);
    await t.pumpAndSettle();
    await tap(t, find.text('Show in full'));
    expect(t.widget<NoteCard>(card).expanded, isTrue);
    expect(t.getSize(card).height, greaterThan(before.height));
    await t.pumpWidget(const SizedBox());
  });
  testWidgets('Readable members can return to time order after losing a type', (
    t,
  ) async {
    await start(t, mixed: true);
    await tap(t, tile);
    final f = services.homeFolders.find('a')!;
    await services.changeFolder(
      FolderChange(
        FolderAction.remove,
        f,
        selection: {f.visible.firstWhere((id) => id != member.id): 'a'},
      ),
    );
    await t.pumpAndSettle();
    await tap(
      t,
      find.descendant(of: panel, matching: find.byIcon(Icons.more_horiz)),
    );
    await tap(t, find.text('Sort by time'));
    expect(services.homeFolders.find('a')!.byType, isFalse);
    expect(
      find.descendant(of: panel, matching: find.byType(NexNoteGridCard)),
      findsOneWidget,
    );
    await t.pumpWidget(const SizedBox());
  });
  testWidgets(
    'Folder hold menu and mixed delete cancel preserve both selections',
    (t) async {
      await start(t);
      await t.longPress(tile);
      await t.pumpAndSettle();
      expect(find.text('Rename'), findsOneWidget);
      await tap(t, find.text('Select'));
      final outside = (await services.timeline()).firstWhere(
        (n) => n.id != member.id,
      );
      await tap(t, find.byKey(ValueKey('pick-shield-${outside.id}')));
      expect(find.text('2 selected'), findsOneWidget);
      await tap(
        t,
        find.descendant(
          of: find.byKey(const ValueKey('selection-bar')),
          matching: find.byTooltip('Delete'),
        ),
      );
      await tap(t, find.text('Keep folder contents'));
      await tap(t, find.text('Cancel'));
      expect(find.text('2 selected'), findsOneWidget);
      expect(services.homeFolders.owner[member.id], 'a');
      expect(await h.db.deletedNotes(), isEmpty);
      await t.pumpWidget(const SizedBox());
    },
  );
  testWidgets(
    'Nested details double Home dimming and keep normal folder dimming',
    (t) async {
      await start(t);
      await tap(t, tile);
      final homeShade = find.byKey(const ValueKey('nested-folder-home-scrim'));
      expect(homeShade, findsNothing);
      final card = find.descendant(
        of: panel,
        matching: find.byType(NexNoteGridCard),
      );
      await tap(t, card);
      final shade = find.byKey(const ValueKey('note-local-scrim'));
      expect(homeShade, findsOneWidget);
      final base = t.widget<ColoredBox>(shade).color.a;
      final extra = t.widget<ColoredBox>(homeShade).color.a;
      expect(base, closeTo(0.45, 0.004));
      expect(base + (1 - base) * extra, closeTo(0.9, 0.004));
      expect(
        find.ancestor(of: homeShade, matching: find.byType(TimelineScreen)),
        findsOneWidget,
      );
      expect(shade, findsOneWidget);
      expect(
        find.ancestor(of: shade, matching: find.byType(NexNoteDepthSurface)),
        findsOneWidget,
      );
      expect(
        find.ancestor(of: shade, matching: find.byType(TimelineScreen)),
        findsNothing,
      );
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(homeShade, findsNothing);
      expect(shade, findsNothing);
      expect(panel, findsOneWidget);
      await tap(t, card);
      expect(homeShade, findsOneWidget);
      await services.changeFolder(
        FolderChange(FolderAction.dissolve, services.homeFolders.find('a')!),
      );
      await t.pumpAndSettle();
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(homeShade, findsNothing);
      expect(shade, findsNothing);
      expect(panel, findsNothing);
      expect(find.text('Inside project'), findsOneWidget);
      await t.pumpWidget(const SizedBox());
    },
  );
  testWidgets('Find a destination and undo a move', (t) async {
    await start(t);
    for (var i = 1; i <= 7; i++) {
      await services.changeFolder(
        FolderChange(FolderAction.create, HomeFolder('b$i', 'Folder $i')),
      );
    }
    await t.pumpAndSettle();
    final move = chooseHomeFolder(
      t.element(find.byType(TimelineScreen).first),
      services,
      [member.id],
    );
    await t.pumpAndSettle();
    await enterNexText(t, nexInputs(hintText: 'Find a folder'), 'Folder 3');
    await t.pumpAndSettle();
    await tap(t, find.byKey(const ValueKey('pick-folder-b3')));
    expect(await move, isTrue);
    expect(services.homeFolders.owner[member.id], 'b3');
    await tap(t, find.text('Undo'));
    expect(services.homeFolders.owner[member.id], 'a');
    await t.pumpWidget(const SizedBox());
  });
}
