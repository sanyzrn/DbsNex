import 'package:flutter/material.dart';
import 'package:nex_ui/nex_ui.dart';

import '../l10n/app_localizations.dart';
import '../platform/display_date.dart';
import '../platform/nex_preferences.dart';
import '../platform/nex_services.dart';
import '../widgets/nex_banner.dart';
import '../widgets/nex_dialog.dart';
import '../widgets/feature_label.dart';
import '../widgets/recovery_code.dart';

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

  String _l(String en, String fa) => nexLabel(context, en, fa);

  @override
  void dispose() {
    _server.dispose();
    _code.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
    } catch (_) {
      if (!mounted) return;
      nexShowBanner(
        context,
        message: _l(
          'Could not complete the request. Check the server and pairing code.',
          'درخواست انجام نشد. سرور و کد جفت‌سازی را بررسی کنید.',
        ),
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
    final expiry = _date(invite.expiresAt);
    await nexShowDialog<void>(
      context: context,
      builder: (context) => NexAlertDialog(
        title: Text(_l('Pair another phone', 'جفت‌سازی گوشی دیگر')),
        content: NexDialogBody(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _l(
                  'Enter this one-use code and the same server on the other phone. Expires $expiry.',
                  'این کد یک‌بارمصرف و همین نشانی سرور را در گوشی دیگر وارد کنید. اعتبار تا $expiry.',
                ),
              ),
              const SizedBox(height: NexSpacing.md),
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

  Future<void> _disconnect() => _run(() async {
    final l10n = AppLocalizations.of(context);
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
    final revoked = await widget.services.disconnectTextSync();
    if (!mounted) return;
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

  String _date(DateTime at) => nexDisplayDate(
    at,
    solar: widget.preferences.solarCalendar,
    persian: Localizations.localeOf(context).languageCode == 'fa',
    time: true,
  );

  @override
  Widget build(BuildContext context) {
    final services = widget.services;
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
            final phase = switch (status.phase) {
              TextSyncPhase.idle => _l('Connected', 'متصل'),
              TextSyncPhase.syncing => _l('Syncing', 'در حال همگام‌سازی'),
              TextSyncPhase.offline => _l(
                'Offline or server unreachable',
                'آفلاین یا سرور در دسترس نیست',
              ),
              TextSyncPhase.pairingRequired => _l(
                'Access expired or revoked. Disconnect and pair again.',
                'دسترسی منقضی یا لغو شده است. اتصال را قطع و دوباره جفت کنید.',
              ),
              TextSyncPhase.failed => _l(
                'Sync needs attention. Try again.',
                'همگام‌سازی با مشکل روبه‌رو شد. دوباره تلاش کنید.',
              ),
            };
            return ListView(
              padding: EdgeInsetsDirectional.fromSTEB(
                NexSpacing.md,
                NexSpacing.md,
                NexSpacing.md,
                NexSpacing.xl + nexBottomInset(context),
              ),
              children: [
                if (_busy) ...[
                  const LinearProgressIndicator(),
                  const SizedBox(height: NexSpacing.md),
                ],
                Text(
                  _l(
                    'For test libraries. Pairing shares eligible plain text notes, note deletions, and tags with this server and paired phones while Nex is open. The server can read this content.',
                    'برای کتابخانه‌های آزمایشی. با جفت‌سازی، یادداشت‌های متنیِ واجد شرایط، حذف یادداشت و برچسب‌ها هنگام باز بودن نکس با سرور و گوشی‌های جفت‌شده همگام می‌شوند. سرور می‌تواند این محتوا را بخواند.',
                  ),
                ),
                const SizedBox(height: NexSpacing.sm),
                Text(
                  _l(
                    'Attachments, media, notes with reminders, notebooks, installments, the vault, settings and credentials stay local. Tag deletions and removing a tag from another phone’s note are outside this beta. A note recovered from Trash after its deletion syncs stays on this phone.',
                    'پیوست‌ها، رسانه‌ها، یادداشت‌های دارای یادآور، دفترچه‌ها، اقساط، خزانه، تنظیمات و اعتبارنامه‌ها روی گوشی می‌مانند. حذف برچسب و برداشتن آن از یادداشت گوشی دیگر در این نسخهٔ آزمایشی همگام نمی‌شود. یادداشتی که پس از همگام شدن حذفش از سطل زباله برگردانید، روی همین گوشی می‌ماند.',
                  ),
                ),
                const SizedBox(height: NexSpacing.lg),
                if (connected) ...[
                  Text(phase, style: Theme.of(context).textTheme.titleMedium),
                  Text(
                    widget.preferences.textSyncPairing!.server.toString(),
                    textDirection: TextDirection.ltr,
                  ),
                  if (status.pending)
                    Text(
                      _l(
                        'Changes waiting to sync',
                        'تغییرات در انتظار همگام‌سازی',
                      ),
                    ),
                  if (last != null)
                    Text(
                      _l(
                        'Last successful sync ${_date(last)}',
                        'آخرین همگام‌سازی موفق ${_date(last)}',
                      ),
                    ),
                  const SizedBox(height: NexSpacing.md),
                  FilledButton(
                    onPressed: _busy || status.phase == TextSyncPhase.syncing
                        ? null
                        : () => _run(services.syncTextNow),
                    child: Text(_l('Sync now', 'همگام‌سازی اکنون')),
                  ),
                  TextButton(
                    onPressed:
                        _busy || status.phase == TextSyncPhase.pairingRequired
                        ? null
                        : _invite,
                    child: Text(_l('Pair another phone', 'جفت‌سازی گوشی دیگر')),
                  ),
                  TextButton(
                    onPressed: _busy ? null : _disconnect,
                    child: Text(_l('Disconnect', 'قطع اتصال')),
                  ),
                ] else ...[
                  Text(
                    _l(
                      'Use a one-time code from the test server operator or a phone already paired to it.',
                      'کد یک‌بارمصرف را از مدیر سرور آزمایشی یا گوشی جفت‌شده با آن بگیرید.',
                    ),
                  ),
                  const SizedBox(height: NexSpacing.md),
                  TextField(
                    controller: _server,
                    textDirection: TextDirection.ltr,
                    keyboardType: TextInputType.url,
                    readOnly:
                        _busy || widget.preferences.textSyncPairing != null,
                    decoration: InputDecoration(
                      labelText: _l('HTTPS server', 'سرور HTTPS'),
                    ),
                  ),
                  const SizedBox(height: NexSpacing.md),
                  TextField(
                    controller: _code,
                    textDirection: TextDirection.ltr,
                    autocorrect: false,
                    enableSuggestions: false,
                    enableIMEPersonalizedLearning: false,
                    obscureText: true,
                    readOnly: _busy,
                    decoration: InputDecoration(
                      labelText: _l('Pairing code', 'کد جفت‌سازی'),
                    ),
                  ),
                  const SizedBox(height: NexSpacing.md),
                  FilledButton(
                    onPressed:
                        _busy || widget.preferences.textSyncPairingUnavailable
                        ? null
                        : _pair,
                    child: Text(
                      _l(
                        'Pair and enable sync',
                        'جفت‌سازی و فعال کردن همگام‌سازی',
                      ),
                    ),
                  ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}
