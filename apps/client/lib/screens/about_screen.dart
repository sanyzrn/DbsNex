import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:nex_ui/nex_ui.dart';

import '../app_version.dart';
import 'guide_screen.dart';
import '../l10n/app_localizations.dart';
import '../platform/crash_reporter.dart';
import '../platform/feedback_service.dart';
import '../platform/nex_preferences.dart';
import '../widgets/nex_brand.dart';
import '../platform/nex_services.dart';
import '../platform/sharing.dart';
import '../widgets/feature_label.dart';
import '../widgets/feedback_sheet.dart';
import '../widgets/nex_banner.dart';
import 'smoothness_lab_screen.dart';
import 'update_sheet.dart';
import 'whats_new_screen.dart';

const _websiteUrl = 'https://DbsStudio.ir';
const _appPageUrl = 'https://DbsStudio.ir/nex/';

class AboutScreen extends StatelessWidget {
  const AboutScreen({
    super.key,
    required this.services,
    required this.preferences,
    this.onMeasureSmoothness,
    this.onMeasureMotion,
  });

  final NexServices services;
  final NexPreferences preferences;
  final VoidCallback? onMeasureSmoothness;
  final ValueChanged<NexMotionDiagnostic>? onMeasureMotion;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Scaffold(
      appBar: NexAppBar(title: Text(l10n.about)),
      body: NexScrollFrame(
        child: ListView(
          padding: EdgeInsets.only(
            bottom: NexSpacing.xl + nexBottomInset(context),
          ),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                NexSpacing.lg,
                NexSpacing.lg,
                NexSpacing.lg,
                NexSpacing.md,
              ),
              child: Column(
                children: [
                  ColorFiltered(
                    colorFilter: nexAccentLogoFilter(
                      // The artwork's own ink, measured from the two images.
                      ink: theme.brightness == Brightness.dark
                          ? const Color(0xFFF4F5F5)
                          : const Color(0xFF231F20),
                      accent: theme.colorScheme.primary,
                    ),
                    child: Image.asset(
                      theme.brightness == Brightness.dark
                          ? 'assets/branding/text_logo_dark.png'
                          : 'assets/branding/text_logo_light.png',
                      width: 160,
                      // 1024px artwork shown at 160 logical.
                      cacheWidth: 480,
                      semanticLabel: 'Nex',
                    ),
                  ),
                  const SizedBox(height: NexSpacing.xs),
                  Text(
                    '${l10n.version} $nexAppVersion',
                    style: theme.textTheme.bodySmall,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: NexSpacing.md),
                  Text(
                    l10n.emptyPromise,
                    style: theme.textTheme.bodyLarge,
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: NexSpacing.lg),
              child: FilledButton.tonalIcon(
                onPressed: () => UpdateSheet.show(context),
                icon: const Icon(Icons.system_update_outlined),
                label: Text(l10n.checkForUpdate),
              ),
            ),
            const SizedBox(height: NexSpacing.lg),
            // Three cards, as on every settings page: what Nex is, who makes
            // it, and where your notes are and what happens to them.
            _Group(
              children: [
                _Heading(l10n.capabilities),
                _Bullet(
                  icon: Icons.bolt_outlined,
                  text: l10n.capabilityCapture,
                ),
                _Bullet(icon: Icons.search, text: l10n.capabilitySearch),
                _Bullet(
                  icon: Icons.wifi_off_outlined,
                  text: l10n.capabilityOffline,
                ),
                _Bullet(
                  icon: Icons.ios_share_outlined,
                  text: l10n.capabilityExport,
                ),
                const SizedBox(height: NexSpacing.sm),
              ],
            ),
            _Group(
              divided: true,
              children: [
                _WhatsNewTile(preferences: preferences),
                _MadeByTile(
                  preferences: preferences,
                  onMeasure: onMeasureSmoothness,
                  onMeasureMotion: onMeasureMotion,
                ),
                _LinkTile(
                  icon: Icons.language,
                  title: l10n.website,
                  subtitle: 'DbsStudio.ir',
                  url: _websiteUrl,
                  copiedLabel: l10n.copied,
                  copyTooltip: l10n.copy,
                ),
                _LinkTile(
                  icon: Icons.auto_awesome_outlined,
                  title: nexLabel(
                    context,
                    'Nex home page — news, downloads and help',
                    'صفحهٔ Nex — تازه‌ها، دانلود و راهنما',
                  ),
                  subtitle: 'DbsStudio.ir/nex',
                  url: _appPageUrl,
                  copiedLabel: l10n.copied,
                  copyTooltip: l10n.copy,
                ),
                ListTile(
                  leading: const Icon(Icons.feedback_outlined),
                  title: Text(l10n.sendFeedback),
                  subtitle: Text(l10n.sendFeedbackSubtitle),
                  onTap: () async {
                    final service = FeedbackService(preferences: preferences);
                    await FeedbackSheet.show(context, service: service);
                    service.close();
                  },
                ),
              ],
            ),
            _Group(
              divided: true,
              children: [
                ListTile(
                  leading: const Icon(Icons.folder_outlined),
                  title: Text(l10n.localFirstTitle),
                  subtitle: Text(l10n.localFirstBody(services.dbPath)),
                  trailing: IconButton(
                    tooltip: l10n.copyPath,
                    onPressed: () =>
                        Clipboard.setData(ClipboardData(text: services.dbPath)),
                    icon: const Icon(Icons.copy),
                  ),
                ),
                ListTile(
                  leading: const Icon(Icons.notifications_off_outlined),
                  title: Text(l10n.silenceTitle),
                  subtitle: Text(l10n.silenceBody),
                ),
                ListTile(
                  leading: const Icon(Icons.lock_outline),
                  title: Text(l10n.privacyPolicy),
                  subtitle: Text(l10n.privacyBody),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => GuideScreen.show(context, privacy: true),
                ),
                ListTile(
                  leading: const Icon(Icons.bug_report_outlined),
                  title: Text(l10n.shareDiagnostics),
                  subtitle: Text(l10n.shareDiagnosticsBody),
                  onTap: () async {
                    final log = await NexCrashLog.open();
                    await log.flush();
                    if (!log.file.existsSync()) {
                      if (!context.mounted) return;
                      nexShowBanner(context, message: l10n.noDiagnosticsYet);
                      return;
                    }
                    await log.file.writeAsString(
                      NexCrashLog.redact(await log.file.readAsString()),
                    );
                    await nexSendFileOut(
                      log.file.path,
                      suggestedName: 'nex-diagnostics.txt',
                      mimeType: 'text/plain',
                    );
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.article_outlined),
                  title: Text(l10n.openSourceLicenses),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => showLicensePage(
                    context: context,
                    applicationName: 'Nex',
                    applicationVersion: nexAppVersion,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// The developer diagnostic is intentionally absent from the normal settings
/// and search. Five successive activations of the existing credit open it.
class _MadeByTile extends StatefulWidget {
  const _MadeByTile({
    required this.preferences,
    this.onMeasure,
    this.onMeasureMotion,
  });

  final NexPreferences preferences;
  final VoidCallback? onMeasure;
  final ValueChanged<NexMotionDiagnostic>? onMeasureMotion;

  @override
  State<_MadeByTile> createState() => _MadeByTileState();
}

class _MadeByTileState extends State<_MadeByTile> {
  Timer? _reset;
  int _taps = 0;
  bool _opening = false;

  void _clearTaps() {
    _reset?.cancel();
    _reset = null;
    _taps = 0;
  }

  Future<void> _activate() async {
    if (_opening) return;
    _reset?.cancel();
    if (++_taps < 5) {
      // Reset the sequence after a gap; this is not an animation timer.
      _reset = Timer(const Duration(seconds: 2), _clearTaps);
      return;
    }
    _clearTaps();
    _opening = true;
    try {
      await Navigator.of(context).push<void>(
        NexPageRoute<void>(
          builder: (_) => SmoothnessLabScreen(
            preferences: widget.preferences,
            onMeasure: widget.onMeasure,
            onMeasureMotion: widget.onMeasureMotion,
          ),
        ),
      );
    } finally {
      _opening = false;
    }
  }

  @override
  void dispose() {
    _clearTaps();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListTile(
    key: const ValueKey('about-made-by'),
    leading: const Icon(Icons.business_outlined),
    title: Text(AppLocalizations.of(context).madeBy),
    subtitle: const Text('DbsStudio'),
    onTap: _activate,
  );
}

/// "What's new" (2.3.1): the whole changelog, a page of its own. Marked
/// **New** until it has been opened on this version.
class _WhatsNewTile extends StatefulWidget {
  const _WhatsNewTile({required this.preferences});

  final NexPreferences preferences;

  @override
  State<_WhatsNewTile> createState() => _WhatsNewTileState();
}

class _WhatsNewTileState extends State<_WhatsNewTile> {
  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final unseen = widget.preferences.whatsNewSeen != nexAppVersion;
    return ListTile(
      key: const ValueKey('about-whats-new'),
      leading: const Icon(Icons.new_releases_outlined),
      title: Text(l10n.whatsNewTitle),
      subtitle: Text(l10n.whatsNewAbout),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (unseen)
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: NexSpacing.sm,
                vertical: 2,
              ),
              decoration: BoxDecoration(
                color: scheme.primary,
                borderRadius: BorderRadius.circular(NexRadius.pill),
              ),
              child: Text(
                l10n.whatsNewBadge,
                style: Theme.of(context).textTheme.labelSmall
                    ?.copyWith(color: scheme.onPrimary),
              ),
            ),
          const Icon(Icons.chevron_right),
        ],
      ),
      onTap: () async {
        await WhatsNewScreen.show(context, widget.preferences);
        if (mounted) setState(() {});
      },
    );
  }
}

/// A rounded card holding one group of the page, with hairlines between its
/// rows when [divided].
class _Group extends StatelessWidget {
  const _Group({required this.children, this.divided = false});

  final List<Widget> children;
  final bool divided;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        NexSpacing.md,
        0,
        NexSpacing.md,
        NexSpacing.sm,
      ),
      child: Material(
        color: scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(NexRadius.lg),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < children.length; i++) ...[
              if (divided && i > 0)
                Divider(height: 1, indent: 56, color: scheme.outlineVariant),
              children[i],
            ],
          ],
        ),
      ),
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(
      NexSpacing.md,
      NexSpacing.md,
      NexSpacing.md,
      NexSpacing.xs,
    ),
    child: Text(text, style: Theme.of(context).textTheme.bodySmall),
  );
}

class _Bullet extends StatelessWidget {
  const _Bullet({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: NexSpacing.md,
        vertical: NexSpacing.xs,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: theme.colorScheme.secondary),
          const SizedBox(width: NexSpacing.contentGap),
          Expanded(child: Text(text, style: theme.textTheme.bodyMedium)),
        ],
      ),
    );
  }
}

/// A link the user can copy.
///
/// Deliberately not a launcher: opening a browser is the one thing this app
/// does not need a network permission for, and copying works identically on
/// every target Nex ships to.
class _LinkTile extends StatelessWidget {
  const _LinkTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.url,
    required this.copiedLabel,
    required this.copyTooltip,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final String url;
  final String copiedLabel;
  final String copyTooltip;

  @override
  Widget build(BuildContext context) => ListTile(
    leading: Icon(icon),
    title: Text(title),
    subtitle: Text(subtitle),
    // Tap opens it; the copy button copies it. Both were copying, which made
    // the row look broken to anyone who tapped a link expecting a link — and
    // left the icon beside it apparently doing nothing different.
    trailing: IconButton(
      tooltip: copyTooltip,
      icon: const Icon(Icons.copy),
      onPressed: () async {
        await Clipboard.setData(ClipboardData(text: url));
        if (!context.mounted) return;
        nexShowBanner(context, message: copiedLabel);
      },
    ),
    onTap: () async {
      final opened = await launchUrl(
        Uri.parse(url),
        mode: LaunchMode.externalApplication,
      ).catchError((_) => false);
      if (opened || !context.mounted) return;
      // No browser, or the platform refused. Falling back to the clipboard
      // means the address is still in reach rather than the tap doing
      // nothing at all.
      await Clipboard.setData(ClipboardData(text: url));
      if (!context.mounted) return;
      nexShowBanner(context, message: copiedLabel);
    },
  );
}

/// Repaints the logo's brand blue — the x, its dot and «AI» — in the app's
/// accent, and leaves its ink alone (2.8.1).
///
/// The artwork has two colours: an ink that is grey (red equals blue) and
/// the brand blue (no red, nearly full blue). So "blue minus red" is 0 on
/// the ink and on transparent edges and 1 on the blue, and one colour matrix
/// can mix from the ink to the accent along it — no second set of images to
/// draw and keep in step with every palette.
@visibleForTesting
ColorFilter nexAccentLogoFilter({required Color ink, required Color accent}) {
  // How blue the brand blue is above its red: the matrix's full step.
  final step = (NexBrand.blue.b - NexBrand.blue.r);
  List<double> row(double from, double to) {
    final k = (to - from) / step;
    return [-k, 0, k, 0, from * 255];
  }

  return ColorFilter.matrix([
    ...row(ink.r, accent.r),
    ...row(ink.g, accent.g),
    ...row(ink.b, accent.b),
    0,
    0,
    0,
    1,
    0,
  ]);
}
