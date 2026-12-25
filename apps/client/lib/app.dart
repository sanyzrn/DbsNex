import 'modules/module_dates.dart';
import 'platform/module_keep_up.dart';
import 'platform/app_configuration.dart';
import 'platform/daily_nudge.dart';
import 'platform/ui_text_scaler.dart';
export 'widgets/app_lock_gate.dart' show appLockBarrierKey;

import 'platform/theme_presets.dart';

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:nex_core/nex_core.dart' show ChatAdapterBinding, nexDigits;
import 'package:nex_ui/nex_ui.dart';

import 'l10n/app_localizations.dart';
import 'platform/route_observer.dart';
import 'platform/app_lock.dart';
import 'platform/download_notice.dart';
import 'platform/feedback_service.dart';
import 'platform/local_embedder.dart';
import 'platform/nex_preferences.dart';
import 'platform/nex_services.dart';
import 'platform/nex_widget.dart';
import 'platform/os_capture_bridge.dart';
import 'platform/reminders.dart';
import 'platform/secure_window.dart';
import 'platform/update_service.dart';
import 'platform/vault_session.dart';
import 'desktop/desktop_nav.dart';
import 'desktop/desktop_shell.dart';
import 'screens/library_screen.dart';
import 'screens/onboarding_screen.dart';
import 'screens/settings_sheet.dart';
import 'screens/tools_screen.dart';
import 'widgets/commitments_sheet.dart';
import 'screens/timeline_screen.dart';
import 'widgets/focus_reveal.dart';
import 'widgets/keyboard_dismisser.dart';
import 'widgets/nex_banner.dart';
import 'widgets/app_lock_gate.dart';

part 'app_download_notices.dart';

class NexApp extends StatefulWidget {
  const NexApp({
    super.key,
    required this.services,
    required this.preferences,
    this.osCapture,
    this.appLock,
    this.widgets,
    this.updates,
  });
  final NexServices services;
  final NexPreferences preferences;
  final OsCaptureBridge? osCapture;

  /// The biometric prompt, injectable so a test can decide what it answers.
  ///
  /// A real one talks to the OS, and in a widget test that means a plugin
  /// nobody registered: the call still returns false, but *when* it returns is
  /// up to the message loop. The launch unlock attempt is therefore sometimes
  /// still in flight when the test does the next thing, and [_unlocking] —
  /// which suppresses locking on the way out, so that the system's own
  /// fingerprint sheet does not count as leaving the app — silently swallows
  /// it. Handing the test a prompt that answers immediately removes the race
  /// rather than papering over it with another pump.
  final AppLockService? appLock;

  /// The home-screen widget's snapshot writer, so the gate can tell it that
  /// the lock moved.
  ///
  /// The lock's open/closed flag is written without notifying listeners —
  /// waking every listener in the app is not the right answer to a lock
  /// state — so the one listener that does care is told directly. Null in a
  /// test, and on any platform with no widgets to feed.
  final NexWidgetBridge? widgets;

  /// The update service, for a test that needs one in a given state. The
  /// app makes its own otherwise.
  final UpdateService? updates;
  @override
  State<NexApp> createState() => _NexAppState();
}

class _NexAppState extends State<NexApp> with WidgetsBindingObserver {
  final timelineKey = GlobalKey<TimelineScreenState>();

  /// Where the desktop rail goes (`docs/27-desktop.md`); on a phone it only
  /// owns the Navigator's key.
  late final _desktopNav = NexDesktopNav(
    pageFor: _sectionPage,
    onReturn: (_) => unawaited(timelineKey.currentState?.refreshAfterSection()),
  );

  WidgetBuilder? _sectionPage(NexSection section) => switch (section) {
    NexSection.notes => null,
    NexSection.recurring => (_) => RecurringScreen(services: widget.services),
    NexSection.library => (_) => LibraryScreen(
      services: widget.services,
      preferences: widget.preferences,
    ),
    NexSection.tools => (_) => ToolsScreen(preferences: widget.preferences),
    NexSection.settings => (_) => SettingsSheet(
      services: widget.services,
      preferences: widget.preferences,
      updates: _updates,
    ),
  };

  /// So a toast can be raised from a listener, above any screen's own context.
  final _messengerKey = GlobalKey<ScaffoldMessengerState>();

  late final UpdateService _updates =
      widget.updates ??
      UpdateService(
        preferences: widget.preferences,
        onDownloadStatus: _showDownloadNotification,
      );
  late final _feedback = FeedbackService(preferences: widget.preferences);
  late final AppLockService _appLock = widget.appLock ?? AppLockService();
  bool _locked = false;
  bool _unlocking = false;
  String? _lockError;

  /// Whether the app is the thing on screen. Drives [_windowShouldBeSecure],
  /// which has to be on before Android takes the recents picture.
  bool _foreground = true;

  /// Closes the lock while the app is in the background, for the "after a
  /// while" timing. Cancelled the moment the app comes back.
  Timer? _graceTimer;

  /// What the window flag was last set to, so that a preference change with
  /// nothing to do with the lock — every one of them arrives at [_refresh] —
  /// does not go back to the platform to say the same thing again.
  bool? _secureWindow;

  @override
  void initState() {
    super.initState();
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    widget.services.setTextSyncForeground(
      lifecycle == null || lifecycle == AppLifecycleState.resumed,
    );
    _locked = nexLockClosedOnLaunch(widget.preferences);
    // Written down as well as held: the flag is what the widget's snapshot
    // reads to decide whether it may carry notes, and what a process death at
    // the gate leaves behind.
    if (_locked) unawaited(widget.preferences.setAppLockClosed(true));
    _applyWindowSecrecy();
    _lastRootConfiguration = nexAppConfiguration(widget.preferences);
    nexHapticsEnabled = widget.preferences.haptics;
    widget.preferences.addListener(_refresh);
    _updates.addListener(_announceDownload);
    // Quietly, on launch and whenever the app comes back — at most once a day.
    // Nothing interrupts: the only outcome a user ever sees is a dot on the
    // settings icon.
    WidgetsBinding.instance.addObserver(this);
    unawaited(_updates.maybeCheck());
    // Feedback that failed to send while offline retries here rather than on
    // a connectivity listener this app does not have — coming back to the
    // app is, in practice, also when a phone that regained signal while
    // backgrounded gets noticed.
    unawaited(_feedback.flushPending());
    // Alarms are not durable and notes are. A reinstall, a restore from
    // backup, or an OS that dropped its alarm list all leave reminders that
    // exist on the note and nowhere else — so every launch puts them back
    // from the library, which is the only copy that survives.
    unawaited(nexRefreshReminders(widget.services, widget.preferences));
    if (_locked) WidgetsBinding.instance.addPostFrameCallback((_) => _unlock());
  }

  /// Closes the lock, and writes that down.
  ///
  /// The write is not awaited, and cannot be: this is reached from
  /// `didChangeAppLifecycleState`, which is synchronous. That is safe because
  /// of how the platform stores it — Android flushes pending preference
  /// writes as part of stopping the activity, which is the very moment this
  /// runs — but it does mean the value is not readable back on the next line.
  void _lock() {
    _graceTimer?.cancel();
    unawaited(widget.preferences.setAppLockClosed(true));
    // A field behind the gate kept its focus, and with it the keyboard: on
    // the way back, keys typed at the lock went into a note nobody could
    // see. And the private tools close with the app — a lock that leaves
    // Passwords open for two more minutes behind it is not a lock.
    FocusManager.instance.primaryFocus?.unfocus();
    VaultSession.instance.close();
    // The home screen is the one place a closed lock is visible from outside
    // the app, so it is told at once rather than at the next refresh.
    unawaited(widget.widgets?.refresh());
    if (mounted) setState(() => _locked = true);
    // The gate going up is one of the two things secrecy follows.
    _applyWindowSecrecy();
  }

  /// Closes the lock while the app is away, rather than waiting to be asked
  /// on the way back.
  ///
  /// "Lock after five minutes" was decided entirely on resume: correct for
  /// the person coming back to the app, and wrong for everything else that
  /// can see a library the app still considers open — the widget above all,
  /// which would have gone on showing notes for as long as the process
  /// happened to live.
  ///
  /// A timer in a backgrounded app is not a promise. Android freezes cached
  /// processes and kills them freely, so this fires only when the process
  /// outlives the grace period; when it does not, the wall-clock check on the
  /// next launch reaches the same answer from [NexPreferences.appLockLeftAt].
  /// Two paths to one outcome, neither of them relied on alone.
  void _armGrace() {
    _graceTimer?.cancel();
    if (widget.preferences.appLockTiming != AppLockTiming.after) return;
    _graceTimer = Timer(
      Duration(seconds: widget.preferences.appLockGraceSeconds),
      () {
        // Timing read again at firing: it may have changed since arming, and
        // "only when I ask" is never closed by a timer (SEC-08).
        if (!_locked &&
            widget.preferences.appLockEnabled &&
            widget.preferences.appLockTiming == AppLockTiming.after) {
          _lock();
        }
      },
    );
  }

  /// Android is short of memory with Nex on screen (`onTrimMemory`). An
  /// on-device model is by far the largest thing Nex holds, and the system
  /// asked before it starts killing: let go of it now rather than be the
  /// process that goes. The next question loads it again.
  @override
  void didHaveMemoryPressure() {
    unawaited(ChatAdapterBinding.instance.release() ?? Future<void>.value());
    // The search model too: it reloads on the next search.
    unawaited(NexLocalEmbedder.release().catchError((Object _) {}));
    nexClearRasterCache();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Before anything else, and on `inactive` rather than on `paused`: the
    // recents picture is taken once the app is stopped, and the flag that
    // blanks it has to be set before then, not while it is being taken.
    _foreground = state == AppLifecycleState.resumed;
    widget.services.setTextSyncForeground(_foreground);
    _applyWindowSecrecy();
    // Drafts typed in the last moment are written now, not when their timer
    // would have fired: a backgrounded process can be gone before then.
    if (state != AppLifecycleState.resumed) {
      widget.services.captureJournal.flushPending();
      widget.preferences.editorDrafts?.flushPending();
    }
    // On-device models (assistant and search) hold gigabytes; in the
    // background that gets the process killed (PERF-02). Next use reloads.
    if (state == AppLifecycleState.paused) {
      unawaited(ChatAdapterBinding.instance.release() ?? Future<void>.value());
      unawaited(NexLocalEmbedder.release().catchError((Object _) {}));
    }
    if ((state == AppLifecycleState.paused ||
            state == AppLifecycleState.hidden) &&
        widget.preferences.appLockEnabled &&
        !_unlocking &&
        mounted) {
      // Leaving is recorded whatever the timing, because the timing can
      // change while the app is away: someone who switches to "after a
      // minute" mid-afternoon should not find that Nex has no idea when it
      // was last open.
      final recorded = widget.preferences.setAppLockLeftAt(DateTime.now());
      unawaited(
        recorded.then((_) async {
          if (widget.preferences.appLockTiming == AppLockTiming.after) {
            await widget.widgets?.refreshPlanLock();
          }
        }),
      );
      if (widget.preferences.appLockTiming == AppLockTiming.immediately) {
        _lock();
      } else {
        _armGrace();
      }
    }
    if (state == AppLifecycleState.resumed) {
      _graceTimer?.cancel();
      // `after` is answered here too, and not only by the timer above: a
      // process that was frozen or killed while away never got to run it, and
      // the wall clock does not care either way.
      if (!_locked &&
          // An unlock in flight is not a return from being away: the
          // fingerprint sheet is a dialog over the activity, so the resume it
          // ends with arrives before the answer does.
          !_unlocking &&
          widget.preferences.appLockEnabled &&
          widget.preferences.appLockTiming == AppLockTiming.after &&
          nexLockGraceHasRunOut(widget.preferences)) {
        _lock();
      }
      // The grace is spent. Leaving it at the old timestamp is what made the
      // lock ask for a fingerprint over and over: the system's own prompt
      // pauses and resumes the app, and every one of those resumes measured
      // the same long-past moment, re-locked, and prompted again.
      // Only while a lock exists: with it off this was a disk flush on every
      // return for a timestamp nothing reads.
      if (widget.preferences.appLockEnabled) {
        unawaited(widget.preferences.setAppLockLeftAt(DateTime.now()));
      }
      if (_locked) unawaited(_unlock());
      unawaited(_updates.maybeCheck());
      // Each is throttled to its own interval; most returns do nothing.
      unawaited(widget.services.backupWhenDue());
      // Android stops the process shortly after the app leaves the screen,
      // and an installer being fetched stops with it. This is the moment it
      // can carry on — by range, from where it got to, so the wait is the
      // only thing that was lost.
      unawaited(_updates.resumeInterruptedDownload());
      unawaited(_feedback.flushPending());
      // Alarms are not durable and notes are. A reinstall, a restore from
      // backup, or an OS that dropped its alarm list all leave reminders that
      // exist on the note and nowhere else — so every launch puts them back
      // from the library, which is the only copy that survives.
      unawaited(nexRefreshReminders(widget.services, widget.preferences));
      // Re-read the library on the way back in. This is what pull-to-refresh
      // was standing in for, and it is strictly better at the job: every
      // capture path already re-fires the timeline stream itself, so the only
      // way the list can be stale is that something wrote a note while this
      // screen was not running — and coming back is exactly when that is
      // true, and exactly when a user would not think to pull.
      unawaited(widget.services.refreshTimeline());
    }
  }

  @override
  void dispose() {
    _graceTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    widget.preferences.removeListener(_refresh);
    _updates.removeListener(_announceDownload);
    _updates.dispose();
    _desktopNav.dispose();
    _feedback.close();
    super.dispose();
  }

  bool? _lastBriefHabitsAllowed;
  // Only preferences this root renders. Screens keep their own subscriptions;
  // writing an AI cache, draft or haptics setting must not rebuild both themes.
  Object? _lastRootConfiguration;
  void _refresh() {
    nexHapticsEnabled = widget.preferences.haptics;
    final wasLocked = _locked;
    final allowed = widget.preferences.briefHabitsAllowed;
    if (_lastBriefHabitsAllowed != allowed) {
      _lastBriefHabitsAllowed = allowed;
      unawaited(widget.widgets?.refresh());
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final context = _desktopNav.navigatorKey.currentContext;
        if (!mounted || context == null) return;
        unawaited(DailyNudge.apply(services: widget.services));
      });
    }
    if (!widget.preferences.appLockEnabled) {
      _locked = false;
      unawaited(widget.preferences.setAppLockClosed(false));
    }
    _applyWindowSecrecy();
    final configuration = nexAppConfiguration(widget.preferences);
    if (configuration != _lastRootConfiguration || wasLocked != _locked) {
      _lastRootConfiguration = configuration;
      setState(() {});
    }
  }

  /// Withholds the window from the OS while there is something to withhold.
  ///
  /// The lock stops someone opening the app. On its own it does nothing about
  /// the copy of the timeline Android keeps for the recents screen — which is
  /// a picture of the notes, taken outside the app, off a frame Dart never
  /// draws, and readable without unlocking anything. `FLAG_SECURE` is the only
  /// thing that blanks it.
  ///
  /// It used to simply follow the lock being switched on, which made the flag
  /// permanent for anybody who uses one — and `FLAG_SECURE` also blocks
  /// screenshots. Somebody with the lock set to "only when I ask", sitting in
  /// front of their own unlocked notes, could not photograph their own screen.
  /// That is not what they asked for by turning a lock on.
  ///
  /// So it follows what is actually exposed:
  ///
  /// - **locked** — the gate is up, and a screenshot taken over it would be of
  ///   the gate anyway, but the window behind it is still the library;
  /// - **not in the foreground** — this is the moment the recents picture is
  ///   taken. The flag goes on at `inactive`, which arrives before the app is
  ///   stopped and therefore before the snapshot;
  /// - otherwise, in the foreground and open, the screen is the user's to
  ///   capture.
  bool get _windowShouldBeSecure =>
      widget.preferences.appLockEnabled && (_locked || !_foreground);

  void _applyWindowSecrecy() {
    final wanted = _windowShouldBeSecure;
    if (_secureWindow == wanted) return;
    _secureWindow = wanted;
    unawaited(NexSecureWindow.setSecure(wanted));
  }

  Future<void> _unlock() async {
    if (!_locked || _unlocking || !mounted) return;
    final context = _messengerKey.currentContext;
    if (context == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _unlock());
      return;
    }
    setState(() {
      _unlocking = true;
      _lockError = null;
    });
    final unlocked = await _appLock.authenticate(
      reason: AppLocalizations.of(context).securityAuthenticateReason,
      biometricOnly: widget.preferences.appLockBiometricOnly,
    );
    if (!mounted) return;
    setState(() => _unlocking = false);
    if (!unlocked) {
      // Said when the phone said it: too many tries is a wait, not a fault,
      // and someone tapping Unlock again needs to be told which.
      final failure = _appLock.lastFailure;
      if (failure == NexAuthFailure.lockedOut ||
          failure == NexAuthFailure.lockedOutHard) {
        if (!context.mounted) return;
        final l10n = AppLocalizations.of(context);
        setState(
          () => _lockError = failure == NexAuthFailure.lockedOut
              ? l10n.securityLockedOut
              : l10n.securityLockedOutHard,
        );
        return;
      }
      final supported = await _appLock.supportsDeviceAuthentication();
      final biometric =
          !widget.preferences.appLockBiometricOnly ||
          await _appLock.supportsBiometrics();
      if (!mounted || !context.mounted) return;
      final l10n = AppLocalizations.of(context);
      setState(
        () => _lockError = !supported
            ? l10n.securityPasscodeUnavailable
            : !biometric
            ? l10n.securityBiometricUnavailable
            : null,
      );
      return;
    }
    unawaited(widget.preferences.setAppLockClosed(false));
    // The grace runs from the moment the lock opened. Without this, an
    // unlock that took longer than the grace period would be undone by the
    // resume that follows the prompt closing.
    unawaited(widget.preferences.setAppLockLeftAt(DateTime.now()));
    unawaited(widget.widgets?.refresh());
    if (mounted) setState(() => _locked = false);
    // And the gate coming down is the other. An unlocked app in the
    // foreground is the user's own screen to photograph.
    _applyWindowSecrecy();
  }

  /// What the status and navigation bar icons were last told to be.
  ///
  /// The same shape as [_secureWindow], and for the same reason: this is a
  /// platform call, `build` runs for a hundred reasons, and repeating it is
  /// a channel round trip to say what was already said.
  Brightness? _barIcons;

  /// Paints the system bars' icons for *Nex's* theme, not the platform's.
  ///
  /// Android picks light or dark status bar icons from the system's own
  /// theme, and an app is expected to say otherwise for itself. Nex never
  /// did, so a phone in dark mode running Nex in light mode drew white icons
  /// on a white header: the clock, the battery and the signal bars simply
  /// disappeared. The reverse disappeared too, on a light phone with Nex in
  /// dark.
  ///
  /// Both bars, because edge-to-edge means the gesture bar sits on the app's
  /// own background as well.
  void _applyOverlayStyle(BuildContext context, ThemeMode mode) {
    final dark = switch (mode) {
      ThemeMode.dark => true,
      ThemeMode.light => false,
      ThemeMode.system =>
        MediaQuery.platformBrightnessOf(context) == Brightness.dark,
    };
    // The *icons*, not the background: on a dark app the icons are light.
    final icons = dark ? Brightness.light : Brightness.dark;
    if (_barIcons == icons) return;
    _barIcons = icons;
    SystemChrome.setSystemUIOverlayStyle(
      SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: icons,
        // iOS reads the *background* it is drawn over rather than the icons.
        statusBarBrightness: dark ? Brightness.dark : Brightness.light,
        systemNavigationBarColor: Colors.transparent,
        systemNavigationBarIconBrightness: icons,
        systemNavigationBarContrastEnforced: false,
      ),
    );
  }

  // Keep the same themes across changes to layout, scale and lock state.
  // Recreating their extensions can start a theme tween and invalidate
  // every Theme.of consumer on every frame of an unrelated transition.
  Object? _lightInputs;
  Object? _darkInputs;
  ThemeData? _light;
  ThemeData? _dark;
  bool? _lastRemindersPersian;

  @override
  Widget build(BuildContext context) {
    // Also refreshed directly when haptics changes, without rebuilding themes.
    nexHapticsEnabled = widget.preferences.haptics;
    final prefs = widget.preferences;
    // Persian is set in Vazirmatn, everything else in Inter. Following the
    // chosen locale rather than the note's own script is deliberate: this is
    // the interface's face, and a Persian note inside an English UI keeps its
    // direction (see NexTextSurface) without dragging the whole chrome with it.
    final font = nexFontFor(prefs.locale ?? nexSystemLocale(context));
    final accentSeed = nexParseTagColor(prefs.accentSeed);
    final preset = prefs.effectiveThemePreset;
    final texture = nexThemeTexture(preset);
    // Scaffolds see through to the app's background whenever it shows
    // anything: glass, a pattern, or a theme's motif along the bottom.
    final transparentScaffold =
        prefs.effectiveLiquidGlass ||
        prefs.backgroundPattern != NexBackgroundPattern.plain ||
        texture != NexThemeTexture.none;
    final night = prefs.appearanceMode == NexAppearanceMode.night;
    final mode = prefs.themeMode;
    final lightInputs = (
      preset,
      accentSeed,
      prefs.comfortMode,
      prefs.effectiveLiquidGlass,
      transparentScaffold,
      font,
    );
    final darkInputs = (
      preset,
      accentSeed,
      prefs.comfortMode,
      prefs.effectiveLiquidGlass,
      transparentScaffold,
      font,
      night,
    );
    ThemeData make(NexAppearanceMode appearance) => nexThemeForAppearance(
      appearance,
      preset: preset,
      accent: accentSeed,
      comfortMode: prefs.comfortMode,
      liquidGlass: prefs.effectiveLiquidGlass,
      transparentScaffold: transparentScaffold,
      fontFamily: font,
    );
    if ((mode != ThemeMode.dark || _light == null) &&
        lightInputs != _lightInputs) {
      _light = make(NexAppearanceMode.light);
      _lightInputs = lightInputs;
    }
    if ((mode != ThemeMode.light || _dark == null) &&
        darkInputs != _darkInputs) {
      _dark = make(night ? NexAppearanceMode.night : NexAppearanceMode.dark);
      _darkInputs = darkInputs;
    }
    _applyOverlayStyle(context, mode);
    return MaterialApp(
      scaffoldMessengerKey: _messengerKey,
      // The timeline listens on this to know when it has been covered and
      // uncovered again — which is what "you have seen that reminder" means.
      navigatorKey: _desktopNav.navigatorKey,
      navigatorObservers: [nexRouteObserver, _desktopNav],
      onGenerateTitle: (context) => AppLocalizations.of(context).appTitle,
      debugShowCheckedModeBanner: false,
      locale: prefs.locale,
      themeMode: mode,
      // NexThemeReveal owns this transition. Install the destination once:
      // tweening ThemeData underneath invalidates every Theme.of dependency
      // and the texture cache on every frame of the reveal.
      themeAnimationStyle: AnimationStyle.noAnimation,
      theme: _light!,
      darkTheme: _dark!,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      builder: (context, child) {
        final persian = Localizations.localeOf(context).languageCode == 'fa';
        if (_lastRemindersPersian != persian) {
          _lastRemindersPersian = persian;
          // Android's notification settings name the channels in the app's
          // language, not English whatever it is set to (LOC-06).
          unawaited(widget.services.reminders.useLanguage(persian: persian));
        }
        final resolvedAppearance = prefs.appearanceMode.resolve(
          prefs.themeMode == ThemeMode.system
              ? MediaQuery.platformBrightnessOf(context)
              : Brightness.light,
        );
        // Built once outside MediaQuery.of so keyboard viewInsets frames
        // rebuild only the thin _UiScaleMediaQuery leaf, never the root chrome.
        final appShell = NexModuleCalendar(
          solar: prefs.solarCalendar,
          child: Shortcuts(
            shortcuts: const {
              SingleActivator(LogicalKeyboardKey.keyN, control: true):
                  _CaptureIntent(),
              SingleActivator(LogicalKeyboardKey.keyF, control: true):
                  _SearchIntent(),
            },
            child: Actions(
              actions: {
                _CaptureIntent: CallbackAction<_CaptureIntent>(
                  onInvoke: (_) {
                    if (!_locked && !_desktopNav.covered) {
                      timelineKey.currentState?.openCapture();
                    }
                    return null;
                  },
                ),
                // Reveals the field on the timeline rather than pushing a
                // screen: search is one surface now, and Ctrl+F should land on
                // the same one the pull-down does.
                _SearchIntent: CallbackAction<_SearchIntent>(
                  onInvoke: (_) => timelineKey.currentState?.revealSearch(),
                ),
              },
              // A bare Scaffold above the Navigator, not inside it. Every
              // screen's own Scaffold is nested under this one, and
              // ScaffoldMessenger shows a SnackBar on only the root of a
              // nested set — so toasts now paint above whatever the
              // Navigator is showing, dialog or bottom sheet included,
              // instead of being scoped to whichever page happened to be
              // underneath when they were raised.
              child: NexKeyboardDismisser(
                // Above the Navigator, so every page, dialog and sheet
                // gets the same rule: the field being typed in stays
                // above the keyboard.
                child: NexFocusReveal(
                  child: Stack(
                    children: [
                      Scaffold(
                        backgroundColor: Colors.transparent,
                        resizeToAvoidBottomInset: false,
                        body: ExcludeSemantics(
                          excluding: _locked,
                          child: IgnorePointer(
                            ignoring: _locked,
                            child: FocusTraversalGroup(
                              child: NexDesktopShell(
                                nav: _desktopNav,
                                services: widget.services,
                                preferences: prefs,
                                timelineKey: timelineKey,
                                updates: _updates,
                                // Nex uses no Hero widgets (every FAB sets
                                // heroTag: null). Suppressing MaterialApp's
                                // default HeroController removes its offstage
                                // Frame-1 measurement pass and full-tree hero
                                // walk on every NexPageRoute push.
                                child: HeroControllerScope.none(child: child!),
                              ),
                            ),
                          ),
                        ),
                      ),
                      if (_locked)
                        Positioned.fill(
                          child: AppLockGate(
                            busy: _unlocking,
                            error: _lockError,
                            onSettings: () =>
                                unawaited(_appLock.openDeviceSecurity()),
                            onUnlock: () => unawaited(_unlock()),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
        // A change of look opens out from the tap that asked for it.
        return NexThemeReveal(
          signature: (
            resolvedAppearance,
            prefs.effectiveThemePreset,
            prefs.accentSeed,
            prefs.backgroundPattern,
            prefs.effectiveLiquidGlass,
          ),
          child: NexSmoothnessLabScope(
            preferences: prefs,
            child: NexCardAppearanceScope(
              appearance: prefs.cardAppearance,
              child: NexCardDensityScope(
                density: prefs.cardDensity,
                child: NexAppBackground(
                  pattern: prefs.backgroundPattern,
                  texture: texture,
                  textureOpacityScale:
                      prefs.appearanceMode == NexAppearanceMode.night ? 0.6 : 1,
                  child: _UiScaleMediaQuery(
                    uiScale: prefs.uiScale,
                    child: appShell,
                  ),
                ),
              ),
            ),
          ),
        );
      },
      // Swapped rather than pushed: onboarding is not a screen you can come
      // back from, and a route stacked over the timeline would leave the
      // system back gesture skipping past it into an app that has not been
      // told the user's name yet. Finishing writes the preference, which
      // notifies, which rebuilds this — see [_refresh].
      home: prefs.onboardingComplete
          ? TimelineScreen(
              key: timelineKey,
              services: widget.services,
              preferences: prefs,
              osCapture: widget.osCapture,
              updates: _updates,
              // So a freshly written recap reaches the home screen. Notes
              // get there on their own — the bridge watches the timeline
              // stream — but the recap is filed without notifying anyone.
              widgets: widget.widgets,
              // The gate lives here, so closing it does too. The timeline
              // only has to offer the button.
              onLock: _lock,
              locked: _locked,
            )
          : OnboardingScreen(preferences: prefs),
    );
  }
}

class _CaptureIntent extends Intent {
  const _CaptureIntent();
}

class _SearchIntent extends Intent {
  const _SearchIntent();
}

/// Keeps broad [MediaQuery.of] dependencies (notably keyboard `viewInsets`
/// animations) isolated below [NexThemeReveal] and [NexAppBackground] so the
/// root chrome is not rebuilt on every keyboard frame.
class _UiScaleMediaQuery extends StatelessWidget {
  const _UiScaleMediaQuery({required this.uiScale, required this.child});

  final double uiScale;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    return MediaQuery(
      data: media.copyWith(
        disableAnimations: media.disableAnimations,
        textScaler: NexUiTextScaler(
          media.textScaler,
          // A mouse needs less than a thumb: type is a tenth smaller in a wide
          // window, on top of the size chosen.
          uiScale * (nexWideWindow(media.size.width) ? 0.9 : 1),
        ),
      ),
      child: child,
    );
  }
}
