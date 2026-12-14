import 'package:nex_client/modules/module_api.dart';

/// Projects actual unfinished dues from scoped notebook pages.
List<ModuleDue> duesBetween(
  List<ModuleRecord> pages,
  List<NotebookTemplate> templates,
  DateTime from,
  DateTime to,
) {
  final byId = {for (final page in pages) page.id: page};
  return [
    for (final due in notebookDues(pages, templates, from, to))
      if (!_isDoneInStages(due, byId[due.recordId]?.body)) due,
  ];
}

bool _isDoneInStages(ModuleDue due, Map<String, Object?>? body) {
  if (due.kind.startsWith('tailoring.')) {
    final stages = body?['stages'];
    if (stages is! List) return false;
    if (stages.contains('deliver')) return true;
    return due.kind == 'tailoring.fitting' && stages.contains('fit');
  }
  if (due.kind == 'confectionery.delivery') {
    final steps = body?['steps'];
    return steps is List && steps.contains('delivered');
  }
  if (due.kind == 'updo.trialDate') {
    final steps = body?['steps'];
    return steps is List &&
        (steps.contains('trial') || steps.contains('finished'));
  }
  return false;
}
