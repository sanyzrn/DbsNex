import 'package:nex_client/modules/module_api.dart';

import 'model.dart';

ModuleSummary? summarize(ModuleRecord record) {
  if (record.module != 'installments') return null;
  if (!instalmentKinds.contains(record.kind)) return null;
  final parsed = InstalmentRecord.fromRecord(record);
  if (!parsed.valid) return null;
  // The next date the record asks for, not the first row as it happens to
  // be stored: a rescheduled or hand-entered table can be out of order, and
  // a reschedule moves the date the person sees in the schedule.
  // A cancelled row asks for nothing. Left in, its date became the line's
  // day even though the schedule showed it as cancelled — and when it was
  // the earliest row, no open instalment ever came before it.
  DateTime? due;
  for (final row in parsed.rows) {
    if (parsed.isCancelled(row.id)) continue;
    final day = parsed.effectiveDue(row.id);
    if (day == null) continue;
    if (due == null || day.isBefore(due)) due = day;
  }
  // A custom provider's own name, when the record carries one, before the
  // raw id.
  final own = parsed.providerName.trim();
  return ModuleSummary(
    title: parsed.title.isEmpty
        ? (own.isEmpty ? parsed.provider : own)
        : parsed.title,
    detail: due == null ? null : instalmentDayKey(due),
    private: true,
  );
}
