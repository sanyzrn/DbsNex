import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/l10n/app_localizations.dart';
import 'package:nex_client/platform/nex_preferences.dart';
import 'package:nex_client/platform/nex_services.dart';
import 'package:nex_client/platform/timeline_shelves.dart';
import 'package:nex_client/screens/home_layout_menu.dart';
import 'package:nex_client/screens/home_layout_sheet.dart';
import 'package:nex_client/screens/library_screen.dart';
import 'package:nex_client/screens/modules_screen.dart';
import 'package:nex_client/screens/profile_screen.dart';
import 'package:nex_client/screens/scheduled_screen.dart';
import 'package:nex_client/screens/settings_sheet.dart';
import 'package:nex_client/screens/timeline_screen.dart';
import 'package:nex_client/screens/tools_screen.dart';
import 'package:nex_client/widgets/capture_sheet.dart';
import 'package:nex_client/widgets/commitments_sheet.dart';
import 'package:nex_client/widgets/recurring_calendar.dart';
import 'package:nex_core/nex_core.dart';
import 'package:nex_ui/nex_ui.dart';

import 'support/home_menu_flows.dart';
import 'support/nex_harness.dart';
import 'support/text_input.dart';

void main() {
  for (final language in ['en', 'fa']) {
    testWidgets('live avatar layout choices and Back in $language', (
      tester,
    ) async {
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
        l.settings,
        l.libraryTitle,
        l.capture,
        l.planTitle,
        l.modulesTitle,
      ];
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
      await tester.tap(homeProfileMenu(tester));
      await tester.pumpAndSettle();

      final menu = find.byType(HomeLayoutMenu);
      expect(
        find.descendant(of: menu, matching: find.byType(Text)),
        findsNothing,
      );
      expect(find.text('Primary note'), findsOneWidget);
      final viewRow = find.byKey(const ValueKey('home-menu-indicator-view'));
      final view = find.byKey(const ValueKey('home-menu-view-list'));
      final grid = find.byKey(const ValueKey('home-menu-view-grid'));
      final densityRow = find.byKey(
        const ValueKey('home-menu-indicator-density'),
      );
      final arrangeRow = find.byKey(
        const ValueKey('home-menu-indicator-arrange'),
      );
      expect(
        tester.getSize(view).height,
        greaterThanOrEqualTo(nexMinTapTarget),
      );
      expect(
        tester.getCenter(view).dx,
        language == 'fa'
            ? greaterThan(tester.getCenter(grid).dx)
            : lessThan(tester.getCenter(grid).dx),
      );
      expect(
        tester.getTopLeft(densityRow).dy - tester.getBottomLeft(viewRow).dy,
        NexSpacing.xs,
      );
      expect(
        tester.getTopLeft(arrangeRow).dy - tester.getBottomLeft(densityRow).dy,
        NexSpacing.xs,
      );
      expect(tester.widget<IconButton>(view).isSelected, isTrue);
      expect(
        find.descendant(of: menu, matching: find.byType(IconButton)),
        findsNWidgets(8),
      );
      final order = [l.profileTitle, l.toolsTitle, l.homeMenuLayout];
      for (var i = 1; i < order.length; i++) {
        expect(
          tester.getTopLeft(find.text(order[i - 1])).dy,
          lessThan(tester.getTopLeft(find.text(order[i])).dy),
        );
      }
      expect(
        find.widgetWithText(PopupMenuItem<HomeMenuAction>, l.settings),
        findsNothing,
      );
      final layout = find.text(l.homeMenuLayout);
      expect(layout.hitTestable(), findsOneWidget);
      expect(
        tester.getBottomLeft(layout).dy,
        lessThan(tester.getTopLeft(viewRow).dy),
      );

      final choices = [
        ('view-grid', l.timelineViewGrid),
        ('density-readable', l.cardDensityReadable),
        ('arrange-type', l.timelineArrangeType),
        ('view-list', l.timelineViewList),
      ];
      for (final (key, label) in choices) {
        final control = find.byKey(ValueKey('home-menu-$key'));
        expect(find.byTooltip(label).hitTestable(), findsOneWidget);
        final before = tester.widget<CustomPaint>(viewRow).painter!;
        await tester.tap(control);
        if (key == 'view-grid') {
          await tester.pump();
          final start = tester.widget<CustomPaint>(viewRow).painter!;
          expect(start.shouldRepaint(before), language == 'fa');
          await tester.pump(NexMotion.standard ~/ 2);
          final middle = tester.widget<CustomPaint>(viewRow).painter!;
          expect(middle.shouldRepaint(start), language == 'en');
        }
        await tester.pumpAndSettle();
        final selected = tester.widget<IconButton>(control);
        expect(selected.isSelected, isTrue);
        expect(
          selected.color,
          Theme.of(tester.element(control)).colorScheme.primary,
        );
        expect(menu, findsOneWidget);
        if (key == 'view-grid') {
          expect(harness.preferences.timelineGrid, isTrue);
        }
      }
      expect(harness.preferences.timelineGrid, isFalse);
      expect(harness.preferences.cardDensity, NexCardDensity.readable);
      expect(
        harness.preferences.timelineArrangement,
        NexTimelineArrangement.type,
      );
      expect(
        (await NexPreferences.load()).cardDensity,
        NexCardDensity.readable,
      );

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(menu, findsNothing);
      await tester.tap(homeProfileMenu(tester));
      await tester.pumpAndSettle();
      await tester.tap(layout);
      await tester.pumpAndSettle();
      expect(menu, findsNothing);
      expect(find.byType(HomeLayoutSheet), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tester.tap(homeProfileMenu(tester));
      await tester.pumpAndSettle();
      await tester.tap(find.text(l.profileTitle));
      await tester.pumpAndSettle();
      expect(find.byType(ProfileScreen), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await openHomeSettings(tester);
      expect(find.byType(SettingsSheet), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  for (final height in [500.0, 1200.0]) {
    testWidgets('Home layout fits its options or scrolls at height $height', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(400, height);
      addTearDown(tester.view.reset);
      await pumpNexApp(tester);
      await openFullHomeLayout(tester);
      final sheet = find.byType(HomeLayoutSheet);
      final lastSize = find.byKey(const ValueKey('layout-scale-3'));
      final content = find.descendant(
        of: sheet,
        matching: find.byType(Scrollable),
      );
      final scroll = tester.state<ScrollableState>(content).position;
      expect(tester.getSize(sheet).height, lessThan(height));
      if (height > 1000) {
        expect(scroll.maxScrollExtent, 0);
        expect(lastSize.hitTestable(), findsOneWidget);
      } else {
        expect(scroll.maxScrollExtent, greaterThan(0));
        await tester.ensureVisible(lastSize);
        await tester.pumpAndSettle();
        expect(lastSize.hitTestable(), findsOneWidget);
      }
      expect(tester.takeException(), isNull);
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
    expect(find.byType(RecurringCalendar), findsOneWidget);
    expect(find.text(l.commitmentAdd), findsNothing);
    expect(find.text(l.scheduledTitle), findsNothing);
    expect(find.text(l.commitmentsTitle), findsNothing);
    expect(
      tester.widget<RecurringCalendar>(find.byType(RecurringCalendar)).solar,
      isTrue,
    );
    expect(find.text('Water the plants'), findsOneWidget);
    Future<void> planAction(String label) async {
      await tap(l.moreActions);
      final action = find.text(label);
      expect(
        tester.getBottomLeft(action).dy,
        lessThan(tester.getTopLeft(find.byTooltip(l.moreActions)).dy),
      );
      await tester.tap(action);
      await tester.pumpAndSettle();
    }

    await planAction(l.commitmentAdd);
    expect(find.byType(CommitmentEditor), findsOneWidget);
    expect(
      tester.widget<CommitmentEditor>(find.byType(CommitmentEditor)).existing,
      isNull,
    );
    await tap(l.cancel);
    expect(find.byType(RecurringCalendar), findsOneWidget);

    await planAction(l.commitmentsTitle);
    expect(find.byType(RecurringCalendar), findsNothing);
    expect(find.text('Water the plants'), findsOneWidget);
    expect(find.text('Check the boiler'), findsOneWidget);
    expect(find.text(l.commitmentAdd), findsOneWidget);
    await back();
    expect(find.byType(RecurringCalendar), findsOneWidget);

    await planAction(l.scheduledTitle);
    expect(find.byType(ScheduledScreen), findsOneWidget);
    await back();
    await back();

    await tap(l.settings);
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
