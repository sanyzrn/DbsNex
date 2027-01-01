import 'package:flutter/foundation.dart'
    show debugDefaultTargetPlatformOverride;

import 'dart:async';
import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderSliver;
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_core/nex_core.dart';
import 'package:nex_ui/nex_ui.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

import 'package:nex_ai/cloud.dart';
import 'package:nex_client/widgets/nex_pull_refresh.dart';
import 'package:nex_client/app.dart';
import 'package:nex_client/l10n/app_localizations.dart';
import 'package:nex_client/platform/backup_policy.dart';
import 'package:nex_client/platform/nex_preferences.dart';
import 'package:nex_client/platform/nex_services.dart';
import 'package:nex_client/widgets/commit_receipt.dart';
import 'package:nex_client/screens/note_detail_sheet.dart';
import 'package:nex_client/screens/assistant_screen.dart';
import 'package:nex_client/screens/timeline_screen.dart';
import 'package:nex_client/screens/profile_screen.dart';
import 'package:nex_client/widgets/assistant_settings.dart';
import 'package:nex_client/widgets/empty_timeline.dart';
import 'package:nex_client/widgets/note_spotlight.dart';
import 'package:nex_client/widgets/note_grid_card.dart';
import 'package:nex_client/widgets/first_run_tour.dart';

import 'support/home_menu_flows.dart';
import 'support/in_process_db.dart';
import 'support/text_input.dart';

/// What the timeline promises after the rebuild: it never lies about being
/// empty, it confirms a capture landed, it finds things without leaving, and
/// its chrome lines up with its content on a wide window.
void main() {
  late Directory tmp;
  late NexServices services;
  late NexPreferences preferences;

  Future<NexServices> build(Directory dir, {Duration? delay}) async {
    final dbPath = p.join(dir.path, 'nex.sqlite');
    final mediaDir = p.join(dir.path, 'media');
    final backupDir = p.join(dir.path, 'backups');
    Directory(mediaDir).createSync(recursive: true);
    Directory(backupDir).createSync(recursive: true);
    return NexServices.forTest(
      worker: InProcessDb(dbPath: dbPath, deviceId: 'test', readDelay: delay),
      deviceId: 'test',
      preferences: await NexPreferences.load(),
      backupPolicy: BackupPolicy(await SharedPreferences.getInstance()),
      dbPath: dbPath,
      mediaDir: mediaDir,
      backupDir: backupDir,
    );
  }

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    tmp = Directory.systemTemp.createTempSync('nex_timeline_');
    services = await build(tmp);
    preferences = await NexPreferences.load();
    await preferences.setLocale('en');
    // Every one of these tests starts from an empty preference store, which
    // is exactly what a first-ever launch looks like — so without this they
    // would all open on the onboarding screen instead of the timeline.
    // Onboarding has its own test file.
    await preferences.completeOnboarding();
    await preferences.completeTour();
  });

  tearDown(() async {
    await services.dispose();
    if (tmp.existsSync()) tmp.deleteSync(recursive: true);
  });

  testWidgets(
    'two-finger pinch folds every date group and spreading opens them',
    (tester) async {
      await services.captureText('Pinch example');
      await preferences.setShowDamavand(true);
      await tester.pumpWidget(
        NexApp(services: services, preferences: preferences),
      );
      await tester.pumpAndSettle();
      expect(preferences.displayName, isNull);
      final l10n = AppLocalizations.of(
        tester.element(find.byType(TimelineScreen)),
      );
      final greetings = {
        l10n.homeHi,
        l10n.homeHey,
        l10n.homeMorning,
        l10n.homeEvening,
        l10n.homeNight,
      };
      expect(
        tester
            .widgetList<Text>(find.byType(Text))
            .any((t) => greetings.contains(t.data)),
        isTrue,
      );
      final list = tester.getRect(find.byType(CustomScrollView).first);
      Offset inRow(Finder finder) =>
          Offset(list.center.dx, tester.getCenter(finder).dy);
      final header = inRow(
        find
            .byWidgetPredicate(
              (widget) => widget is Text && greetings.contains(widget.data),
            )
            .first,
      );
      final point = inRow(find.text('Pinch example'));
      Future<void> pinchFrom(Offset left, Offset right, int pointer) async {
        final a = await tester.startGesture(left, pointer: pointer);
        final b = await tester.startGesture(right, pointer: pointer + 1);
        await a.moveBy((right - left) * .35);
        await b.moveBy((left - right) * .35);
        await a.up();
        await b.up();
        await tester.pumpAndSettle();
      }

      // Neither a pinch entirely in the header nor one straddling it and
      // the first note should fold. The latter still has one valid finger.
      await pinchFrom(
        header - const Offset(90, 0),
        header + const Offset(90, 0),
        5,
      );
      expect(preferences.collapsedTimelineGroups, isEmpty);
      await pinchFrom(
        header - const Offset(90, 0),
        point + const Offset(90, 0),
        7,
      );
      expect(preferences.collapsedTimelineGroups, isEmpty);
      final first = await tester.startGesture(
        point - const Offset(90, 0),
        pointer: 1,
      );
      final second = await tester.startGesture(
        point + const Offset(90, 0),
        pointer: 2,
      );
      await first.moveTo(point - const Offset(35, 0));
      await second.moveTo(point + const Offset(35, 0));
      await first.up();
      await second.up();
      // Folded with the same animation a heading's tap plays: the card is
      // still on its way out a moment later, not cut away on one frame.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      expect(find.text('Pinch example'), findsOneWidget);
      await tester.pumpAndSettle();
      expect(find.text('Pinch example'), findsNothing);
      expect(
        preferences.collapsedTimelineGroups,
        containsAll(['today', 'older', 'pinned']),
      );
      final heading = inRow(find.text('Today').first);
      final a = await tester.startGesture(
        heading - const Offset(35, 0),
        pointer: 3,
      );
      final b = await tester.startGesture(
        heading + const Offset(35, 0),
        pointer: 4,
      );
      await a.moveTo(heading - const Offset(95, 0));
      await b.moveTo(heading + const Offset(95, 0));
      await a.up();
      await b.up();
      await tester.pumpAndSettle();
      expect(preferences.collapsedTimelineGroups, isEmpty);
    },
  );

  testWidgets('a pinch at the top of the list is not a pull to refresh', (
    tester,
  ) async {
    // 2.1.7: spreading two fingers up and down at the top of the timeline
    // moved one of them down, which the list took for a pull, and a refresh
    // started under the pinch.
    // Classic Home again owns the pull when it has a model recap.
    await preferences.setShowDamavand(false);
    await preferences.setAiEnabled(true);
    await preferences.setAiProvider(
      const AiProviderConfig(provider: AiProvider.openai, apiKey: 'k'),
    );
    await services.captureText('Pinch at the top');
    await tester.pumpWidget(
      NexApp(services: services, preferences: preferences),
    );
    await tester.pumpAndSettle();
    final list = find.byType(CustomScrollView).first;
    final top = tester.getTopLeft(list) + const Offset(200, 160);

    Future<bool> refreshing() async {
      var seen = false;
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 50));
        seen |= find
            .byKey(const ValueKey('nex-pull-refreshing'))
            .evaluate()
            .isNotEmpty;
      }
      await tester.pumpAndSettle();
      return seen;
    }

    final upper = await tester.startGesture(top, pointer: 11);
    final lower = await tester.startGesture(
      top + const Offset(0, 60),
      pointer: 12,
    );
    for (var i = 1; i <= 10; i++) {
      await lower.moveTo(top + Offset(0, 60.0 + i * 25));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await lower.up();
    await upper.up();
    expect(await refreshing(), isFalse);

    expect(
      tester.widget<NexPullRefresh>(find.byType(NexPullRefresh)).enabled,
      isTrue,
    );
    // A one-finger pull across the same distance is a refresh.
    final pull = await tester.startGesture(top, pointer: 13);
    for (var i = 1; i <= 10; i++) {
      await pull.moveTo(top + Offset(0, i * 25.0));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await pull.up();
    expect(await refreshing(), isTrue);

    // The failed provider refresh raises its normal banner over the search
    // field. Let it complete its real lifecycle before tapping behind it.
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(seconds: 7));
    await tester.pump(const Duration(milliseconds: 450));
    await tester.pumpAndSettle();
    // Search owns its own gesture; it must not trigger the Home recap.
    await tester.tap(find.byType(TextField).hitTestable());
    await tester.pumpAndSettle();
    expect(
      tester.widget<NexPullRefresh>(find.byType(NexPullRefresh)).enabled,
      isFalse,
    );
  });

  testWidgets('a cold launch with notes never flashes the onboarding screen', (
    tester,
  ) async {
    await services.captureText('something already here');
    // Deliberately slow, so the "not loaded yet" state lasts long enough to
    // observe. `_all` was `const []` at field initialisation, which satisfies
    // "empty" — so every cold launch showed a user with a full library the
    // "capture in seconds" onboarding copy before their notes painted.
    final slow = await build(tmp, delay: const Duration(milliseconds: 300));
    addTearDown(slow.dispose);

    await tester.pumpWidget(NexApp(services: slow, preferences: preferences));
    await tester.pump();

    expect(find.byType(EmptyTimeline), findsNothing);
    expect(find.byType(NexCardSkeleton), findsWidgets);

    await tester.pumpAndSettle(const Duration(milliseconds: 400));
    expect(find.byType(NexCardSkeleton), findsNothing);
    expect(find.text('something already here'), findsOneWidget);
  });

  group('the first-run tour', () {
    testWidgets('runs once and never again', (tester) async {
      // The tour waits for a note to exist before it opens — it has nothing
      // to point at on an empty timeline, and opening there put two
      // tutorials back to back on a fresh install. This test is about the
      // once-and-never-again part, so it starts from the state where the
      // tour is actually due.
      await services.captureText('something to point at');

      // Undone deliberately: `setUp` marks it seen so every other test in
      // this file can tap things. This one is about the launch where it has
      // not been seen.
      SharedPreferences.setMockInitialValues({'onboarding.complete': true});
      final fresh = await NexPreferences.load();
      expect(fresh.tourComplete, isFalse);

      await tester.pumpWidget(NexApp(services: services, preferences: fresh));
      await tester.pumpAndSettle();
      if (!nexFirstRunTourEnabled) {
        // Switched off for now. Guarded rather than deleted: the rule below
        // is still the rule the moment the flag goes back, and a test
        // removed is a rule nobody is holding.
        expect(find.byType(FirstRunTour), findsNothing);
        return;
      }
      expect(find.byType(FirstRunTour), findsOneWidget);

      // Skipping counts. Someone who leaves on step one has decided.
      await tester.tap(find.text('Skip'));
      await tester.pumpAndSettle();
      expect(find.byType(FirstRunTour), findsNothing);
      expect(fresh.tourComplete, isTrue);

      // A relaunch on the same store does not bring it back.
      final again = await NexPreferences.load();
      await tester.pumpWidget(NexApp(services: services, preferences: again));
      await tester.pumpAndSettle();
      expect(find.byType(FirstRunTour), findsNothing);
    });

    testWidgets('an install that already has preferences never sees it', (
      tester,
    ) async {
      // The upgrade case: a store with keys in it but no onboarding flag is
      // someone who has been using the app, not a first launch.
      SharedPreferences.setMockInitialValues({'appearance.comfort': false});
      final upgraded = await NexPreferences.load();
      expect(upgraded.onboardingComplete, isTrue);
      expect(upgraded.tourComplete, isTrue);

      await tester.pumpWidget(
        NexApp(services: services, preferences: upgraded),
      );
      await tester.pumpAndSettle();
      expect(find.byType(FirstRunTour), findsNothing);
    });
  });

  testWidgets('a genuinely empty library still gets the onboarding screen', (
    tester,
  ) async {
    await tester.pumpWidget(
      NexApp(services: services, preferences: preferences),
    );
    await tester.pumpAndSettle();
    expect(find.byType(EmptyTimeline), findsOneWidget);
  });

  testWidgets('a captured note gets a receipt that clears itself', (
    tester,
  ) async {
    await services.captureText('older');
    await tester.pumpWidget(
      NexApp(services: services, preferences: preferences),
    );
    await tester.pumpAndSettle();

    final timeline = tester.state<TimelineScreenState>(
      find.byType(TimelineScreen),
    );

    final note = (await services.captureText('just written'))!;
    timeline.markLanded(note.id);
    await services.refreshTimeline();
    await tester.pump();

    final active = tester
        .widgetList<CommitReceipt>(find.byType(CommitReceipt))
        .where((r) => r.active);
    expect(active.length, 1, reason: 'exactly one note is the new one');

    // And it is a moment, not a mark: the id used to be set and never cleared,
    // so the last captured note stayed nudged for the life of the widget.
    await tester.pumpAndSettle();
    expect(timeline.landedId, isNull);
  });

  testWidgets('the profile screen saves name and bio', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: ProfileScreen(services: services, preferences: preferences),
      ),
    );
    await tester.pumpAndSettle();

    final fields = nexInputs();
    expect(fields, findsNWidgets(2));
    await enterNexText(tester, fields.first, 'Sany');
    await enterNexText(tester, fields.last, 'I write music and collect ideas.');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(preferences.displayName, 'Sany');
    expect(preferences.profileBio, 'I write music and collect ideas.');
  });

  test(
    'biometric-only lock also enables app lock, and disabling clears both',
    () async {
      await preferences.setAppLockBiometricOnly(true);
      expect(preferences.appLockEnabled, isTrue);
      expect(preferences.appLockBiometricOnly, isTrue);

      await preferences.setAppLockEnabled(false);
      expect(preferences.appLockEnabled, isFalse);
      expect(preferences.appLockBiometricOnly, isFalse);
    },
  );

  testWidgets('a note keeps its exact time in details, not on the card', (
    tester,
  ) async {
    await services.captureText('brand new');
    await services.refreshTimeline();
    await tester.pumpWidget(
      NexApp(services: services, preferences: preferences),
    );
    await tester.pumpAndSettle();

    expect(find.text('brand new'), findsOneWidget);
    expect(find.text('now'), findsNothing);
    await tester.tap(find.text('brand new'));
    await tester.pumpAndSettle();
    // At the top of the sheet: the day with its month in words, and the
    // minute. The seconds are in Details, for whoever needs them.
    expect(
      find.textContaining(
        RegExp(r'\d{1,2} [A-Za-z]+ \d{4} · \d{2}:\d{2}$'),
        findRichText: true,
      ),
      findsOneWidget,
    );
  });

  testWidgets('a toast stays above a dialog opened while it is still showing', (
    tester,
  ) async {
    // Reported symptom: the capsule toast sometimes rendered behind other
    // UI, e.g. behind the note-edit dialog. A SnackBar is scoped to the
    // nearest registered Scaffold, and the timeline's own Scaffold sits
    // *under* whatever the Navigator pushes on top of it next — so a dialog
    // opened while the toast was still up painted right over it.
    final note = (await services.captureText('gone in a moment'))!;
    await services.refreshTimeline();
    await tester.pumpWidget(
      NexApp(services: services, preferences: preferences),
    );
    await tester.pumpAndSettle();

    final timeline = tester.state<TimelineScreenState>(
      find.byType(TimelineScreen),
    );
    await timeline.deleteWithUndo(note);
    await tester.pump();
    expect(find.text('Undo'), findsOneWidget);

    unawaited(
      showDialog<void>(
        context: tester.element(find.byType(TimelineScreen)),
        builder: (ctx) => AlertDialog(
          title: const Text('something modal'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('close'),
            ),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Still there, still the thing that actually receives the tap — not the
    // dialog's barrier sitting on top of it.
    final undo = find.text('Undo');
    expect(undo, findsOneWidget);
    await tester.tap(undo);
    await tester.pumpAndSettle();

    expect(find.text('gone in a moment'), findsOneWidget);
  });

  testWidgets(
    'swipe-to-add-tag offers existing tags even when none are in use',
    (tester) async {
      // Reported symptom: delete every note (their tags survive, unused),
      // capture something new, then swipe it to add a tag — the picker said
      // "no tags" even though one plainly existed, because it was reading
      // filterTags (built from tag *usage counts*) instead of the tag list
      // itself. The detail sheet's own "Tag" button never had this bug, since
      // it always asked for every tag directly.
      await services.createTag('Idea');
      await services.captureText('a fresh note');
      await services.refreshTimeline();
      await tester.pumpWidget(
        NexApp(services: services, preferences: preferences),
      );
      await tester.pumpAndSettle();

      final card = tester.getRect(
        find
            .ancestor(
              of: find.text('a fresh note'),
              matching: find.byType(SwipeableNoteCard),
            )
            .first,
      );
      // The leading edge is bound to Add Tag by default (ADR-022 revised).
      await tester.dragFrom(
        Offset(card.left + 10, card.center.dy),
        Offset(card.width * 0.5, 0),
      );
      await tester.pumpAndSettle();
      // Lowercase 't': app_en.arb's own string, not the literal package/ui
      // tests use when they supply their own label directly.
      expect(find.text('Add tag'), findsOneWidget);
      await tester.tap(find.text('Add tag'));
      await tester.pumpAndSettle();

      expect(find.text('Idea'), findsOneWidget);
    },
  );

  testWidgets(
    'tapping a different card while one is swiped open only closes it',
    (tester) async {
      // Reported symptom: swipe a card open, tap a different one, and both
      // things happened on the same touch — the open card closed *and* the
      // tapped card's own detail sheet opened. The first tap while anything is
      // open now only resets it; opening a note takes a second, separate tap.
      await services.captureText('first note');
      await services.captureText('second note');
      await services.refreshTimeline();
      await tester.pumpWidget(
        NexApp(services: services, preferences: preferences),
      );
      await tester.pumpAndSettle();

      final firstCard = tester.getRect(
        find
            .ancestor(
              of: find.text('first note'),
              matching: find.byType(SwipeableNoteCard),
            )
            .first,
      );
      // Inside the trailing 20% of the card's own width, per the edge-zone
      // restriction — the only place a resting card opens from. Half the
      // card's width clears the "open" threshold (~0.25 of it) with room to
      // spare below the "commit and run the action" one (~0.62), whatever the
      // card's actual width turns out to be on this surface.
      await tester.dragFrom(
        Offset(firstCard.right - 10, firstCard.center.dy),
        Offset(-firstCard.width * 0.5, 0),
      );
      await tester.pumpAndSettle();
      expect(find.text('Delete'), findsOneWidget);

      await tester.tap(find.text('second note'));
      await tester.pumpAndSettle();

      expect(
        find.text('Delete'),
        findsNothing,
        reason: 'the open card is reset by the first tap',
      );
      expect(
        find.byType(NoteDetailSheet),
        findsNothing,
        reason: 'that same tap must not also open the tapped card',
      );

      // Nothing is open now, so the same tap behaves normally.
      await tester.tap(find.text('second note'));
      await tester.pumpAndSettle();
      expect(find.byType(NoteDetailSheet), findsOneWidget);
    },
  );

  testWidgets('pinning keeps up to five notes at the top', (tester) async {
    await services.captureText('older note');
    await services.captureText('newer note');
    await services.refreshTimeline();
    await tester.pumpWidget(
      NexApp(services: services, preferences: preferences),
    );
    await tester.pumpAndSettle();

    // Newest first, before anything is pinned.
    expect(
      tester.getCenter(find.text('newer note')).dy,
      lessThan(tester.getCenter(find.text('older note')).dy),
    );

    await tester.tap(find.text('older note'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('More actions'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pin'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('More actions'));
    await tester.pumpAndSettle();
    expect(find.text('Unpin'), findsOneWidget);
    Navigator.of(tester.element(find.text('Unpin'))).pop();
    await tester.pumpAndSettle();
    Navigator.of(tester.element(find.byType(NoteDetailSheet))).pop();
    await tester.pumpAndSettle();

    expect(
      find.descendant(
        of: find.byType(NoteCard),
        matching: find.byIcon(Icons.push_pin),
      ),
      findsNothing,
      reason: '2.6.10 hides only the badge, not the pinned state',
    );
    expect(
      tester.getCenter(find.text('older note')).dy,
      lessThan(tester.getCenter(find.text('newer note')).dy),
      reason: 'the pinned note leads even though it is the older one',
    );

    // The greeting now occupies a row even without a profile name.
    await tester.ensureVisible(find.text('newer note'));
    await tester.pumpAndSettle();
    // Pinning another note keeps the first one pinned as well.
    await tester.tap(find.text('newer note'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('More actions'));
    await tester.pumpAndSettle();
    expect(find.text('Pin').hitTestable(), findsOneWidget);
    await tester.tap(find.text('Pin'));
    await tester.pumpAndSettle();
    Navigator.of(tester.element(find.byType(NoteDetailSheet))).pop();
    await tester.pumpAndSettle();

    expect(
      find.descendant(
        of: find.byType(NoteCard),
        matching: find.byIcon(Icons.push_pin),
      ),
      findsNothing,
    );
    expect(
      tester.getCenter(find.text('newer note')).dy,
      lessThan(tester.getCenter(find.text('older note')).dy),
    );
  });

  testWidgets('a pinned note cannot be dragged, and nothing lands above it', (
    tester,
  ) async {
    await services.captureText('note A');
    await services.captureText('note B');
    await services.refreshTimeline();
    await tester.pumpWidget(
      NexApp(services: services, preferences: preferences),
    );
    await tester.pumpAndSettle();

    // Pin the older one, which moves it to the top.
    await tester.tap(find.text('note A'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('More actions'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pin'));
    await tester.pumpAndSettle();
    Navigator.of(tester.element(find.byType(NoteDetailSheet))).pop();
    await tester.pumpAndSettle();
    expect(
      tester.getCenter(find.text('note A')).dy,
      lessThan(tester.getCenter(find.text('note B')).dy),
    );

    // Holding the pinned card and dragging it down does nothing: it is held
    // in place, so it carries no reorder gesture at all.
    final pinned = await tester.startGesture(
      tester.getCenter(find.text('note A')),
    );
    await tester.pump(kLongPressTimeout + const Duration(milliseconds: 50));
    await pinned.moveBy(const Offset(0, 200));
    await tester.pump();
    await pinned.up();
    await tester.pumpAndSettle();
    expect(
      tester.getCenter(find.text('note A')).dy,
      lessThan(tester.getCenter(find.text('note B')).dy),
      reason: 'a pinned card must not be draggable',
    );

    // Dragging the other card up over it must not displace it either — the
    // pinned-first sort would only snap it back on the next read.
    final other = await tester.startGesture(
      tester.getCenter(find.text('note B')),
    );
    await tester.pump(kLongPressTimeout + const Duration(milliseconds: 50));
    await other.moveBy(const Offset(0, -200));
    await tester.pump();
    await other.up();
    await tester.pumpAndSettle();
    expect(
      tester.getCenter(find.text('note A')).dy,
      lessThan(tester.getCenter(find.text('note B')).dy),
      reason: 'nothing may land above the pinned note',
    );

    await services.refreshTimeline();
    await tester.pumpAndSettle();
    expect(
      tester.getCenter(find.text('note A')).dy,
      lessThan(tester.getCenter(find.text('note B')).dy),
      reason: 'and the order survives a fresh read',
    );
  });

  testWidgets('with a card swiped open, a tap only closes it', (tester) async {
    await services.captureText('note A');
    await services.captureText('note B');
    await services.refreshTimeline();
    await tester.pumpWidget(
      NexApp(services: services, preferences: preferences),
    );
    await tester.pumpAndSettle();

    // Opened the way the card actually opens: from inside the trailing edge
    // zone, far enough to pass the open threshold and not far enough to commit
    // the action. Dragging from the middle of the text does nothing at all,
    // which is how the first version of this test asserted against a card that
    // had never opened.
    final card = tester.getRect(
      find
          .ancestor(
            of: find.text('note A'),
            matching: find.byType(SwipeableNoteCard),
          )
          .first,
    );
    await tester.dragFrom(
      Offset(card.right - 10, card.center.dy),
      Offset(-card.width * 0.5, 0),
    );
    await tester.pumpAndSettle();
    // Proof it is open before anything is claimed about tapping past it.
    expect(find.text('Delete'), findsOneWidget);

    // The reported bug: this tap was meant to put the card away, and folded
    // the group as well. The first touch while something is open belongs to
    // closing it and to nothing else.
    await tester.tap(find.text('Today'));
    await tester.pumpAndSettle();

    expect(
      find.text('note A'),
      findsOneWidget,
      reason: 'the group folded on the tap that should only have closed a card',
    );
    expect(find.text('note B'), findsOneWidget);

    // And with nothing open, the heading is a fold control again.
    await tester.tap(find.text('Today'));
    await tester.pumpAndSettle();
    expect(find.text('note A'), findsNothing);
  });

  testWidgets('the timeline is grouped by date, and the groups fold', (
    tester,
  ) async {
    await services.captureText('note A');
    await services.captureText('note B');
    await services.refreshTimeline();
    await tester.pumpWidget(
      NexApp(services: services, preferences: preferences),
    );
    await tester.pumpAndSettle();

    // Both captured now, so both sit under one heading rather than in a flat
    // list with nothing saying when any of it happened.
    expect(find.text('Today'), findsOneWidget);
    expect(find.text('note A'), findsOneWidget);
    expect(find.text('note B'), findsOneWidget);

    // The whole heading row is the fold control, not a 16-pixel caret.
    await tester.tap(find.text('Today'));
    await tester.pumpAndSettle();

    expect(find.text('note A'), findsNothing);
    expect(find.text('note B'), findsNothing);
    // Folded, the heading says what it is hiding. Open, the list says it.
    expect(find.textContaining('2 notes'), findsOneWidget);

    await tester.tap(find.text('Today'));
    await tester.pumpAndSettle();
    expect(find.text('note A'), findsOneWidget);
  });

  testWidgets(
    'date headings mirror their visual gutter without moving the menu',
    (tester) async {
      await services.captureText('aligned note');
      await services.refreshTimeline();

      for (final (locale, label, direction) in [
        ('en', 'Today', TextDirection.ltr),
        ('fa', 'امروز', TextDirection.rtl),
      ]) {
        await preferences.setLocale(locale);
        await tester.pumpWidget(
          NexApp(services: services, preferences: preferences),
        );
        await tester.pumpAndSettle();

        final cardWidget = tester.getRect(find.byType(NoteCard));
        final card = Rect.fromLTRB(
          cardWidget.left + nexCardInsets.left,
          cardWidget.top + nexCardInsets.top,
          cardWidget.right - nexCardInsets.right,
          cardWidget.bottom - nexCardInsets.bottom,
        );
        final heading = tester.getRect(find.text(label));
        final menu = tester.getRect(
          find.byWidgetPredicate((widget) => widget is PopupMenuButton).first,
        );

        if (direction == TextDirection.ltr) {
          expect(heading.left, closeTo(card.left + NexSpacing.md, 0.5));
          expect(menu.right, closeTo(card.right, 0.5));
        } else {
          expect(heading.right, closeTo(card.right - NexSpacing.md, 0.5));
          expect(menu.left, closeTo(card.left, 0.5));
        }
      }
    },
  );

  testWidgets('folding a group animates instead of cutting to it', (
    tester,
  ) async {
    await services.captureText('note A');
    await services.refreshTimeline();
    await tester.pumpWidget(
      NexApp(services: services, preferences: preferences),
    );
    await tester.pumpAndSettle();

    final body = find.byKey(const ValueKey('group-body-today'));
    double extent() =>
        tester.renderObject<RenderSliver>(body).geometry!.paintExtent;
    final openHeight = extent();
    final card = tester.element(find.byType(NoteCard));
    final cardHeight = tester.getSize(find.byType(NoteCard)).height;
    expect(openHeight, greaterThan(0));

    await tester.tap(find.text('Today'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 32));
    expect(extent(), lessThan(openHeight));
    expect(extent(), greaterThan(0));
    expect(tester.element(find.byType(NoteCard)), same(card));
    expect(tester.getSize(find.byType(NoteCard)).height, cardHeight);

    // And only then does it actually go.
    await tester.pumpAndSettle();
    expect(find.text('note A'), findsNothing);
  });

  testWidgets('folding one group leaves the groups below it alone', (
    tester,
  ) async {
    await services.captureText('today note');
    final older = await services.captureText('yesterday note');
    // Capture stamps `now`, so the second group has to be made by hand.
    (services.worker as InProcessDb).backdate(
      older!.id,
      DateTime.now().subtract(const Duration(days: 1)),
    );
    await services.refreshTimeline();
    await tester.pumpWidget(
      NexApp(services: services, preferences: preferences),
    );
    await tester.pumpAndSettle();

    final below = find.byKey(const ValueKey('group-body-yesterday'));
    final resting = tester.renderObject<RenderSliver>(below);
    final restingHeight = resting.geometry!.scrollExtent;

    await tester.tap(find.text('Today'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 32));
    expect(tester.renderObject<RenderSliver>(below), same(resting));
    expect(resting.geometry!.scrollExtent, restingHeight);

    await tester.pumpAndSettle();
    expect(tester.renderObject<RenderSliver>(below), same(resting));
    expect(resting.geometry!.scrollExtent, restingHeight);
  });

  testWidgets('a folded group stays folded across a rebuild', (tester) async {
    await services.captureText('note A');
    await services.refreshTimeline();
    await tester.pumpWidget(
      NexApp(services: services, preferences: preferences),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Today'));
    await tester.pumpAndSettle();
    expect(find.text('note A'), findsNothing);

    // Folding is a statement about how someone wants the list to look.
    // Having it spring open on the next launch means saying it every day.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(
      NexApp(services: services, preferences: preferences),
    );
    await tester.pumpAndSettle();

    expect(find.text('note A'), findsNothing);
    expect(find.text('Today'), findsOneWidget);
  });

  testWidgets('search happens on the timeline, without pushing a route', (
    tester,
  ) async {
    for (var i = 0; i < 10; i++) {
      await services.captureText('filler $i');
    }
    await services.captureText('a note about rockets');
    await services.captureText('a note about bread');
    await services.refreshTimeline();
    await tester.pumpWidget(
      NexApp(services: services, preferences: preferences),
    );
    await tester.pumpAndSettle();

    // The field is the app bar's own since 2.8.0: beside the wordmark, above
    // the list rather than its first row. It used to begin scrolled out of
    // sight, then to scroll away with the notes; now it is where it is.
    final field = find.byType(TextField);
    expect(field, findsOneWidget);
    expect(
      find.descendant(of: find.byType(AppBar), matching: field),
      findsOneWidget,
    );
    final resting = tester.getRect(field).top;

    // However far the list has moved, the field has not.
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -600));
    await tester.pumpAndSettle();
    expect(tester.getRect(field).top, resting);

    // Tapping the field itself is the way in — the AppBar's own search icon
    // was removed once the field became permanently visible, since it
    // pointed at something already on screen.
    await tester.tap(field);
    await tester.pumpAndSettle();

    // Same route. Search used to be a full-screen push behind this icon, which
    // put half the tagline a transition away from the list it searches.
    expect(find.byType(TimelineScreen), findsOneWidget);
    expect(field, findsOneWidget);
    expect(
      tester.getRect(field).bottom,
      lessThanOrEqualTo(tester.getRect(find.byType(CustomScrollView)).top + 1),
      reason: 'the results run under the bar the field is in',
    );

    await enterNexText(tester, field, 'rockets');
    await tester.pumpAndSettle();
    expect(find.text('a note about rockets'), findsOneWidget);
    expect(find.text('a note about bread'), findsNothing);
  });

  testWidgets(
    'the hint itself enters search and opens the keyboard in one tap',
    (tester) async {
      await services.captureText('Generator');
      await services.refreshTimeline();
      await tester.pumpWidget(
        NexApp(services: services, preferences: preferences),
      );
      await tester.pumpAndSettle();

      final hint = find.text('Search notes…');
      expect(hint, findsOneWidget);
      await tester.tapAt(tester.getCenter(hint));
      await tester.pumpAndSettle();

      expect(find.byType(EditableText), findsOneWidget);
      expect(
        tester
            .widget<EditableText>(find.byType(EditableText))
            .focusNode
            .hasFocus,
        isTrue,
      );
      expect(find.byType(FloatingActionButton), findsNothing);
    },
  );

  testWidgets('a library too short to scroll simply shows the field', (
    tester,
  ) async {
    await services.captureText('the only note');
    await services.refreshTimeline();
    await tester.pumpWidget(
      NexApp(services: services, preferences: preferences),
    );
    await tester.pumpAndSettle();

    // With nothing to scroll there is nowhere to hide it, and that is the
    // honest outcome rather than a bug: with one note, search is right there.
    expect(find.byType(TextField), findsOneWidget);
  });

  testWidgets('coming back to the app re-reads the library', (tester) async {
    // Every capture path re-fires the timeline stream itself, so the list can
    // only be stale if something wrote a note while the screen was not
    // running. Resuming is exactly when that is true — and exactly when
    // nobody would think to pull.
    await services.captureText('before');
    await services.refreshTimeline();
    await tester.pumpWidget(
      NexApp(services: services, preferences: preferences),
    );
    await tester.pumpAndSettle();
    expect(find.text('before'), findsOneWidget);

    // Written without telling the screen — what the home-screen widget or a
    // share target does while the app is in the background.
    await services.captureText('arrived while you were away');
    await tester.pumpAndSettle();
    expect(find.text('arrived while you were away'), findsNothing);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();

    expect(find.text('arrived while you were away'), findsOneWidget);
  });

  testWidgets('the timeline without a model recap offers no pull', (
    tester,
  ) async {
    // A gesture that re-reads data which is already current does nothing. The
    // sponsor now retries on launch/resume with its own cooldown, and only
    // piggybacks on pull-to-refresh when a model recap already owns it.
    await services.captureText('a note');
    await services.refreshTimeline();
    await tester.pumpWidget(
      NexApp(services: services, preferences: preferences),
    );
    await tester.pumpAndSettle();

    expect(
      tester.widget<NexPullRefresh>(find.byType(NexPullRefresh)).enabled,
      isFalse,
    );
  });

  testWidgets('scrolling toward the bottom loads notes past the first 200', (
    tester,
  ) async {
    // Past 200 notes, refreshTimeline's window used to be a fixed 200 with
    // no way to ask for more — the rest were not off-screen, they had never
    // been fetched at all.
    for (var i = 0; i < 210; i++) {
      await services.captureText('note $i');
    }
    await services.refreshTimeline();
    await tester.pumpWidget(
      NexApp(services: services, preferences: preferences),
    );
    await tester.pumpAndSettle();

    final timeline = tester.state<TimelineScreenState>(
      find.byType(TimelineScreen),
    );
    expect(timeline.model.notes, hasLength(200));

    final list = find.byType(CustomScrollView);
    for (var i = 0; i < 20 && timeline.model.notes.length < 210; i++) {
      await tester.fling(list, const Offset(0, -3000), 3000);
      await tester.pumpAndSettle();
    }

    expect(timeline.model.notes, hasLength(210));
  });

  testWidgets(
    'a tag created elsewhere reaches the filter row without a restart',
    (tester) async {
      // The reported symptom: delete the tags, make a new one, and the filter row
      // kept showing the old set until the app was closed and reopened. The row
      // is fed by its own query, which only ever ran once — in initState.
      final note = (await services.captureText('a note'))!;
      await services.refreshTimeline();
      await tester.pumpWidget(
        NexApp(services: services, preferences: preferences),
      );
      await tester.pumpAndSettle();

      expect(find.text('Rockets'), findsNothing);

      // Created and attached the way the tag picker actually does it — a tag
      // with nothing tagged with it does not belong in the filter row at all
      // (see the "unused tags" test below), so this has to put it on a note to
      // stay a test of the staleness bug rather than of that.
      await services.addTag(noteId: note.id, name: 'Rockets');
      await services.refreshTimeline();
      await tester.pumpAndSettle();

      expect(
        find.text('Rockets'),
        findsWidgets,
        reason: 'the filter row has to notice, without a cold launch',
      );
    },
  );

  testWidgets('a tag nothing is tagged with does not clutter the filter row', (
    tester,
  ) async {
    // Reported symptom: a tag with no notes on it any more still took up a
    // pill at the top, and selecting it just filtered to nothing.
    final note = (await services.captureText('a note'))!;
    final tag = await services.addTag(noteId: note.id, name: 'Errands');
    await services.refreshTimeline();
    await tester.pumpWidget(
      NexApp(services: services, preferences: preferences),
    );
    await tester.pumpAndSettle();
    expect(find.text('Errands'), findsWidgets);

    await services.removeTag(noteId: note.id, tagId: tag.id);
    await services.refreshTimeline();
    await tester.pumpAndSettle();

    expect(
      find.text('Errands'),
      findsNothing,
      reason: 'nothing uses it any more, so it has nothing to filter to',
    );
  });

  testWidgets(
    'untagging a note down to zero notices without a manual refresh',
    (tester) async {
      // Reported symptom: untag a note's last tag from the detail sheet's
      // own remove button (not deleting the tag, not through the service
      // directly) and the pill stayed in the filter row. removeTag's caller
      // only reloaded the detail sheet's own note, never the timeline that
      // feeds the filter row — addTag's equivalent path already refreshed it.
      tester.view.physicalSize = const Size(800, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final note = (await services.captureText('a note'))!;
      await services.addTag(noteId: note.id, name: 'Errands');
      await services.refreshTimeline();
      await tester.pumpWidget(
        NexApp(services: services, preferences: preferences),
      );
      await tester.pumpAndSettle();
      expect(find.text('Errands'), findsWidgets);

      await tester.tap(find.text('a note'));
      await tester.pumpAndSettle();
      expect(find.byType(NoteDetailSheet), findsOneWidget);

      final chip = find.descendant(
        of: find.byType(NoteDetailSheet),
        matching: find.widgetWithText(NexChip, 'Errands'),
      );
      expect(chip, findsOneWidget);
      // The chip's own delete affordance — there's no avatar on an
      // uncoloured tag, so this is the only icon inside it.
      await tester.tap(find.descendant(of: chip, matching: find.byType(Icon)));
      await tester.pumpAndSettle();
      expect(
        find.byType(NoteDetailSheet),
        findsOneWidget,
        reason: 'removing a tag must not itself close the sheet',
      );

      Navigator.of(tester.element(find.byType(NoteDetailSheet))).pop();
      await tester.pumpAndSettle();

      expect(
        find.text('Errands'),
        findsNothing,
        reason: 'nothing uses it any more, and this needed no manual refresh',
      );
    },
  );

  testWidgets('the search header follows a theme change', (tester) async {
    await preferences.setShowDamavand(
      false,
    ); // Opaque bar in the classic layout.
    // The strip around the field used to keep the previous theme's colour.
    await services.captureText('a note');
    await services.refreshTimeline();
    await preferences.setThemeMode(ThemeMode.light);
    await tester.pumpWidget(
      NexApp(services: services, preferences: preferences),
    );
    await tester.pumpAndSettle();

    // Read the app bar that actually paints the strip, not a ColoredBox
    // further up the tree (such as the backdrop behind Home).
    final searchBar = find.ancestor(
      of: find.byType(TextField),
      matching: find.byType(AppBar),
    );
    final surface = find.descendant(
      of: searchBar,
      matching: find.ancestor(
        of: find.byType(NavigationToolbar),
        matching: find.byType(Material),
      ),
    );
    Color headerColor() => tester.widget<Material>(surface).color!;

    final light = headerColor();
    expect(light, nexSoftLightTheme().colorScheme.surface);

    await preferences.setThemeMode(ThemeMode.dark);
    await tester.pumpAndSettle();

    expect(
      headerColor(),
      nexSoftDarkTheme().colorScheme.surface,
      reason: 'the header repainted in the theme the rest of the app is in',
    );
    await preferences.setAppearanceMode(NexAppearanceMode.night);
    await tester.pumpAndSettle();
    expect(
      headerColor(),
      nexOledNightTheme().colorScheme.surface,
      reason: 'Night repaints the header even at equal brightness',
    );
  });

  testWidgets('the capture button hides while searching', (tester) async {
    await services.captureText('a note');
    await services.refreshTimeline();
    await tester.pumpWidget(
      NexApp(services: services, preferences: preferences),
    );
    await tester.pumpAndSettle();
    expect(find.byType(FloatingActionButton), findsOneWidget);

    await tester.tap(find.byType(TextField));
    await tester.pumpAndSettle();

    // Capture is a timeline action; showing it here read as part of search
    // itself rather than what it actually did — open an unrelated note.
    expect(find.byType(FloatingActionButton), findsNothing);
  });

  testWidgets('tapping a search result opens it, rather than closing search', (
    tester,
  ) async {
    // Reported symptom: the search field's own "tap anywhere outside closes
    // search" handling fires on pointer-down — before a tapped result card's
    // own onTap can resolve — so the card never got a chance to open. Search
    // silently closed back to the plain timeline instead.
    await services.captureText('a rare word: platypus');
    await services.captureText('something else entirely');
    await services.refreshTimeline();
    await tester.pumpWidget(
      NexApp(services: services, preferences: preferences),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byType(TextField));
    await tester.pumpAndSettle();
    await enterNexText(tester, nexInputs(), 'platypus');
    await tester.pumpAndSettle(const Duration(milliseconds: 200));

    expect(find.text('a rare word: platypus'), findsOneWidget);
    // Not a plain tester.tap(): on a real device, `onTapOutside` (which fires
    // on pointer-*down*, well before the finger lifts) has time to run a
    // whole frame — removing the result card via _exitSearch's setState —
    // before pointer-*up* resolves the tap. A bare tap() sends both with no
    // pump in between, so it never actually exercised the race.
    final gesture = await tester.startGesture(
      tester.getCenter(find.text('a rare word: platypus')),
    );
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();

    expect(find.byType(NoteDetailSheet), findsOneWidget);
  });

  testWidgets('typing, a touch on a result only closes the keyboard; the '
      'next opens it, and the keyboard stays down after', (tester) async {
    await services.captureText('a rare word: platypus');
    await services.refreshTimeline();
    await tester.pumpWidget(
      NexApp(services: services, preferences: preferences),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byType(TextField));
    await tester.pumpAndSettle();
    await enterNexText(tester, nexInputs(), 'platypus');
    await tester.pumpAndSettle(const Duration(milliseconds: 200));
    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.focusNode!.hasFocus, isTrue);

    // The keyboard is up: the touch only puts it away. Intermediate
    // inset changes must not recreate the results sliver or its cards.
    addTearDown(tester.view.reset);
    final list = find.byType(CustomScrollView).first;
    final original = tester.widget(list);
    for (final height in [100.0, 200.0, 300.0]) {
      tester.view.viewInsets = FakeViewPadding(bottom: height);
      await tester.pump();
      expect(tester.widget(list), same(original));
    }
    await tester.pumpAndSettle();
    await tester.tap(find.text('a rare word: platypus'), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(find.byType(NoteDetailSheet), findsNothing);
    expect(field.focusNode!.hasFocus, isFalse);
    expect(
      find.text('a rare word: platypus'),
      findsOneWidget,
      reason: 'still searching',
    );

    // The keyboard is down: the result opens.
    tester.view.viewInsets = FakeViewPadding.zero;
    await tester.pumpAndSettle();
    await tester.tap(find.text('a rare word: platypus'));
    await tester.pumpAndSettle();
    expect(find.byType(NoteDetailSheet), findsOneWidget);

    // Closed again, the field does not take the keyboard back.
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(field.focusNode!.hasFocus, isFalse);
  });

  testWidgets('a wide window has the rail, not the dock, and the empty state '
      'fits beside it', (tester) async {
    // A desktop platform: phones and tablets keep the dock at any width.
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    try {
      // docs/27-desktop.md: from 1000 wide the left rail carries capture and the
      // places, so there is no floating button for the empty state to clear.
      tester.view.physicalSize = const Size(1100, 726);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        NexApp(services: services, preferences: preferences),
      );
      await tester.pumpAndSettle();

      expect(find.byType(FloatingActionButton), findsNothing);
      expect(find.text('Capture'), findsOneWidget);
      expect(find.text('Recurring'), findsOneWidget);
      expect(find.text('Library'), findsOneWidget);
      final line = tester.getRect(find.text('There is no Save button.'));
      expect(line.bottom, lessThanOrEqualTo(726));
      expect(
        line.left,
        greaterThan(232),
        reason: 'beside the rail, not under it',
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  testWidgets('the empty state clears the capture button on a desktop window', (
    tester,
  ) async {
    // Seen on Windows. The empty state sits in a SliverFillRemaining under the
    // search field and the filter row, and it was taller than what those left
    // it — so it overflowed and its last line, "There is no Save button.",
    // came to rest directly behind the button it is talking about.
    //
    // Measured against the real widget tree on purpose: a bare Scaffold gives
    // the empty state the whole viewport, which is exactly the condition the
    // bug does not occur in.
    //
    // 900 wide: a desktop-sized window that is still under the breakpoint
    // (1000) where the rail replaces the dock — see the next test.
    tester.view.physicalSize = const Size(900, 726);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      NexApp(services: services, preferences: preferences),
    );
    await tester.pumpAndSettle();

    final line = tester.getRect(find.text('There is no Save button.'));
    final fab = tester.getRect(find.byType(FloatingActionButton));

    expect(
      line.bottom,
      lessThanOrEqualTo(fab.top),
      reason: 'the copy must end above the button, not behind it',
    );

    // The AI paragraph sits below that line now. It is the one genuinely at
    // risk of running past the viewport on a short window, but that is a
    // reason for it to scroll — which SingleChildScrollView already does,
    // inside the space this Padding protects — not a reason to fail here.
    expect(
      find.text(
        'It can also read what you capture — voice becomes text, photos '
        'give up their words, tags get suggested. A provider in Settings '
        'adds summaries and search.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('filter backing appears only after the row is pinned', (
    tester,
  ) async {
    for (var i = 0; i < 14; i++) {
      await services.captureText('Scroll note $i');
    }
    await services.refreshTimeline();
    await tester.pumpWidget(
      NexApp(services: services, preferences: preferences),
    );
    await tester.pumpAndSettle();
    final backing = find.byKey(const ValueKey('filter-header-background'));
    Color color() =>
        ((tester.widget<DecoratedBox>(backing).decoration as BoxDecoration)
                    .gradient!
                as LinearGradient)
            .colors
            .first;
    expect(color(), Colors.transparent);
    final list = find.byType(CustomScrollView).first;
    await tester.drag(list, const Offset(0, -550));
    await tester.pumpAndSettle();
    expect(color(), isNot(Colors.transparent));
    await tester.drag(list, const Offset(0, 650));
    await tester.pumpAndSettle();
    expect(color(), Colors.transparent);
  });

  testWidgets('the filter row and the cards share one edge on a wide window', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(960, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    // A tag, so there is a row: with none, the filter button sits beside the
    // search field and the row is not drawn.
    final note = (await services.captureText('a note'))!;
    await services.addTag(noteId: note.id, name: 'Work');
    await services.refreshTimeline();
    await tester.pumpWidget(
      NexApp(services: services, preferences: preferences),
    );
    await tester.pumpAndSettle();

    // The filter row used to be a sibling *above* the 760px column, so on a
    // wide window the pills started at the window edge and the cards did not.
    // It starts where the cards start.
    final row = tester.getRect(find.byType(TagFilterRow));
    final card = tester.getRect(find.byType(NoteCard));
    expect(row.left, greaterThan(0));
    expect(row.width, lessThanOrEqualTo(760));
    final gutter = nexCardInsetsFor(tester.element(find.byType(NoteCard))).left;
    expect(row.left, closeTo(card.left + gutter, 1));
    expect(row.right, closeTo(card.right - gutter, 1));
  });

  testWidgets('with no tags the filter button sits inside the search field', (
    tester,
  ) async {
    await services.captureText('a note');
    await services.refreshTimeline();
    await tester.pumpWidget(
      NexApp(services: services, preferences: preferences),
    );
    await tester.pumpAndSettle();

    // A row holding only "All" narrowed nothing and cost a band of the
    // screen. The filters are still one tap away, at the field's own end.
    expect(find.byType(TagFilterRow), findsNothing);
    final filters = find.byKey(const ValueKey('home-filter-in-field'));
    expect(filters, findsOneWidget);
    expect(
      find.descendant(of: find.byType(AppBar), matching: filters),
      findsOneWidget,
    );
    expect(find.byTooltip('Filters'), findsOneWidget);
    await tester.tap(filters);
    await tester.pumpAndSettle();
    expect(find.text('a note'), findsWidgets);
  });

  testWidgets('tag row only filters; the console switches layout', (
    tester,
  ) async {
    final note = (await services.captureText('a tagged note'))!;
    await services.addTag(noteId: note.id, name: 'work');
    await services.refreshTimeline();
    await tester.pumpWidget(
      NexApp(services: services, preferences: preferences),
    );
    await tester.pumpAndSettle();

    final row = find.byType(TagFilterRow);
    expect(row, findsOneWidget);
    // The filter is the row's, not the field's.
    expect(find.byKey(const ValueKey('home-filter-in-field')), findsNothing);
    expect(
      find.descendant(of: row, matching: find.bySemanticsLabel('Filters')),
      findsOneWidget,
    );

    expect(find.byKey(const ValueKey('home-view-toggle')), findsNothing);
    expect(preferences.timelineGrid, isFalse);
    expect(find.byType(NexNoteGridCard), findsNothing);
    await openFullHomeLayout(tester);
    await tester.ensureVisible(find.byKey(const ValueKey('layout-view-grid')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('layout-view-grid')));
    await tester.pumpAndSettle();
    expect(preferences.timelineGrid, isTrue);
    expect(find.byType(NexNoteGridCard), findsOneWidget);
    await tester.ensureVisible(find.byKey(const ValueKey('layout-view-list')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('layout-view-list')));
    await tester.pumpAndSettle();
    expect(preferences.timelineGrid, isFalse);
    expect(find.byType(NoteCard), findsOneWidget);
  });

  testWidgets('the AI day summary never appears without a usable provider', (
    tester,
  ) async {
    await services.captureText('a note from today');

    // The recap has no icon of its own any more — it is a paragraph, not a
    // card with a sparkle on it — so what stands in for it here is its key.
    // That is also the more honest marker: it was the sparkle that was being
    // looked for before, and a sparkle is a glyph anything could start using.
    final recap = find.byKey(const ValueKey('timeline-recap'));

    // AI off entirely — the default.
    await tester.pumpWidget(
      NexApp(services: services, preferences: preferences),
    );
    await tester.pumpAndSettle();
    expect(recap, findsNothing);

    // AI on, but no provider configured — still nothing to show, and
    // nothing tries to reach a network the app has no address for.
    await preferences.setAiEnabled(true);
    await tester.pumpWidget(
      NexApp(services: services, preferences: preferences),
    );
    await tester.pumpAndSettle();
    expect(recap, findsNothing);
  });

  group('a tapped reminder', () {
    testWidgets('points at the note it was about, then stops', (tester) async {
      await services.captureText('call the plumber');
      await services.captureText('and something else');

      await tester.pumpWidget(
        NexApp(services: services, preferences: preferences),
      );
      await tester.pumpAndSettle();

      final target = (await services.worker.timeline()).firstWhere(
        (note) => note.content == 'call the plumber',
      );

      // What the notification handler does. Before this it did nothing at
      // all: the callback existed and nothing was ever assigned to it, so a
      // tapped reminder opened the app onto the same list as always and left
      // the reader to find the note themselves.
      services.reminders.onOpenNote!(target.id);
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }

      final marked = tester
          .widgetList<NoteSpotlight>(find.byType(NoteSpotlight))
          .where((widget) => widget.active);
      expect(marked, hasLength(1));

      // And it is a moment, not a mark: nothing is left highlighted once the
      // pulses are over, or the next reminder would arrive on a timeline that
      // is already pointing somewhere. (The bell on the card is the lasting
      // mark, 2.3.0 — stopped here so the pulses can be waited out.)
      expect(services.ringing.value, contains(target.id));
      services.ringing.value = const {};
      await tester.pumpAndSettle(const Duration(seconds: 4));
      expect(
        tester
            .widgetList<NoteSpotlight>(find.byType(NoteSpotlight))
            .where((widget) => widget.active),
        isEmpty,
      );
    });
  });

  group('a reminder that has already rung', () {
    setUp(() {
      // Library measures the storage figure by walking directories — real
      // async I/O, which never resolves inside flutter_test's fake-async
      // zone, so its skeleton shimmers for the whole test and nothing ever
      // settles. These two tests only need Library as *somewhere else*, so
      // they ask the platform for the reduced motion it already offers.
      TestWidgetsFlutterBinding.ensureInitialized()
          .platformDispatcher
          .accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(
        disableAnimations: true,
      );
      addTearDown(
        TestWidgetsFlutterBinding.ensureInitialized()
            .platformDispatcher
            .clearAccessibilityFeaturesTestValue,
      );
    });

    testWidgets('shows once more, then gives the slot back', (tester) async {
      await services.captureText('call the plumber');
      final note = (await services.worker.timeline()).single;
      // Already past. The notification for this went out an hour ago.
      await services.setDueAt(
        note.id,
        DateTime.now().toUtc().subtract(const Duration(hours: 1)),
      );

      await tester.pumpWidget(
        NexApp(services: services, preferences: preferences),
      );
      await tester.pumpAndSettle();

      // One last showing: the reader gets to see what it was for.
      expect(find.byIcon(Icons.notifications_active_outlined), findsOneWidget);

      // Leaving the timeline and coming back is what counts as having seen
      // it. Library is the nearest screen with a route of its own.
      await tester.tap(find.byIcon(Icons.inventory_2_outlined));
      await tester.pumpAndSettle();
      await tester.pageBack();
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.notifications_active_outlined), findsNothing);
    });

    testWidgets('putting the app away counts as leaving', (tester) async {
      await services.captureText('call the plumber');
      final note = (await services.worker.timeline()).single;
      await services.setDueAt(
        note.id,
        DateTime.now().toUtc().subtract(const Duration(hours: 1)),
      );

      await tester.pumpWidget(
        NexApp(services: services, preferences: preferences),
      );
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.notifications_active_outlined), findsOneWidget);

      // How a spent reminder is actually met: the notification arrives, the
      // app is opened to read the note, and the app is put away again. No
      // route is ever pushed, so `didPushNext` never fires — and the chip
      // used to stay on the card until the reminder was deleted by hand.
      // The whole cycle, in order. Flutter asserts on each transition, and
      // between `resumed` and `paused` there are two more states in both
      // directions — `inactive` on the way out and `hidden` either side of
      // the bottom. Shortcutting any of them throws, which is fair: no device
      // makes those jumps either.
      for (final state in [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      await tester.pumpAndSettle();
      for (final state in [
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.notifications_active_outlined), findsNothing);
    });

    testWidgets('a repeating reminder is never spent', (tester) async {
      await services.captureText('call the plumber');
      final note = (await services.worker.timeline()).single;
      // The normal state of a repeat that has already fired: its stored time
      // is when the series started, so by the one-off rule it looks lapsed.
      await services.setDueAt(
        note.id,
        DateTime.now().toUtc().subtract(const Duration(days: 3)),
        repeat: NoteRepeat.daily,
      );

      await tester.pumpWidget(
        NexApp(services: services, preferences: preferences),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.inventory_2_outlined));
      await tester.pumpAndSettle();
      await tester.pageBack();
      await tester.pumpAndSettle();

      // The repeat survives leaving the timeline. Card status labels are
      // temporarily hidden; its full schedule remains in the tooltip.
      expect(find.byIcon(Icons.repeat_rounded), findsOneWidget);
      expect(find.textContaining('Daily ·'), findsNothing);
      final l10n = AppLocalizations.of(
        tester.element(find.byType(TimelineScreen)),
      );
      expect(
        find.byTooltip(RegExp('^${RegExp.escape(l10n.remindRepeatDaily)} · ')),
        findsOneWidget,
      );
    });

    testWidgets('a reminder still ahead keeps its chip', (tester) async {
      await services.captureText('call the plumber');
      final note = (await services.worker.timeline()).single;
      await services.setDueAt(
        note.id,
        DateTime.now().toUtc().add(const Duration(hours: 3)),
      );

      await tester.pumpWidget(
        NexApp(services: services, preferences: preferences),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.inventory_2_outlined));
      await tester.pumpAndSettle();
      await tester.pageBack();
      await tester.pumpAndSettle();

      // Nothing about it has been delivered yet, so there is nothing to have
      // seen. This is the half the chip was added for.
      expect(find.byIcon(Icons.notifications_active_outlined), findsOneWidget);
    });
  });

  group('the home layout control', () {
    testWidgets('turns the four things above the notes off', (tester) async {
      // Tagged, so the row has something to show — see the filter row's
      // tests for the untagged case.
      final note = (await services.captureText('a note'))!;
      await services.addTag(noteId: note.id, name: 'Work');
      await tester.pumpWidget(
        NexApp(services: services, preferences: preferences),
      );
      await tester.pumpAndSettle();

      // The tag row is the one of the four that is unmistakable in a test:
      // "All" is its own chip and nothing else on the screen says it.
      expect(find.text('All'), findsOneWidget);

      await openFullHomeLayout(tester);
      await tester.ensureVisible(find.byKey(const ValueKey('layout-tags')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('layout-tags')));
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(20, 20));
      await tester.pumpAndSettle();

      expect(find.text('All'), findsNothing);
      expect(find.text('a note'), findsOneWidget);
    });

    testWidgets('hiding the search box brings its icon back', (tester) async {
      await services.captureText('a note');
      await tester.pumpWidget(
        NexApp(services: services, preferences: preferences),
      );
      await tester.pumpAndSettle();

      // Removed from the app bar when the field became permanent, because it
      // pointed at something already on screen. With the field off it is the
      // only way to search at all.
      expect(find.byTooltip('Search'), findsNothing);

      await openFullHomeLayout(tester);
      await tester.ensureVisible(find.byKey(const ValueKey('layout-search')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('layout-search')));
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(20, 20));
      await tester.pumpAndSettle();

      expect(find.byType(TextField), findsNothing);
      expect(find.byTooltip('Search'), findsOneWidget);

      await tester.tap(find.byTooltip('Search'));
      await tester.pumpAndSettle();
      expect(find.byType(TextField), findsOneWidget);
    });
  });

  group('a date heading', () {
    testWidgets('can delete its whole run, after asking', (tester) async {
      await services.captureText('first');
      await services.captureText('second');
      await tester.pumpWidget(
        NexApp(services: services, preferences: preferences),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Group actions').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete this group'));
      await tester.pumpAndSettle();

      // Asked, not undone: a heading's menu takes a whole day away in one
      // tap, and an undo banner is not a safety net for that much.
      expect(find.text('first'), findsOneWidget);
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();

      expect(find.text('first'), findsNothing);
      expect(find.text('second'), findsNothing);
      expect((await services.worker.timeline()), isEmpty);
    });

    testWidgets('the menu does not fold the group on the way past', (
      tester,
    ) async {
      await services.captureText('first');
      await tester.pumpWidget(
        NexApp(services: services, preferences: preferences),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Group actions').first);
      await tester.pumpAndSettle();
      // Dismiss without choosing anything.
      await tester.tapAt(const Offset(20, 20));
      await tester.pumpAndSettle();

      expect(find.text('first'), findsOneWidget);
    });
  });

  group('the assistant settings', () {
    testWidgets('are one screen, opened from two places', (tester) async {
      // The Settings row and the chat's own panel render the same body, so
      // there is one place where a control can be added or renamed. Before
      // this the chat had no way to reach them at all.
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: AssistantScreen(preferences: preferences),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(AssistantSettingsBody), findsOneWidget);
      expect(find.text('Personalization'), findsOneWidget);
      final scrollable = find
          .descendant(
            of: find.byType(AssistantSettingsBody),
            matching: find.byType(Scrollable),
          )
          .first;
      await tester.scrollUntilVisible(
        find.text('Response style'),
        150,
        scrollable: scrollable,
      );
      await tester.tap(find.text('Response style'));
      await tester.pumpAndSettle();
      expect(find.text('Romantic'), findsOneWidget);
      await tester.tap(find.text('Romantic'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Access'),
        150,
        scrollable: scrollable,
      );
      expect(find.text('Access'), findsOneWidget);
    });
  });
}
