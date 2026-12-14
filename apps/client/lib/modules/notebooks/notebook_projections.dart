import 'package:nex_client/modules/module_api.dart';

/// Projects actual unfinished dues from scoped notebook pages.
List<ModuleDue> duesBetween(
  List<ModuleRecord> pages,
  List<NotebookTemplate> templates,
  DateTime from,
  DateTime to,
) {
  final byId = {for (final page in pages) page.id: page};
  final byKey = {for (final template in templates) template.key: template};
  return [
    for (final due in notebookDues(pages, templates, from, to))
      if (!_isDueDone(due, byId[due.recordId]?.body, byKey)) due,
  ];
}

bool _isDueDone(
  ModuleDue due,
  Map<String, Object?>? body,
  Map<String, NotebookTemplate> templates,
) {
  if (body == null) return false;
  final dot = due.kind.indexOf('.');
  if (dot <= 0 || dot + 1 >= due.kind.length) return false;
  final templateKey = due.kind.substring(0, dot);
  final fieldKey = due.kind.substring(dot + 1);
  final template = templates[templateKey];
  if (template == null) return false;
  return notebookDueFieldDone(template, fieldKey, body);
}
