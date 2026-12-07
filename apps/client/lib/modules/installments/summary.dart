import 'package:nex_client/modules/module_api.dart';

import 'model.dart';

ModuleSummary? summarize(ModuleRecord record) {
  if (record.module != 'installments') return null;
  if (!instalmentKinds.contains(record.kind)) return null;
  final parsed = InstalmentRecord.fromRecord(record);
  if (!parsed.valid) return null;
  final due = parsed.rows.isEmpty ? null : parsed.rows.first.due;
  return ModuleSummary(
    title: parsed.title.isEmpty ? parsed.provider : parsed.title,
    detail: due == null ? null : instalmentDayKey(due),
    private: true,
  );
}
