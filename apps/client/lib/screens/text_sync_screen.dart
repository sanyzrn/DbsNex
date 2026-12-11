import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:nex_data/nex_data.dart'
    show TextSyncPairingErrorKind, TextSyncPairingException;
import 'package:nex_ui/nex_ui.dart';

import '../l10n/app_localizations.dart';
import '../platform/display_date.dart';
import '../platform/nex_preferences.dart';
import '../platform/nex_services.dart';
import '../widgets/feature_label.dart';
import '../widgets/nex_banner.dart';
import '../widgets/nex_dialog.dart';
import '../widgets/recovery_code.dart';
import '../widgets/settings_group.dart';
import 'backup_screen.dart';

String textSyncTitle(BuildContext context) =>
    nexLabel(context, 'Device sync beta', 'همگام‌سازی آزمایشی دستگاه‌ها');

class TextSyncScreen extends StatefulWidget {
  const TextSyncScreen({
    super.key,
    required this.services,
    required this.preferences,
  });

  final NexServices services;
  final NexPreferences preferences;

  @override
  State<TextSyncScreen> createState() => _TextSyncScreenState();
}

class _TextSyncScreenState extends State<TextSyncScreen> {
  late final _server = TextEditingController(
    text: widget.preferences.textSyncPairing?.server.toString() ?? '',
  );
  final _code = TextEditingController();
  bool _busy = false;
  bool _obscureCode = true;

  String _l(String en, String fa) => nexLabel(context, en, fa);

  void _onInputChanged() {
    if (mounted) setState(() {});
  }

  @override
  void initState() {
    super.initState();
    _server.addListener(_onInputChanged);
    _code.addListener(_onInputChanged);
    unawaited(widget.services.refreshTextSyncStatus());
  }

  @override
  void dispose() {
    _server.removeListener(_onInputChanged);
    _code.removeListener(_onInputChanged);
    _server.dispose();
    _code.dispose();
    super.dispose();
  }

  String _describeSyncError(Object error) {
    if (error is FormatException) {
      return _l(
        'Enter a valid HTTPS server address (for example, https://sync.example.com).',
        'یک نشانی معتبر HTTPS برای سرور وارد کنید (مثلاً https://sync.example.com).',
      );
    }
    if (error is TextSyncPairingException) {
      return switch (error.kind) {
        TextSyncPairingErrorKind.invalidServer => _l(
          'Enter a valid HTTPS server address (for example, https://sync.example.com).',
          'یک نشانی معتبر HTTPS برای سرور وارد کنید (مثلاً https://sync.example.com).',
        ),
        TextSyncPairingErrorKind.invalidOrExpiredCode => _l(
          'Pairing code is invalid, already used, or expired. Generate a fresh code and try again.',
          'کد جفت‌سازی نامعتبر، مصرف‌شده یا منقضی است. کد تازه‌ای بسازید و دوباره تلاش کنید.',
        ),
        TextSyncPairingErrorKind.betaDisabled => _l(
          'Device sync beta is turned off on this server.',
          'همگام‌سازی آزمایشی دستگاه‌ها روی این سرور خاموش است.',
        ),
        TextSyncPairingErrorKind.serverError => _l(
          'The server returned an error (${error.statusCode ?? ''}). Try again shortly.',
          'سرور با خطا پاسخ داد (${error.statusCode ?? ''}). کمی بعد دوباره تلاش کنید.',
        ),
        TextSyncPairingErrorKind.invalidResponse => _l(
          'This server did not return a valid pairing response. Check the server address.',
          'پاسخ سرور برای جفت‌سازی معتبر نبود. نشانی سرور را بررسی کنید.',
        ),
      };
    }
    if (error is SocketException ||
        error is TimeoutException ||
        error is http.ClientException) {
      return _l(
        'Couldn’t reach the server. Check your internet connection and server address.',
        'اتصال به سرور برقرار نشد. اینترنت و نشانی سرور را بررسی کنید.',
      );
    }
    if (error is StateError) {
      final text = error.message;
      if (text.contains('different sync server')) {
        return _l(
          'This library is linked to a different sync server. Use “Use a different server” to switch.',
          'این کتابخانه به سرور دیگری متصل بوده است. برای تغییر، «استفاده از سرور دیگر» را بزنید.',
        );
      }
      if (text.contains('cannot join that library')) {
        return _l(
          'That pairing code belongs to a different library than the one linked to this phone.',
          'این کد جفت‌سازی متعلق به کتابخانهٔ دیگری است، نه کتابخانه‌ای که به این گوشی وصل بوده.',
        );
      }
    }
    return _l(
      'Could not complete the request. Check the server and pairing code.',
      'درخواست انجام نشد. سرور و کد جفت‌سازی را بررسی کنید.',
    );
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
    } catch (error) {
      if (!mounted) return;
      nexShowBanner(
        context,
        message: _describeSyncError(error),
        kind: NexBannerKind.failed,
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pair() => _run(() async {
    try {
      await widget.services.pairTextSync(_server.text, _code.text);
    } finally {
      if (mounted) _code.clear();
    }
  });

  Future<void> _invite() => _run(() async {
    final invite = await widget.services.inviteTextSyncDevice();
    if (!mounted) return;
    final l10n = AppLocalizations.of(context);
    final server = widget.preferences.textSyncPairing?.server.toString() ?? '';
    final expiry = _date(invite.expiresAt);
    await nexShowDialog<void>(
      context: context,
      builder: (context) => NexAlertDialog(
        title: Text(_l('Pair another phone', 'جفت‌سازی گوشی دیگر')),
        content: NexDialogBody(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                _l(
                  'Enter both this server address and one-use code on the other phone. Expires $expiry.',
                  'نشانی سرور و این کد یک‌بارمصرف را در گوشی دیگر وارد کنید. اعتبار تا $expiry.',
                ),
              ),
              const SizedBox(height: NexSpacing.md),
              Text(
                _l('HTTPS server', 'سرور HTTPS'),
                style: Theme.of(context).textTheme.labelMedium,
              ),
              const SizedBox(height: NexSpacing.xs),
              NexRecoveryCode(
                server,
                copyLabel: _l('Copy server address', 'کپی نشانی سرور'),
              ),
              const SizedBox(height: NexSpacing.md),
              Text(
                _l('One-use pairing code', 'کد جفت‌سازی یک‌بارمصرف'),
                style: Theme.of(context).textTheme.labelMedium,
              ),
              const SizedBox(height: NexSpacing.xs),
              NexRecoveryCode(
                invite.code,
                copyLabel: _l('Copy pairing code', 'کپی کد جفت‌سازی'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(l10n.closeLabel),
          ),
        ],
      ),
    );
  });

  Future<void> _disconnect({bool forReconnect = false}) async {
    if (_busy) return;
    final l10n = AppLocalizations.of(context);
    if (!forReconnect) {
      final confirm = await nexShowDialog<bool>(
        context: context,
        builder: (context) => NexAlertDialog(
          title: Text(_l('Disconnect this phone?', 'اتصال این گوشی قطع شود؟')),
          content: NexDialogBody(
            child: Text(
              _l(
                'Sync stops on this phone and its local notes stay here.',
                'همگام‌سازی این گوشی متوقف می‌شود و یادداشت‌هایش همین‌جا می‌مانند.',
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(l10n.cancel),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              style: TextButton.styleFrom(
                foregroundColor: Theme.of(context).colorScheme.error,
              ),
              child: Text(_l('Disconnect', 'قطع اتصال')),
            ),
          ],
        ),
      );
      if (confirm != true || !mounted) return;
    }
    await _run(() async {
      final revoked = await widget.services.disconnectTextSync();
      if (!mounted) return;
      if (forReconnect) {
        nexShowBanner(
          context,
          message: _l(
            'Enter a fresh pairing code from another paired phone or server operator.',
            'یک کد جفت‌سازی تازه از گوشی جفت‌شدهٔ دیگر یا مدیر سرور وارد کنید.',
          ),
        );
        return;
      }
      nexShowBanner(
        context,
        message: revoked
            ? _l('Phone disconnected', 'اتصال گوشی قطع شد')
            : _l(
                'Phone disconnected locally. The server could not confirm revocation.',
                'اتصال در گوشی قطع شد. لغو دسترسی در سرور تأیید نشد.',
              ),
      );
    });
  }

  Future<void> _unlinkServer() async {
    if (_busy) return;
    final l10n = AppLocalizations.of(context);
    final confirm = await nexShowDialog<bool>(
      context: context,
      builder: (context) => NexAlertDialog(
        title: Text(
          _l(
            'Use a different sync server?',
            'استفاده از سرور همگام‌سازی دیگر؟',
          ),
        ),
        content: NexDialogBody(
          child: Text(
            _l(
              'Your local notes stay on this phone. Pairing with a different library can combine its plain text notes with this phone.',
              'یادداشت‌های روی این گوشی می‌مانند. جفت‌سازی با یک کتابخانهٔ دیگر ممکن است یادداشت‌های متنی آن را با این گوشی ترکیب کند.',
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(_l('Switch server', 'تغییر سرور')),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;
    await _run(() async {
      await widget.services.unlinkTextSyncServer();
      if (!mounted) return;
      _server.clear();
    });
  }

  String _date(DateTime at) => nexDisplayDate(
    at,
    solar: widget.preferences.solarCalendar,
    persian: Localizations.localeOf(context).languageCode == 'fa',
    time: true,
  );

  Widget _statusCard(
    BuildContext context, {
    required bool connected,
    required ({TextSyncPhase phase, bool pending, int conflictCopies}) status,
    required DateTime? last,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final services = widget.services;

    final (
      IconData icon,
      Color color,
      String headline,
      String detail,
    ) = !connected
        ? (
            Icons.phonelink_off_outlined,
            scheme.onSurfaceVariant,
            _l('Offline only · not syncing', 'فقط آفلاین · بدون همگام‌سازی'),
            _l(
              'Nex works fully offline. Nothing is uploaded unless you pair this phone.',
              'نکس کاملاً آفلاین کار می‌کند. تا وقتی این گوشی را جفت نکنید، هیچ داده‌ای آپلود نمی‌شود.',
            ),
          )
        : switch (status.phase) {
            TextSyncPhase.idle => (
              Icons.cloud_done_outlined,
              scheme.primary,
              _l('Connected', 'متصل'),
              status.pending
                  ? _l(
                      'Changes waiting to sync',
                      'تغییرات در انتظار همگام‌سازی',
                    )
                  : _l(
                      'All eligible text notes synced',
                      'همهٔ یادداشت‌های متنیِ واجد شرایط همگام هستند',
                    ),
            ),
            TextSyncPhase.syncing => (
              Icons.sync,
              scheme.primary,
              _l('Syncing…', 'در حال همگام‌سازی…'),
              _l(
                'Exchanging eligible plain text notes and tags',
                'در حال تبادل یادداشت‌های متنی و برچسب‌ها',
              ),
            ),
            TextSyncPhase.offline => (
              Icons.cloud_off_outlined,
              scheme.onSurfaceVariant,
              _l(
                'Offline · changes kept on this phone',
                'آفلاین · تغییرات روی همین گوشی می‌مانند',
              ),
              _l(
                'Pending edits will sync automatically when you reconnect.',
                'ویرایش‌های در انتظار پس از اتصال دوباره به‌صورت خودکار همگام می‌شوند.',
              ),
            ),
            TextSyncPhase.pairingRequired => (
              Icons.key_off_outlined,
              scheme.error,
              _l('Access expired or revoked', 'دسترسی منقضی یا لغو شده است'),
              _l(
                'Disconnect and pair again with a fresh code to resume syncing.',
                'برای ادامهٔ همگام‌سازی، اتصال را قطع و با یک کد تازه دوباره جفت کنید.',
              ),
            ),
            TextSyncPhase.failed => (
              Icons.error_outline,
              scheme.error,
              _l('Sync needs attention', 'همگام‌سازی نیازمند توجه است'),
              _l(
                'Your notes are safe on this phone. Tap Sync now to retry.',
                'یادداشت‌های شما روی همین گوشی امن هستند. برای تلاش دوباره «همگام‌سازی اکنون» را بزنید.',
              ),
            ),
          };

    return Material(
      color: scheme.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(NexRadius.lg),
      child: Padding(
        padding: const EdgeInsets.all(NexSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_busy || status.phase == TextSyncPhase.syncing) ...[
              const LinearProgressIndicator(minHeight: 2),
              const SizedBox(height: NexSpacing.sm),
            ],
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(icon, color: color, size: 32),
                const SizedBox(width: NexSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(headline, style: theme.textTheme.titleMedium),
                      const SizedBox(height: NexSpacing.xs),
                      Text(
                        detail,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                      if (connected) ...[
                        const SizedBox(height: NexSpacing.xs),
                        Text(
                          widget.preferences.textSyncPairing!.server.toString(),
                          textDirection: TextDirection.ltr,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                      if (connected && last != null) ...[
                        const SizedBox(height: NexSpacing.xs),
                        Text(
                          _l(
                            'Last successful sync ${_date(last)}',
                            'آخرین همگام‌سازی موفق ${_date(last)}',
                          ),
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
            if (connected && status.conflictCopies > 0) ...[
              const SizedBox(height: NexSpacing.md),
              Material(
                color: scheme.surface,
                borderRadius: BorderRadius.circular(NexRadius.md),
                child: Padding(
                  padding: const EdgeInsets.all(NexSpacing.sm),
                  child: Row(
                    children: [
                      Icon(
                        Icons.content_copy_outlined,
                        size: 18,
                        color: scheme.primary,
                      ),
                      const SizedBox(width: NexSpacing.sm),
                      Expanded(
                        child: Text(
                          _l(
                            'Saved a copy for a conflicting offline edit so nothing was overwritten.',
                            'برای ویرایش هم‌زمانِ آفلاین یک کپی ذخیره شد تا هیچ متنی بی‌صدا جایگزین نشود.',
                          ),
                          style: theme.textTheme.bodySmall,
                        ),
                      ),
                      TextButton(
                        onPressed: services.dismissTextSyncConflicts,
                        child: Text(_l('OK', 'باشه')),
                      ),
                    ],
                  ),
                ),
              ),
            ],
            if (connected) ...[
              const SizedBox(height: NexSpacing.md),
              if (status.phase == TextSyncPhase.pairingRequired)
                FilledButton.icon(
                  onPressed: _busy
                      ? null
                      : () => _disconnect(forReconnect: true),
                  icon: const Icon(Icons.refresh),
                  label: Text(_l('Reconnect', 'اتصال دوباره')),
                )
              else
                FilledButton.icon(
                  onPressed: _busy || status.phase == TextSyncPhase.syncing
                      ? null
                      : () => _run(services.syncTextNow),
                  icon: const Icon(Icons.sync),
                  label: Text(_l('Sync now', 'همگام‌سازی اکنون')),
                ),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final services = widget.services;
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return PopScope(
      canPop: !_busy,
      child: Scaffold(
        appBar: NexAppBar(title: Text(textSyncTitle(context))),
        body: ListenableBuilder(
          listenable: Listenable.merge([
            widget.preferences,
            services.textSyncStatus,
          ]),
          builder: (context, _) {
            final connected = services.textSyncConnected;
            final status = services.textSyncStatus.value;
            final last = widget.preferences.textSyncLastSuccess;
            final previous = widget.preferences.textSyncPairing;
            final canPair =
                !_busy &&
                !widget.preferences.textSyncPairingUnavailable &&
                _server.text.trim().isNotEmpty &&
                _code.text.trim().isNotEmpty;

            return ListView(
              padding: EdgeInsetsDirectional.fromSTEB(
                NexSpacing.md,
                NexSpacing.sm,
                NexSpacing.md,
                NexSpacing.xl + nexBottomInset(context),
              ),
              children: [
                _statusCard(
                  context,
                  connected: connected,
                  status: status,
                  last: last,
                ),
                const SizedBox(height: NexSpacing.lg),
                if (connected)
                  NexSettingsGroup(
                    title: _l('Devices & access', 'دستگاه‌ها و دسترسی'),
                    children: [
                      ListTile(
                        leading: const Icon(Icons.devices_outlined),
                        title: Text(
                          _l('Pair another phone', 'جفت‌سازی گوشی دیگر'),
                        ),
                        subtitle: Text(
                          _l(
                            'Create a one-use code for a second phone',
                            'ساخت کد یک‌بارمصرف برای گوشی دوم',
                          ),
                        ),
                        enabled:
                            !_busy &&
                            status.phase != TextSyncPhase.pairingRequired,
                        onTap:
                            _busy ||
                                status.phase == TextSyncPhase.pairingRequired
                            ? null
                            : _invite,
                      ),
                      ListTile(
                        leading: Icon(
                          Icons.link_off_outlined,
                          color: scheme.error,
                        ),
                        title: Text(
                          _l('Disconnect', 'قطع اتصال'),
                          style: TextStyle(color: scheme.error),
                        ),
                        subtitle: Text(
                          _l(
                            'Stop syncing and keep all notes on this phone',
                            'توقف همگام‌سازی و نگه داشتن همهٔ یادداشت‌ها روی گوشی',
                          ),
                        ),
                        enabled: !_busy,
                        onTap: _busy ? null : () => _disconnect(),
                      ),
                    ],
                  )
                else
                  NexSettingsGroup(
                    title: _l('Pair this phone', 'جفت‌سازی این گوشی'),
                    children: [
                      Padding(
                        padding: const EdgeInsets.all(NexSpacing.md),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              _l(
                                'Use a one-time code from the test server operator or a phone already paired to it.',
                                'کد یک‌بارمصرف را از مدیر سرور آزمایشی یا گوشی جفت‌شده با آن بگیرید.',
                              ),
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(height: NexSpacing.md),
                            TextField(
                              controller: _server,
                              textDirection: TextDirection.ltr,
                              keyboardType: TextInputType.url,
                              autocorrect: false,
                              enableSuggestions: false,
                              readOnly: _busy || previous != null,
                              decoration: InputDecoration(
                                labelText: _l('HTTPS server', 'سرور HTTPS'),
                                hintText: 'https://sync.example.com',
                              ),
                            ),
                            if (previous != null) ...[
                              const SizedBox(height: NexSpacing.xs),
                              Text(
                                _l(
                                  'This library was previously linked to this server so notes from different libraries stay separate.',
                                  'این کتابخانه پیش‌تر به این سرور وصل بوده تا یادداشت‌های کتابخانه‌های متفاوت با هم مخلوط نشوند.',
                                ),
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                              Align(
                                alignment: AlignmentDirectional.centerStart,
                                child: TextButton(
                                  onPressed: _busy ? null : _unlinkServer,
                                  child: Text(
                                    _l(
                                      'Use a different server',
                                      'استفاده از سرور دیگر',
                                    ),
                                  ),
                                ),
                              ),
                            ],
                            const SizedBox(height: NexSpacing.md),
                            TextField(
                              controller: _code,
                              textDirection: TextDirection.ltr,
                              autocorrect: false,
                              enableSuggestions: false,
                              enableIMEPersonalizedLearning: false,
                              obscureText: _obscureCode,
                              readOnly: _busy,
                              decoration: InputDecoration(
                                labelText: _l('Pairing code', 'کد جفت‌سازی'),
                                suffixIcon: IconButton(
                                  tooltip: _obscureCode
                                      ? l10n.backupShowCode
                                      : l10n.backupHideCode,
                                  icon: Icon(
                                    _obscureCode
                                        ? Icons.visibility_outlined
                                        : Icons.visibility_off_outlined,
                                  ),
                                  onPressed: () => setState(
                                    () => _obscureCode = !_obscureCode,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: NexSpacing.md),
                            FilledButton(
                              onPressed: canPair ? _pair : null,
                              child: Text(
                                _l(
                                  'Pair and enable sync',
                                  'جفت‌سازی و فعال کردن همگام‌سازی',
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                NexSettingsGroup(
                  title: _l(
                    'What syncs between paired phones',
                    'چه چیزهایی بین گوشی‌های جفت‌شده همگام می‌شوند',
                  ),
                  children: [
                    ListTile(
                      leading: Icon(
                        Icons.check_circle_outline,
                        color: scheme.primary,
                      ),
                      title: Text(
                        _l(
                          'Plain text notes & edits',
                          'یادداشت‌های متنی و ویرایش‌ها',
                        ),
                      ),
                      subtitle: Text(
                        _l(
                          'Synced while Nex is open. Conflicting offline edits save a copy so nothing is overwritten.',
                          'هنگام باز بودن نکس همگام می‌شوند. در ویرایش هم‌زمانِ آفلاین یک کپی ذخیره می‌شود تا متنی پاک نشود.',
                        ),
                      ),
                    ),
                    ListTile(
                      leading: Icon(Icons.label_outline, color: scheme.primary),
                      title: Text(
                        _l(
                          'Tags added to notes',
                          'برچسب‌های اضافه‌شده به یادداشت‌ها',
                        ),
                      ),
                    ),
                    ListTile(
                      leading: Icon(
                        Icons.delete_outline,
                        color: scheme.primary,
                      ),
                      title: Text(_l('Note deletions', 'حذف یادداشت‌ها')),
                      subtitle: Text(
                        _l(
                          'Deleted notes move to Trash on the other phone.',
                          'یادداشت‌های حذف‌شده در گوشی دیگر به سطل زباله می‌روند.',
                        ),
                      ),
                    ),
                  ],
                ),
                NexSettingsGroup(
                  title: _l(
                    'What stays on this phone only',
                    'چه چیزهایی فقط روی همین گوشی می‌مانند',
                  ),
                  children: [
                    ListTile(
                      leading: const Icon(Icons.attach_file_outlined),
                      title: Text(
                        _l(
                          'Photos, voice notes, files & notes with attachments',
                          'عکس‌ها، یادداشت‌های صوتی، فایل‌ها و یادداشت‌های دارای پیوست',
                        ),
                      ),
                    ),
                    ListTile(
                      leading: const Icon(Icons.notifications_none_outlined),
                      title: Text(
                        _l(
                          'Notes with reminders or schedules',
                          'یادداشت‌های دارای یادآور یا زمان‌بندی',
                        ),
                      ),
                    ),
                    ListTile(
                      leading: const Icon(Icons.widgets_outlined),
                      title: Text(
                        _l('Notebooks & modules', 'دفترچه‌ها و ماژول‌ها'),
                      ),
                      subtitle: Text(
                        _l(
                          'Cycle, habits, installments, warranties, and other module records.',
                          'چرخه، عادت‌ها، اقساط، گارانتی‌ها و سایر داده‌های ماژول‌ها.',
                        ),
                      ),
                    ),
                    ListTile(
                      leading: const Icon(Icons.lock_outline),
                      title: Text(
                        _l(
                          'Private vault, settings, AI keys & offline model',
                          'خزانهٔ خصوصی، تنظیمات، کلیدهای هوش مصنوعی و مدل آفلاین',
                        ),
                      ),
                    ),
                    ListTile(
                      leading: const Icon(Icons.restore_from_trash_outlined),
                      title: Text(
                        _l(
                          'Tag deletions & notes restored from Trash after sync',
                          'حذف برچسب‌ها و یادداشت‌های برگردانده‌شده از سطل زباله پس از همگام‌سازی',
                        ),
                      ),
                    ),
                  ],
                ),
                NexSettingsGroup(
                  title: _l(
                    'Encrypted backup & phone transfer',
                    'پشتیبان رمزگذاری‌شده و انتقال به گوشی جدید',
                  ),
                  children: [
                    ListTile(
                      leading: const Icon(Icons.enhanced_encryption_outlined),
                      title: Text(l10n.exportTitle),
                      subtitle: Text(
                        _l(
                          'Live sync sends plain text over HTTPS to the server you choose (which can read it). Use Backup & restore for an encrypted copy of everything, including Google Drive.',
                          'همگام‌سازی آزمایشی متن ساده را از طریق HTTPS به سروری که انتخاب می‌کنید می‌فرستد (سرور می‌تواند آن را بخواند). برای نسخهٔ رمزگذاری‌شده از همه‌چیز، از جمله در گوگل درایو، به بخش «پشتیبان‌گیری و بازیابی» بروید.',
                        ),
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: _busy
                          ? null
                          : () => Navigator.push(
                              context,
                              NexPageRoute<void>(
                                builder: (_) => BackupScreen(
                                  services: services,
                                  preferences: widget.preferences,
                                ),
                              ),
                            ),
                    ),
                  ],
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
