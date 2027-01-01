part of 'smoothness_lab_test.dart';

void _smoothnessSettings() {
  group('defaults, persistence, and backup exclusion', () {
    test('note detail defaults are faster without changing other sheets', () {
      const defaults = NexSmoothnessLabConfig();
      expect(defaults.isDefault, isTrue);
      expect(defaults.depthEnabled, isFalse);
      expect(defaults.depthBlurEnabled, isTrue);
      expect(defaults.liveDepthBlur, isTrue);
      expect(defaults.gradualDepthBlur, isTrue);
      expect(defaults.depthBlurSigma, 3.5);
      expect(defaults.scrimPercent, 45);
      expect(defaults.openDurationMs, 260);
      expect(defaults.closeDurationMs, 180);
      expect(defaults.curve, NexSmoothnessCurve.current);
      expect(defaults.openCurve, NexMotion.curve);
      expect(defaults.reverseCurve, NexMotion.sheet.reverseCurve);
      expect(defaults.sheetAnimationStyle.duration?.inMilliseconds, 260);
      expect(defaults.sheetAnimationStyle.reverseDuration?.inMilliseconds, 180);
      expect(defaults.sheetAnimationStyle.curve, NexMotion.sheet.curve);
      expect(defaults.loadMode, NexDetailLoadMode.immediate);
    });

    test('persists across reload, excludes from backup, and resets', () async {
      final harness = await NexTestHarness.create(name: 'nex_smooth_prefs_');
      addTearDown(harness.dispose);
      final prefs = harness.preferences;

      expect(prefs.smoothnessLab.isDefault, isTrue);
      expect(prefs.smoothnessLab.depthEnabled, isFalse);
      await prefs.setSmoothnessDepthEnabled(true);
      await prefs.setSmoothnessDepthBlurEnabled(false);
      await prefs.setSmoothnessLiveDepthBlur(false);
      await prefs.setSmoothnessGradualDepthBlur(false);
      await prefs.setSmoothnessDepthBlurSigma(4.0);
      await prefs.setSmoothnessScrimPercent(20);
      await prefs.setSmoothnessOpenDurationMs(170);
      await prefs.setSmoothnessCloseDurationMs(410);
      await prefs.setSmoothnessCurve(NexSmoothnessCurve.softerEnd);
      await prefs.setSmoothnessLoadMode(NexDetailLoadMode.deferredHeavy);

      // Verify backup excludes all temporary lab keys.
      final backupPrefs =
          harness.preferences.backupSettings()['preferences']
              as Map<String, dynamic>;
      expect(
        backupPrefs.keys.where((k) => k.startsWith('lab.smoothness.')),
        isEmpty,
      );

      // Verify reload restores every selection.
      final reloaded = await NexPreferences.load();
      final lab = reloaded.smoothnessLab;
      expect(lab.isDefault, isFalse);
      expect(lab.depthEnabled, isTrue);
      expect(lab.depthBlurEnabled, isFalse);
      expect(lab.liveDepthBlur, isFalse);
      expect(lab.gradualDepthBlur, isFalse);
      expect(lab.depthBlurSigma, 4.0);
      expect(lab.scrimPercent, 20);
      final otherCase = lab.copyWith(
        depthEnabled: false,
        depthBlurEnabled: true,
      );
      expect(otherCase.liveDepthBlur, isFalse);
      expect(otherCase.gradualDepthBlur, isFalse);
      expect(otherCase.depthBlurSigma, 4.0);
      expect(otherCase.scrimPercent, 20);
      expect(lab.openDurationMs, 170);
      expect(lab.closeDurationMs, 410);
      expect(lab.curve, NexSmoothnessCurve.softerEnd);
      expect(lab.loadMode, NexDetailLoadMode.deferredHeavy);

      await reloaded.setSmoothnessDepthBlurSigma(100);
      expect(reloaded.smoothnessLab.depthBlurSigma, 8.0);
      await reloaded.setSmoothnessDepthBlurSigma(double.nan);
      expect(reloaded.smoothnessLab.depthBlurSigma, 3.5);
      await reloaded.setSmoothnessScrimPercent(100);
      expect(reloaded.smoothnessLab.scrimPercent, 60);
      await reloaded.resetSmoothnessLab();
      expect(reloaded.smoothnessLab.isDefault, isTrue);
      expect(reloaded.smoothnessLab.openDurationMs, 260);
      expect(reloaded.smoothnessLab.closeDurationMs, 180);
    });
  });

  testWidgets('blur mode, strength and transition are independent', (
    tester,
  ) async {
    final h = await NexTestHarness.create(name: 'blur_controls_');
    addTearDown(h.dispose);
    tester.view.physicalSize = const Size(400, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: MotionAppearanceScreen(preferences: h.preferences),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byKey(const ValueKey('smoothness-blur-engine')),
        matching: find.text('Live'),
      ),
    );
    await tester.pumpAndSettle();
    expect(h.preferences.smoothnessLab.liveDepthBlur, isTrue);
    final slider = find.byKey(const ValueKey('smoothness-blur-sigma-slider'));
    tester.widget<Slider>(slider).onChanged!(4);
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byKey(const ValueKey('smoothness-blur-transition')),
        matching: find.text('Instant'),
      ),
    );
    await tester.pumpAndSettle();
    expect(h.preferences.smoothnessLab.depthBlurSigma, 4.0);
    expect(h.preferences.smoothnessLab.gradualDepthBlur, isFalse);
    await tester.tap(find.byKey(const ValueKey('smoothness-blur-switch')));
    await tester.pumpAndSettle();
    expect(slider, findsNothing);
    final scrimSlider = find.byKey(const ValueKey('smoothness-scrim-slider'));
    expect(scrimSlider, findsOneWidget);
    tester.widget<Slider>(scrimSlider).onChanged!(20);
    await tester.pumpAndSettle();
    expect(h.preferences.smoothnessLab.scrimPercent, 20);
    expect(h.preferences.smoothnessLab.liveDepthBlur, isTrue);
    expect(h.preferences.smoothnessLab.depthBlurSigma, 4.0);
    final scrimReset = find.byKey(const ValueKey('smoothness-scrim-reset'));
    await tester.ensureVisible(scrimReset);
    await tester.tap(scrimReset);
    await tester.pumpAndSettle();
    expect(h.preferences.smoothnessLab.scrimPercent, 45);
    expect(h.preferences.smoothnessLab.depthBlurSigma, 4.0);
    expect(tester.widget<IconButton>(scrimReset).onPressed, isNull);
    await tester.tap(find.byKey(const ValueKey('smoothness-blur-switch')));
    await tester.pumpAndSettle();
    final blurReset = find.byKey(const ValueKey('smoothness-blur-sigma-reset'));
    await tester.ensureVisible(blurReset);
    await tester.tap(blurReset);
    await tester.pumpAndSettle();
    expect(h.preferences.smoothnessLab.depthBlurSigma, 3.5);
    expect(h.preferences.smoothnessLab.scrimPercent, 45);
    expect(h.preferences.smoothnessLab.gradualDepthBlur, isFalse);
    expect(tester.widget<IconButton>(blurReset).onPressed, isNull);
    await h.preferences.resetSmoothnessLab();
    await tester.pumpAndSettle();
    expect(h.preferences.smoothnessLab.isDefault, isTrue);
    expect(tester.takeException(), isNull);
  });

  group('Settings UI (EN & FA)', () {
    for (final (locale, rowTitle, searchQuery, resetLabel) in [
      ('en', 'Developer Lab', 'blur', 'Reset motion settings'),
      ('fa', 'آزمایشگاه توسعه', 'بلور', 'بازنشانی تنظیمات حرکت'),
    ]) {
      testWidgets('advanced motion opens, toggles, and resets in $locale', (
        tester,
      ) async {
        tester.view.physicalSize = const Size(320, 760);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        final harness = await NexTestHarness.create(
          name: 'nex_smooth_ui_${locale}_',
        );
        addTearDown(harness.dispose);
        await harness.preferences.setLocale(locale);

        await tester.pumpWidget(
          MaterialApp(
            locale: Locale(locale),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: const TextScaler.linear(1.35)),
              child: child!,
            ),
            home: Scaffold(
              body: SettingsSheet(
                services: harness.services,
                preferences: harness.preferences,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // A hidden diagnostic must not show up in the ordinary settings search.
        final searchField = find.byType(TextField).first;
        await tester.enterText(searchField, searchQuery);
        await tester.pumpAndSettle();
        expect(find.widgetWithText(ListTile, rowTitle), findsNothing);
        await tester.enterText(searchField, '');
        FocusManager.instance.primaryFocus?.unfocus();
        await tester.pumpAndSettle();

        final appearance = find.byKey(
          const ValueKey('settings-category-appearance'),
        );
        await tester.ensureVisible(appearance);
        await tester.tap(appearance);
        await tester.pumpAndSettle();
        final advanced = find.byKey(const ValueKey('appearance-advanced'));
        await tester.scrollUntilVisible(
          advanced,
          200,
          scrollable: find.byType(Scrollable).last,
        );
        await Scrollable.ensureVisible(
          tester.element(advanced),
          alignment: 0.5,
        );
        await tester.pumpAndSettle();
        expect(advanced.hitTestable(), findsOneWidget);
        await tester.tap(advanced);
        await tester.pumpAndSettle();
        final motion = find.byKey(const ValueKey('appearance-motion'));
        await tester.ensureVisible(motion);
        await tester.pumpAndSettle();
        expect(motion.hitTestable(), findsOneWidget);
        await tester.tap(motion);
        await tester.pumpAndSettle();
        expect(find.byType(MotionAppearanceScreen), findsOneWidget);
        expect(find.byType(SmoothnessLabScreen), findsNothing);
        final l10n = AppLocalizations.of(
          tester.element(find.byType(MotionAppearanceScreen)),
        );
        expect(find.text(l10n.motionAppearanceSubtitle), findsOneWidget);

        final listScroll = find
            .descendant(
              of: find.byType(MotionAppearanceScreen),
              matching: find.byType(Scrollable),
            )
            .first;

        // Reset button starts disabled at defaults.
        final resetBtn = find.byKey(const ValueKey('smoothness-reset'));
        await tester.scrollUntilVisible(resetBtn, 200, scrollable: listScroll);
        await tester.pumpAndSettle();
        expect(tester.widget<ButtonStyleButton>(resetBtn).onPressed, isNull);

        // Turn depth on independently of the default blur.
        final depthSwitch = find.byKey(
          const ValueKey('smoothness-depth-switch'),
        );
        final blurSwitch = find.byKey(const ValueKey('smoothness-blur-switch'));
        await tester.scrollUntilVisible(
          depthSwitch,
          -200,
          scrollable: listScroll,
        );
        await tester.pumpAndSettle();
        await tester.tap(depthSwitch);
        await tester.pumpAndSettle();
        expect(harness.preferences.smoothnessLab.depthEnabled, isTrue);
        await tester.tap(blurSwitch);
        await tester.pumpAndSettle();
        expect(harness.preferences.smoothnessLab.depthBlurEnabled, isFalse);

        await tester.tap(depthSwitch);
        await tester.pumpAndSettle();
        expect(harness.preferences.smoothnessLab.depthEnabled, isFalse);
        expect(tester.widget<NexSwitchTile>(blurSwitch).onChanged, isNotNull);

        // Re-enable depth: blur choice is preserved.
        await tester.tap(depthSwitch);
        await tester.pumpAndSettle();
        expect(harness.preferences.smoothnessLab.depthEnabled, isTrue);
        expect(harness.preferences.smoothnessLab.depthBlurEnabled, isFalse);
        expect(tester.widget<NexSwitchTile>(blurSwitch).onChanged, isNotNull);

        // Adjust both duration sliders independently.
        final openSlider = find.byKey(
          const ValueKey('smoothness-open-duration-slider'),
        );
        final closeSlider = find.byKey(
          const ValueKey('smoothness-close-duration-slider'),
        );
        await tester.scrollUntilVisible(
          openSlider,
          200,
          scrollable: listScroll,
        );
        await tester.pumpAndSettle();
        tester.widget<Slider>(openSlider).onChanged!(180);
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          closeSlider,
          200,
          scrollable: listScroll,
        );
        await tester.pumpAndSettle();
        tester.widget<Slider>(closeSlider).onChanged!(390);
        await tester.pumpAndSettle();
        expect(harness.preferences.smoothnessLab.openDurationMs, 180);
        expect(harness.preferences.smoothnessLab.closeDurationMs, 390);

        // Switch the animation curve.
        final fasterStart = find.byKey(
          const ValueKey('smoothness-curve-faster_start'),
        );
        await tester.scrollUntilVisible(
          fasterStart,
          200,
          scrollable: listScroll,
        );
        await tester.pumpAndSettle();
        await tester.tap(fasterStart);
        await tester.pumpAndSettle();
        expect(
          harness.preferences.smoothnessLab.curve,
          NexSmoothnessCurve.fasterStart,
        );

        // Appearance reset must not alter an unrelated diagnostic choice.
        await harness.preferences.setSmoothnessLoadMode(
          NexDetailLoadMode.deferredHeavy,
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('smoothness-load-deferred')),
          findsNothing,
        );

        // Reset restores the appearance defaults without changing the lab.
        await tester.scrollUntilVisible(resetBtn, 200, scrollable: listScroll);
        await tester.pumpAndSettle();
        expect(find.text(resetLabel), findsOneWidget);
        await tester.tap(resetBtn);
        await tester.pumpAndSettle();
        expect(
          harness.preferences.smoothnessLab.isMotionAppearanceDefault,
          isTrue,
        );
        expect(
          harness.preferences.smoothnessLab.loadMode,
          NexDetailLoadMode.deferredHeavy,
        );
        expect(tester.takeException(), isNull);
        // Return through Appearance to the original Settings screen.
        for (var i = 0; i < 3; i++) {
          Navigator.of(tester.element(find.byType(NexAppBar).last)).pop();
          await tester.pumpAndSettle();
        }
        expect(find.byType(SettingsSheet), findsOneWidget);
        await openHiddenSmoothnessLab(tester);
        expect(
          find.byKey(const ValueKey('smoothness-depth-switch')),
          findsNothing,
        );
        expect(
          find.byKey(const ValueKey('smoothness-open-duration-slider')),
          findsNothing,
        );
        final immediate = find.byKey(
          const ValueKey('smoothness-load-immediate'),
        );
        await tester.ensureVisible(immediate);
        await tester.tap(immediate);
        await tester.pumpAndSettle();
        expect(harness.preferences.smoothnessLab.isDefault, isTrue);
        expect(tester.takeException(), isNull);
      });
    }
  });
}
