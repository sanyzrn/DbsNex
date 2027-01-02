import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/l10n/app_localizations.dart';
import 'package:nex_client/platform/nex_services.dart';
import 'package:nex_client/platform/update_service.dart';
import 'package:nex_client/screens/home_layout_menu.dart';
import 'package:nex_client/screens/home_layout_sheet.dart';
import 'package:nex_client/screens/library_screen.dart';
import 'package:nex_client/screens/modules_screen.dart';
import 'package:nex_client/screens/profile/profile_header.dart';
import 'package:nex_client/screens/profile_screen.dart';
import 'package:nex_client/screens/scheduled_screen.dart';
import 'package:nex_client/screens/settings_sheet.dart';
import 'package:nex_client/screens/timeline_screen.dart';
import 'package:nex_client/screens/tools_screen.dart';
import 'package:nex_client/widgets/capture_sheet.dart';
import 'package:nex_client/widgets/commitments_sheet.dart';
import 'package:nex_client/widgets/planner/plan_hub.dart';
import 'package:nex_core/nex_core.dart';
import 'package:nex_ui/nex_ui.dart';

import 'support/home_menu_flows.dart';
import 'support/nex_harness.dart';
import 'support/planner_navigation.dart';
import 'support/text_input.dart';

class _BadgeUpdates extends UpdateService {
  _BadgeUpdates({required super.preferences});

  bool _available = false;

  @override
  bool get hasUpdate => _available;

  @override
  Future<void> maybeCheck({bool force = false}) async {}

  void setAvailable(bool value) {
    _available = value;
    notifyListeners();
  }
}

void main() {
  for (final language in ['en', 'fa']) {
    testWidgets('lifted menu is centered when space allows in $language', (
      tester,
    ) async {
      const anchor = ValueKey('centered-menu-anchor');
      await tester.pumpWidget(
        MaterialApp(
          home: Directionality(
            textDirection: language == 'fa'
                ? TextDirection.rtl
                : TextDirection.ltr,
            child: Scaffold(
              body: Center(
                child: Builder(
                  builder: (context) => IconButton(
                    key: anchor,
                    icon: const Icon(Icons.person),
                    onPressed: () => nexShowMenuAbove<int>(
                      context: context,
                      liftedAnchor: const Icon(Icons.person),
                      items: [
                        const PopupMenuItem(value: 1, child: Text('Settings')),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.byKey(anchor));
      await tester.pumpAndSettle();
      expect(
        tester.getCenter(find.byType(NexMenuPanel)).dx,
        closeTo(tester.getCenter(find.byKey(anchor)).dx, 0.1),
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('compact profile menu and Back in $language', (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          FakeAccessibilityFeatures(disableAnimations: language == 'fa');
      addTearDown(tester.view.reset);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      final harness = await pumpNexApp(tester);
      await harness.preferences.setLocale(language);
      await harness.preferences.setTimelineGrid(false);
      await harness.services.captureText('Primary note');
      await harness.services.refreshTimeline();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final l = AppLocalizations.of(
        tester.element(find.byType(TimelineScreen)),
      );
      final dock = find.byType(NexNavigationDock);
      Finder shortcut(String label) =>
          find.descendant(of: dock, matching: find.byTooltip(label));
      final dockLabels = [
        l.homeProfileMenu,
        l.libraryTitle,
        l.capture,
        l.planTitle,
        l.modulesTitle,
      ];
      for (final label in dockLabels.where((label) => label != l.capture)) {
        expect(
          find.descendant(of: dock, matching: find.text(label)),
          findsNothing,
        );
        expect(shortcut(label), findsOneWidget);
        expect(
          tester.getSize(shortcut(label)).width,
          greaterThanOrEqualTo(nexMinTapTarget),
        );
      }
      for (var i = 1; i < dockLabels.length; i++) {
        final x = tester.getCenter(shortcut(dockLabels[i])).dx;
        final previous = tester.getCenter(shortcut(dockLabels[i - 1])).dx;
        expect(
          x,
          language == 'fa' ? lessThan(previous) : greaterThan(previous),
        );
      }
      expect(
        find.descendant(
          of: shortcut(l.planTitle),
          matching: find.byIcon(Icons.calendar_month_outlined),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byType(NexAppBar),
          matching: find.byType(ProfileAvatar),
        ),
        findsNothing,
      );
      expect(
        find.descendant(of: dock, matching: find.byType(ProfileAvatar)),
        findsOneWidget,
      );
      final profileAnchor = tester.getRect(homeProfileMenu(tester));
      final avatar = find.descendant(
        of: dock,
        matching: find.byType(ProfileAvatar),
      );
      await tester.tap(homeProfileMenu(tester));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 80));
      final backdrop = find.byType(NexHoldMenuBackdrop);
      expect(
        tester.widget<NexHoldMenuBackdrop>(backdrop).strength,
        language == 'fa'
            ? equals(1.0)
            : closeTo(NexMotion.curve.transform(80 / 220), 0.02),
      );
      await tester.pumpAndSettle();
      final foreground = find.byKey(const ValueKey('profile-menu-foreground'));
      expect(foreground, findsOneWidget);
      expect(tester.getCenter(foreground), tester.getCenter(avatar));
      expect(
        find.descendant(of: backdrop, matching: find.byType(BackdropFilter)),
        findsOneWidget,
      );
      expect(
        find.ancestor(of: foreground, matching: find.byType(BackdropFilter)),
        findsNothing,
      );

      final actions = find.byType(PopupMenuItem<HomeMenuAction>);
      expect(actions, findsNWidgets(3));
      expect(
        tester.widget<PopupMenuItem<HomeMenuAction>>(actions.first).padding,
        const EdgeInsets.symmetric(horizontal: NexSpacing.md),
      );
      expect(
        tester.getSize(find.byType(NexMenuPanel)).width,
        inInclusiveRange(144, 200),
      );
      final menuRect = tester.getRect(find.byType(NexMenuPanel));
      expect(
        menuRect.left,
        closeTo(
          (profileAnchor.center.dx - menuRect.width / 2).clamp(
            NexSpacing.sm,
            320 - NexSpacing.sm - menuRect.width,
          ),
          0.1,
        ),
      );
      expect(find.byType(NexMenuControls<HomeMenuAction>), findsNWidgets(2));
      final order = [l.settings, l.toolsTitle, l.homeMenuLayout];
      expect(
        tester.getBottomLeft(actions.last).dy,
        lessThanOrEqualTo(profileAnchor.top - NexSpacing.xs),
      );
      for (var i = 1; i < order.length; i++) {
        expect(
          tester.getTopLeft(find.text(order[i - 1])).dy,
          lessThan(tester.getTopLeft(find.text(order[i])).dy),
        );
      }
      expect(
        find.widgetWithText(PopupMenuItem<HomeMenuAction>, l.profileTitle),
        findsNothing,
      );
      expect(find.byType(HomeLayoutSheet), findsNothing);

      await tester.binding.handlePopRoute();
      await tester.pump();
      await tester.pump(nexHoldMenuExit);
      await tester.pumpAndSettle();
      expect(actions, findsNothing);
      expect(backdrop, findsNothing);
      expect(foreground, findsNothing);
      await openFullHomeLayout(tester);
      expect(actions, findsNothing);
      expect(find.byType(HomeLayoutSheet), findsOneWidget);
      expect(find.byKey(const ValueKey('layout-console-view')), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await openHomeSettings(tester);
      expect(find.byType(SettingsSheet), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('settings-profile-avatar')));
      await tester.pumpAndSettle();
      expect(find.byType(ProfileScreen), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(SettingsSheet), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  for (final language in ['en', 'fa']) {
    testWidgets('the update dot belongs to the dock avatar in $language', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final harness = await NexTestHarness.create(
        preferences: {'appearance.locale': language},
      );
      addTearDown(harness.dispose);
      final updates = _BadgeUpdates(preferences: harness.preferences);
      await tester.pumpWidget(harness.app(updates: updates));
      await tester.pumpAndSettle();
      final l = AppLocalizations.of(
        tester.element(find.byType(TimelineScreen)),
      );
      final settings = find.descendant(
        of: find.byType(NexNavigationDock),
        matching: find.byTooltip(l.homeProfileMenu),
      );
      final dot = find.byType(NexBadgeDot);
      expect(dot, findsNothing);

      updates.setAvailable(true);
      await tester.pumpAndSettle();
      expect(dot, findsOneWidget);
      expect(find.descendant(of: settings, matching: dot), findsOneWidget);
      for (final width in [320.0, 420.0]) {
        tester.view.physicalSize = Size(width, 640);
        await tester.pumpAndSettle();
        final avatar = tester.getRect(
          find.descendant(of: settings, matching: find.byType(ProfileAvatar)),
        );
        final mark = tester.getCenter(dot);
        final end = language == 'fa' ? avatar.left : avatar.right;
        expect(mark.dx, closeTo(end, 4));
        expect(mark.dy, closeTo(avatar.top, 4));
      }
      expect(
        find.descendant(
          of: settings,
          matching: find.byWidgetPredicate(
            (w) =>
                w is Semantics && w.properties.label == l.updateAvailableBadge,
          ),
        ),
        findsOneWidget,
      );

      await openHomeSettings(tester);
      expect(find.byType(SettingsSheet), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.descendant(of: settings, matching: dot), findsOneWidget);

      updates.setAvailable(false);
      await tester.pumpAndSettle();
      expect(dot, findsNothing);
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets('dock and profile menu open their destinations', (tester) async {
    final harness = await NexTestHarness.create(
      onboarded: true,
      preferences: {'appearance.solar_calendar': true},
    );
    addTearDown(harness.dispose);
    final now = DateTime.now();
    await harness.services.worker.saveCommitment(
      NexCommitment(
        id: 'plan-recurring',
        title: 'Water the plants',
        cadence: NexCadence.weeks,
        every: 1,
        dueAt: now,
        createdAt: now,
        updatedAt: now,
      ),
    );
    await harness.services.worker.saveCommitment(
      NexCommitment(
        id: 'plan-overdue',
        title: 'Check the boiler',
        cadence: NexCadence.weeks,
        every: 1,
        dueAt: now.subtract(const Duration(days: 3)),
        createdAt: now,
        updatedAt: now,
      ),
    );
    await tester.pumpWidget(harness.app());
    await tester.pumpAndSettle();
    final l = AppLocalizations.of(tester.element(find.byType(TimelineScreen)));
    Future<void> tap(String tooltip) async {
      await tester.tap(find.byTooltip(tooltip));
      await tester.pumpAndSettle();
    }

    Future<void> back() async {
      await tester.pageBack();
      await tester.pumpAndSettle();
    }

    await tester.tap(find.byTooltip(l.libraryTitle));
    await tester.pump();
    await tester.pump(NexMotion.enter);
    expect(find.byType(LibraryScreen), findsOneWidget);
    await back();

    await tap(l.planTitle);
    expectPlannerToday(tester, solar: true);
    expect(find.text(l.commitmentAdd), findsNothing);
    expect(find.text(l.plannerManageScheduled), findsNothing);
    expect(find.text(l.plannerManageRecurring), findsNothing);
    expect(find.text('Water the plants'), findsOneWidget);
    Future<void> planAction(String label) async {
      final anchor = tester.getRect(find.byTooltip(l.moreActions));
      await tap(l.moreActions);
      final action = find.text(label);
      expect(action.hitTestable(), findsOneWidget);
      expect(tester.getCenter(action).dy, greaterThan(anchor.top));
      await tester.tap(action);
      await tester.pumpAndSettle();
    }

    await planAction(l.plannerManageRecurring);
    expect(find.byType(PlanHub), findsNothing);
    expect(find.byType(RecurringScreen), findsOneWidget);
    expect(find.text('Water the plants'), findsOneWidget);
    expect(find.text('Check the boiler'), findsOneWidget);
    expect(find.text(l.commitmentAdd), findsOneWidget);
    await tester.tap(find.text(l.commitmentAdd));
    await tester.pumpAndSettle();
    expect(find.byType(CommitmentEditor), findsOneWidget);
    expect(
      tester.widget<CommitmentEditor>(find.byType(CommitmentEditor)).existing,
      isNull,
    );
    await tap(l.cancel);
    expect(find.byType(RecurringScreen), findsOneWidget);
    await back();
    expectPlannerToday(tester, solar: true);

    await planAction(l.plannerManageScheduled);
    expect(find.byType(ScheduledScreen), findsOneWidget);
    await back();
    await back();

    await openHomeSettings(tester);
    expect(find.byType(SettingsSheet), findsOneWidget);
    await back();
    await tap(l.modulesTitle);
    expect(find.byType(ModulesScreen), findsOneWidget);
    await back();
    expect(find.byTooltip(l.vaultDockLabel), findsNothing);
    await tester.tap(homeProfileMenu(tester));
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.widgetWithText(PopupMenuItem<HomeMenuAction>, l.toolsTitle),
        matching: find.byIcon(Icons.lock_outline),
      ),
      findsOneWidget,
    );
    await tester.tap(find.text(l.toolsTitle));
    await tester.pumpAndSettle();
    expect(find.byType(ToolsScreen), findsOneWidget);
    expect(find.text(l.toolsTitle), findsOneWidget);
    expect(find.text(l.modulesManage), findsNothing);
    expect(find.text(l.vaultPasswords), findsOneWidget);
    expect(find.text(l.vaultCards), findsOneWidget);
    expect(find.text(l.toolsMessages), findsOneWidget);
    await back();
    await tap(l.capture);
    final capture = find.byType(CaptureSheet);
    expect(capture, findsOneWidget);
    await enterNexText(
      tester,
      find.descendant(of: capture, matching: nexInputs()),
      'New note from the dock',
    );
    await tester.tap(find.byKey(const ValueKey('capture-send')));
    await tester.pumpAndSettle();
    expect(find.text('New note from the dock'), findsOneWidget);
    expect(capture, findsNothing);
    expect(tester.takeException(), isNull);
  });
}
