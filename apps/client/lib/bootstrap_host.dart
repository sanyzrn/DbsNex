import 'platform/crash_reporter.dart';

import 'dart:async';
import 'dart:isolate';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:nex_core/nex_core.dart' show nexDigits;
import 'package:nex_data/nex_data.dart';
import 'package:nex_ui/nex_ui.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'app.dart';
import 'app_version.dart';
import 'l10n/app_localizations.dart';
import 'platform/article_store.dart';
import 'platform/export_cache.dart';
import 'platform/following_store.dart';
import 'platform/metrics.dart';
import 'platform/app_lock.dart';
import 'platform/nex_preferences.dart';
import 'platform/nex_services.dart';
import 'platform/db_worker_error.dart';
import 'platform/nex_widget.dart';
import 'platform/os_capture_bridge.dart';
import 'platform/share_window.dart';
import 'restart_scope.dart';
import 'widgets/nex_banner.dart';
import 'widgets/nex_splash.dart';

class NexBootstrapHost extends StatefulWidget {
  const NexBootstrapHost({super.key, this.load});

  /// Test seam for replacing a service graph without OS bootstrap plugins.
  @visibleForTesting
  final Future<NexBootstrapSession> Function()? load;

  @override
  State<NexBootstrapHost> createState() => _NexBootstrapHostState();
}

/// How long the opening sequence is kept on screen when it is played in full.
///
/// Only on the first launch of a version (2.6.23). It used to be every launch:
/// two seconds between tapping the icon — or the capture widget — and being
/// able to write, in an app whose promise is that capture never waits. An
/// everyday launch now opens the moment the library is ready; see
/// [NexSplashIntro.whenSlow] for what it shows meanwhile.
///
/// When it does apply it never adds latency beyond itself: it races the real
/// work against a timer and waits for whichever finishes last. Long enough for
/// the sequence to finish, with a moment on its last frame.
const _fullIntroDuration = Duration(milliseconds: 2000);

class _NexBootstrapHostState extends State<NexBootstrapHost> {
  late Future<NexBootstrapSession> _future;
  NexBootstrapSession? _ready;
  int _generation = 0;

  /// Whether this launch is the invisible window a share arrives through.
  ///
  /// Asked once, before anything is drawn, because the answer decides whether
  /// anything is drawn at all — see [build]. Null until the platform has
  /// answered, which is a third state and not a default: painting the wordmark
  /// while the question is outstanding is the one frame this exists to avoid.
  /// [NexShareWindow.rememberSilent] shares the answer with the orientation
  /// lock, which asked it before `runApp`: one launch, one round trip.
  late final Future<bool> _silentFuture = NexShareWindow.rememberSilent();
  bool? _silent;
  bool _showShareUi = false;

  /// Whether the splash plays its sequence at once, only if opening is slow,
  /// or has not been told yet. The test seam has no bootstrap to decide it.
  late NexSplashIntro _intro = widget.load == null
      ? NexSplashIntro.pending
      : NexSplashIntro.play;

  @override
  void initState() {
    super.initState();
    // Started here rather than lazily from `build`. The silent share window
    // never builds anything at all, and the note still has to be written: a
    // `late` field initialised on first read would simply never run there.
    _future = _load();
    unawaited(
      _silentFuture.then((value) {
        if (mounted) setState(() => _silent = value);
      }),
    );
  }

  Future<NexBootstrapSession> _load() async =>
      _ready = await (widget.load?.call() ?? _start());

  Future<NexBootstrapSession> _start() async {
    final silent = await _silentFuture;
    final opened = Stopwatch()..start();
    final preferences = await NexPreferences.load();
    // The opening sequence is an introduction, and it is played as one: in
    // full the first time a version runs, never as a toll on every launch
    // after it. A window that never draws has nothing to introduce.
    final fullIntro = !silent && preferences.introSeen != nexAppVersion;
    if (!silent && mounted) {
      setState(
        () =>
            _intro = fullIntro ? NexSplashIntro.play : NexSplashIntro.whenSlow,
      );
    }
    final remaining = _fullIntroDuration - opened.elapsed;
    final delay = fullIntro && remaining > Duration.zero
        ? Future<void>.delayed(remaining)
        : Future<void>.value();
    final services = await NexServices.bootstrap(
      preferences: preferences,
      recoverDrafts: !silent,
    );
    // Everything below runs against a live service graph. Anything that
    // throws from here would hand "Try again" a host whose old worker still
    // holds the database — so a failure tears the session down before it
    // becomes the error screen the retry starts from.
    try {
      return _ready = await _finishOpen(
        services,
        preferences,
        silent: silent,
        delay: delay,
        fullIntro: fullIntro,
      );
    } on Object {
      await _teardown(NexBootstrapSession(preferences, services));
      _ready = null;
      rethrow;
    }
  }

  /// The half of opening that runs once the service graph exists: the parts
  /// of [_start] whose failure must not leak that graph.
  Future<NexBootstrapSession> _finishOpen(
    NexServices services,
    NexPreferences preferences, {
    required bool silent,
    required Future<void> delay,
    required bool fullIntro,
  }) async {
    services.applyAiPreferences(preferences);
    // A share's invisible window is not a launch anyone waited through, so it
    // is neither timed nor counted as a session.
    if (!silent) {
      try {
        final metrics = await NexMetrics.open(
          enabled: preferences.metricsEnabled,
        );
        // A restart that gets this far hands the previous instance over:
        // its write timer and its error hooks would otherwise run on beside
        // this one — every restart chaining another link onto the global
        // error handlers, and two instances interleaving writes into one
        // file.
        NexMetrics.shared.dispose();
        NexMetrics.shared = metrics;
        metrics
          ..installErrorHook()
          ..recordLaunchReady()
          ..beginSession();
      } catch (_) {
        // Measuring is never a reason for the app not to open.
      }
    }

    final bridge = OsCaptureBridge(services, silentShareWindow: silent);
    if (silent) {
      bridge.onDuplicateLink = () {
        if (mounted && !_showShareUi) setState(() => _showShareUi = true);
      };
    }
    NexWidgetBridge? widgets;
    // A share that fails must not look like a library that will not open.
    //
    // `start()` drains whatever the OS queued, and draining it means running
    // the capture. Anything that throws in there — reported as an
    // out-of-memory while finishing a two-gigabyte video share — used to
    // propagate straight out of here, so the app opened on "Nex could not
    // open your local library. Your files were not changed", and offered
    // Restore backup as the way out. The library was never touched, and
    // restoring one over it is the single worst thing that screen could have
    // talked someone into.
    //
    // The share is lost either way; what changes is that the app opens, and
    // the reason is written where "Share diagnostics" will find it.
    //
    // The try around the rest of opening is the same rule one level up: the
    // bridges hold listeners and subscriptions, and a failure past this point
    // takes them with it rather than leaving them attached to a session the
    // caller is about to throw away.
    try {
      try {
        await bridge.start();
      } catch (error) {
        unawaited(
          NexServices.noteDiagnostic(
            'shared capture failed: ${error.runtimeType}',
          ),
        );
      }

      // What the home-screen widgets read. Started after the share above, so
      // that a share which launched the app is already in the library when the
      // first snapshot is written — and before the silent window closes, since
      // that window's whole run is these few lines.
      //
      // Its failures are swallowed inside it: a widget that cannot refresh is
      // an absence on a home screen, never a reason for the app not to open.
      // Settle where the lock stands before the first snapshot is written.
      // The gate reaches the same answer a frame later, but the widget's file
      // is written here — and a locked library whose notes sat in it until the
      // first frame would be a lock with a hole in it.
      await preferences.setAppLockClosed(nexLockClosedOnLaunch(preferences));
      if (preferences.appLockClosed) NexMetrics.shared.skipTimeline();
      widgets = NexWidgetBridge(services: services, preferences: preferences);
      try {
        await widgets.start();
      } catch (error) {
        unawaited(
          NexServices.noteDiagnostic(
            'widget snapshot failed: ${error.runtimeType}',
          ),
        );
      }

      if (silent) {
        bridge.onSettled = () => _closeSilently(bridge, preferences);
        await bridge.drain();
        await _closeSilently(bridge, preferences);
      }

      // The notification plugin is otherwise brought up lazily, by the first
      // reminder set. On a cold launch from a tapped reminder nothing had set
      // one yet, so the tap's note was never read and the timeline opened with
      // no idea where to point: no scroll, no blink, after the splash. Asked
      // here, during the splash, so the answer is waiting when the timeline
      // asks for it. It shows no prompt; failures are its own to record.
      if (!silent) {
        try {
          await services.reminders.initialise();
        } catch (_) {}
      }

      await delay;
      if (fullIntro) unawaited(preferences.setIntroSeen(nexAppVersion));
      return NexBootstrapSession(preferences, services, bridge, widgets);
    } on Object {
      widgets?.dispose();
      bridge.dispose();
      rethrow;
    }
  }

  /// Says what became of the share and takes the window down.
  ///
  /// The whole of what a person sees when they share into Nex: a toast, over
  /// the app they were already using. There is no screen to put a banner on
  /// here and deliberately so — see [NexShareWindow].
  ///
  /// The localisations are loaded directly rather than read off a
  /// `BuildContext`, because this runs during bootstrap and there is no
  /// context, and never will be one on this path. The locale is Nex's own
  /// setting when there is one: the platform would otherwise answer the
  /// device's, which is a different question.
  Future<void> _closeSilently(
    OsCaptureBridge bridge,
    NexPreferences preferences,
  ) async {
    if (bridge.duplicateLinkNoteId != null || bridge.openedExistingLink) return;
    final refused = bridge.pendingRejection;
    if (refused == null && !bridge.handledLaunchShare && !bridge.shareFailed) {
      // Nothing arrived. Nothing to say, and nothing to keep the window open
      // for either — an empty message still closes it.
      await NexShareWindow.done('');
      return;
    }
    final l10n = await AppLocalizations.delegate.load(
      _messageLocale(preferences),
    );
    final message = bridge.shareFailed
        ? l10n.captureFailed
        : refused == null
        ? l10n.shareSaved
        : l10n.shareTooLarge(
            refused.filename,
            nexDigits(
              nexFormatBytes(refused.bytes),
              persian: l10n.localeName == 'fa',
            ),
            nexDigits(
              nexFormatBytes(refused.limit),
              persian: l10n.localeName == 'fa',
            ),
          );
    // Only once the platform confirms the window is really going. If it is
    // not — this was the ordinary app after all — the refusal is still owed to
    // the timeline, which reads it with `takeRejection` of its own.
    if (await NexShareWindow.done(message)) bridge.takeRejection();
  }

  /// Which language to say it in: Nex's own setting, or the closest the device
  /// asks for among the ones Nex ships.
  Locale _messageLocale(NexPreferences preferences) {
    final chosen = preferences.locale;
    if (chosen != null) return chosen;
    final asked = WidgetsBinding.instance.platformDispatcher.locales;
    for (final locale in asked) {
      for (final supported in AppLocalizations.supportedLocales) {
        if (supported.languageCode == locale.languageCode) return supported;
      }
    }
    return AppLocalizations.supportedLocales.first;
  }

  /// Teardown is asynchronous now (the worker isolate must be joined). It must
  /// not block the rebuild and must never throw into the widget tree.
  Future<void> _teardown(NexBootstrapSession? target) async {
    if (target == null) return;
    // The session that is going away took the global metrics instance with
    // it: released here so its timer and error hooks cannot outlive the
    // service graph they measured. The next load opens a fresh one.
    NexMetrics.shared.dispose();
    NexMetrics.shared = NexMetrics.off();
    target.bridge?.dispose();
    target.widgets?.dispose();
    try {
      await target.services.dispose();
    } catch (_) {}
    target.preferences.dispose();
  }

  Future<NexBootstrapSession> _replace(NexBootstrapSession? previous) async {
    // Remove the old Navigator/listeners before closing their service graph.
    await WidgetsBinding.instance.endOfFrame;
    await _teardown(previous);
    // The host can be unmounted while that frame was waited out (a test
    // taking the tree down, hot restart). Loading now would build a whole
    // service graph — isolate included — that nobody will ever dispose, so
    // the answer is no session at all: a future that never lands, into a
    // tree that no longer asks.
    if (!mounted) return Completer<NexBootstrapSession>().future;
    return _load();
  }

  void _restart() {
    final previous = _ready;
    _ready = null;
    setState(() {
      // A restart is a launch like any other: undecided until it is asked.
      if (widget.load == null) _intro = NexSplashIntro.pending;
      _generation++;
      _future = _replace(previous);
    });
  }

  @override
  void dispose() {
    unawaited(_teardown(_ready));
    _ready = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Nothing, until the platform has said which kind of window this is — and
    // nothing for an ordinary Share. A duplicate needs a choice. A share is received behind
    // whatever app the person was using, and a single frame of Nex painted
    // over it is the whole of what this avoids. The unresolved case is the
    // same answer: two frames of nothing on an ordinary launch sit under
    // Android's own starting window and are never seen.
    if (_silent == null || (_silent == true && !_showShareUi)) {
      return const SizedBox.shrink();
    }
    return _app();
  }

  Widget _app() => FutureBuilder<NexBootstrapSession>(
    // FutureBuilder otherwise retains the old data during a new future.
    // A restore must remove every route/listener tied to the closed graph.
    key: ValueKey(_generation),
    future: _future,
    builder: (context, snapshot) {
      if (snapshot.hasData) {
        final value = snapshot.requireData;
        return NexRestartScope(
          restart: _restart,
          child: NexApp(
            key: ObjectKey(value.services),
            services: value.services,
            preferences: value.preferences,
            osCapture: value.bridge,
            widgets: value.widgets,
          ),
        );
      }

      if (snapshot.hasError) {
        return _host(
          child: _OpenFailed(
            error: snapshot.error,
            onRetry: () => setState(() => _future = _load()),
            onRestored: _restart,
          ),
        );
      }

      return _host(
        child: Center(
          child: Builder(
            builder: (context) => Semantics(
              label: AppLocalizations.of(context).opening,
              child: NexSplash(intro: _intro),
            ),
          ),
        ),
      );
    },
  );

  /// The pre-boot shells carry the localization delegates themselves.
  ///
  /// They render before [NexApp] exists, so without this the one screen a user
  /// sees when their library fails to open was permanently English.
  Widget _host({required Widget child}) => MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: nexSoftLightTheme(),
    darkTheme: nexSoftDarkTheme(),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(body: child),
  );
}

class _Wordmark extends StatelessWidget {
  const _Wordmark();

  @override
  Widget build(BuildContext context) => Image.asset(
    Theme.of(context).brightness == Brightness.dark
        ? 'assets/branding/dark_splash.png'
        : 'assets/branding/light_splash.png',
    width: 192,
    // The artwork is 1024px wide; the wordmark shows at 192 logical, and a
    // failure shell has no use for a full-resolution texture.
    cacheWidth: 576,
    semanticLabel: 'Nex',
  );
}

/// The screen a person sees when the library will not open.
///
/// It used to be one sentence and a Try again button — which was honest about
/// the failure but useless against its most common cause, a database file
/// that will not open. The restore path is offered right here because it is
/// the one path that does not need the worker: [NexBackupArchive.restore]
/// works on the files directly, so a corrupt `nex.sqlite` can be replaced
/// with a good `.nexbak` without the app ever having opened. The real error
/// text is shown because "could not open your library" repeated forever with
/// no reason is how a support ticket gets written, not answered.
class _OpenFailed extends StatelessWidget {
  const _OpenFailed({
    required this.error,
    required this.onRetry,
    required this.onRestored,
  });

  /// What bootstrap actually threw.
  final Object? error;

  final VoidCallback onRetry;

  /// Called after a backup was restored over the dead library.
  final VoidCallback onRestored;

  Future<void> _restore(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    final file = await openFile(
      acceptedTypeGroups: const [
        XTypeGroup(label: 'Nex backup', extensions: ['nexbak', 'sqlite']),
      ],
    );
    if (file == null || !context.mounted) return;

    final banner = NexBannerHost.of(context);
    try {
      // Same composition as NexServices.bootstrap computes — this screen
      // exists precisely when no services object does.
      final support = await getApplicationSupportDirectory();
      final dbPath = p.join(support.path, 'nex.sqlite');
      final mediaDir = p.join(support.path, 'media');
      await Isolate.run(
        () => NexBackupArchive.restore(
          liveDbPath: dbPath,
          mediaDir: mediaDir,
          backupFile: file.path,
        ),
      );
      await NexArticleStore(support).clear();
      await NexFollowingStore(support.path).clear();
      try {
        final prefs = await NexPreferences.load();
        if (prefs.textSyncPairing != null ||
            prefs.textSyncLastSuccess != null ||
            prefs.textSyncPairingUnavailable) {
          await prefs.clearTextSyncPairing();
        }
      } catch (_) {
        // Never block recovery restart if stale sync state could not be cleared.
      }
      await discardPickedCopy(file.path, await getTemporaryDirectory());
      onRestored();
    } on Object catch (restoreError) {
      unawaited(NexCrashLog.handled('restore.pick', restoreError));
      banner?.show(
        message: l10n.restoreFailed('$restoreError'),
        kind: NexBannerKind.failed,
      );
    }
  }

  /// A library written by a newer build (DATA-06). It is fine; this app is
  /// the old one. Restoring a backup over it would be the one way to lose
  /// something, so that is not offered.
  bool get _newer =>
      error is NewerLibraryException ||
      (error is DbWorkerException &&
          (error as DbWorkerException).kind == DbFailureKind.newerLibrary);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    if (_newer) {
      return Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Padding(
            padding: const EdgeInsets.all(NexSpacing.lg),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const _Wordmark(),
                const SizedBox(height: NexSpacing.md),
                Text(l10n.libraryNewerVersion, textAlign: TextAlign.center),
              ],
            ),
          ),
        ),
      );
    }
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Padding(
          padding: const EdgeInsets.all(NexSpacing.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const _Wordmark(),
              const SizedBox(height: NexSpacing.md),
              Text(l10n.libraryOpenFailed, textAlign: TextAlign.center),
              if (error != null) ...[
                const SizedBox(height: NexSpacing.sm),
                Text(
                  l10n.libraryOpenDetail('$error'),
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
              const SizedBox(height: NexSpacing.lg),
              FilledButton(onPressed: onRetry, child: Text(l10n.tryAgain)),
              const SizedBox(height: NexSpacing.sm),
              Text(
                l10n.restoreBackupHint,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: NexSpacing.sm),
              OutlinedButton(
                onPressed: () => unawaited(_restore(context)),
                child: Text(l10n.restoreBackup),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class NexBootstrapSession {
  const NexBootstrapSession(
    this.preferences,
    this.services, [
    this.bridge,
    this.widgets,
  ]);

  final NexPreferences preferences;
  final NexServices services;
  final OsCaptureBridge? bridge;
  final NexWidgetBridge? widgets;
}
