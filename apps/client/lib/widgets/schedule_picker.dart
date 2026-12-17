import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../platform/nex_services.dart';
import 'nex_banner.dart';
import 'nex_dialog.dart';
import 'reminder_wheel.dart';

/// Asks when the note being written should arrive — the capture sheet's
/// held Send. Null when the sheet was dismissed.
///
/// The reminder's own wheels in [ReminderWheel.schedule] mode: the same
/// gesture for "when", whatever the "when" is for.
Future<DateTime?> nexPickScheduleTime({
  required BuildContext context,
  required NexServices services,
  DateTime? initial,
}) async {
  final now = DateTime.now();
  NexBannerHandle? activeNotice;
  final picked = await nexShowSheet<DateTime>(
    context: context,
    builder: (sheetContext) => SafeArea(
      top: false,
      child: ReminderWheel(
        schedule: true,
        note: null,
        now: now,
        initial: initial,
        solarCalendar: services.solarCalendar,
        onSubmit: (when, _) {
          activeNotice?.hide();
          activeNotice = null;
          if (!when.isAfter(DateTime.now())) {
            activeNotice = nexShowBanner(
              sheetContext,
              message: AppLocalizations.of(sheetContext).remindPast,
              kind: NexBannerKind.failed,
            );
            return;
          }
          Navigator.pop(sheetContext, when);
        },
      ),
    ),
  );
  activeNotice?.hide();
  return picked;
}
