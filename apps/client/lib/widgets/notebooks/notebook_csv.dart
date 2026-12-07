part of 'notebook_screen.dart';

/// The customer list as CSV, one line a customer. RFC 4180 quoting — a
/// name may hold a comma, a quote, a line of its own — and the BOM Excel
/// needs in front. Only the names: the visit history and the photos stay
/// where they are, in the app's own records, and no field is invented that
/// a customer list does not have.
String notebookClientsCsvText(List<String> names, String header) {
  final rows = StringBuffer()
    ..write(_notebookCsvField(header))
    ..write('\r\n');
  for (final name in names) {
    rows
      ..write(_notebookCsvField(name))
      ..write('\r\n');
  }
  return rows.toString();
}

String _notebookCsvField(String value) {
  final text = value;
  if (!text.contains(',') &&
      !text.contains('"') &&
      !text.contains('\n') &&
      !text.contains('\r')) {
    return text;
  }
  return '"${text.replaceAll('"', '""')}"';
}

/// One record of a customer CSV as it was read, before anything is decided
/// about it. [values] are the row's columns, in file order.
class NotebookClientsCsvRow {
  const NotebookClientsCsvRow({required this.line, required this.values});

  /// 1-based, counting the header, so a problem names the line a person
  /// sees when they open the file.
  final int line;
  final List<String> values;
}

/// A customer CSV as it was read. [headerOk] says whether the first row is
/// the one column this format has (Name / نام); rows are returned raw,
/// whatever they hold, so the preview can say what is wrong with each one.
class NotebookClientsCsvRead {
  const NotebookClientsCsvRead({required this.headerOk, required this.rows});

  final bool headerOk;
  final List<NotebookClientsCsvRow> rows;
}

/// RFC 4180, read: quotes may wrap a field, a quote inside is doubled, and
/// a quoted field may hold the separator and even a line break.
NotebookClientsCsvRead readNotebookClientsCsv(String text) {
  final source = text.startsWith('\uFEFF') ? text.substring(1) : text;
  final rows = <NotebookClientsCsvRow>[];
  var values = <String>[];
  var field = StringBuffer();
  var quoted = false;
  var fieldWasQuoted = false;
  var afterQuote = false;
  var line = 1;
  var started = false;

  void endField() {
    values.add(field.toString());
    field = StringBuffer();
    fieldWasQuoted = false;
    afterQuote = false;
  }

  void endRow() {
    if (!started && values.isEmpty && field.isEmpty && !fieldWasQuoted) {
      return; // a wholly empty line, before anything was read on it
    }
    endField();
    rows.add(NotebookClientsCsvRow(line: line, values: values));
    values = <String>[];
    started = false;
  }

  for (final char in source.runes) {
    if (quoted) {
      started = true;
      if (char == 0x22) {
        // A quote inside a quoted field is doubled; one quote is the end.
        if (afterQuote) {
          field.write('"');
          afterQuote = false;
        } else {
          afterQuote = true;
          quoted = false;
        }
      } else {
        if (afterQuote) {
          // «abc"def» — kept literal, the way lenient readers keep it.
          afterQuote = false;
          quoted = true;
        }
        if (char == 0x0A) line++;
        field.writeCharCode(char);
      }
      continue;
    }
    if (afterQuote && char == 0x22) {
      // The second of a doubled pair: back inside the quoted field.
      field.writeCharCode(char);
      quoted = true;
      afterQuote = false;
      continue;
    }
    if (fieldWasQuoted || afterQuote) {
      afterQuote = false;
    }
    switch (char) {
      case 0x22 when !fieldWasQuoted && field.isEmpty:
        quoted = true;
        fieldWasQuoted = true;
        started = true;
      case 0x2C:
        endField();
        started = true;
      case 0x0D:
        continue;
      case 0x0A:
        endRow();
        line++;
      default:
        field.writeCharCode(char);
        started = true;
    }
  }
  if (started) endRow();

  final header = rows.isEmpty ? const <String>[] : rows.first.values;
  final headerOk =
      header.length == 1 &&
      const {'name', 'نام'}.contains(header.single.trim().toLowerCase());
  return NotebookClientsCsvRead(
    headerOk: headerOk,
    rows: headerOk ? rows.skip(1).toList() : rows,
  );
}

/// What a previewed row is: one to add, or one that stays out — a duplicate
/// of a customer already on the list (Nex files customers by name, so a
/// second entry with the same name would overwrite the first, not add a
/// person), the same name as an earlier row of the file, or a row with
/// nothing in it to take.
enum NotebookClientsRowKind { add, duplicateList, duplicateFile, invalid }

class NotebookClientsRowPreview {
  const NotebookClientsRowPreview({
    required this.row,
    required this.kind,
    required this.name,
    required this.problem,
  });

  final NotebookClientsCsvRow row;
  final NotebookClientsRowKind kind;
  final String? name;
  final String? problem;
}

/// Classifies every row of a read file against the customer list it is
/// about to join. Different people with the same name are never merged into
/// one by the import — the row simply stays out, and the person is told
/// why, so nothing is silently overwritten or quietly joined.
List<NotebookClientsRowPreview> previewNotebookClientsCsv(
  NotebookClientsCsvRead read,
  Set<String> existingIds,
) {
  final seen = <String>{};
  return [
    for (final row in read.rows)
      () {
        final name = row.values.length == 1 ? row.values.single.trim() : '';
        // A row with more values than the header is wrong before anything
        // else: the name may be intact, but the file is not what it claims.
        if (row.values.length > 1) {
          return NotebookClientsRowPreview(
            row: row,
            kind: NotebookClientsRowKind.invalid,
            name: name.isEmpty ? null : name,
            problem: 'importInvalidColumns',
          );
        }
        if (name.isEmpty) {
          return NotebookClientsRowPreview(
            row: row,
            kind: NotebookClientsRowKind.invalid,
            name: null,
            problem: 'importInvalidRow',
          );
        }
        final id = notebookClientId(name);
        if (existingIds.contains(id)) {
          return NotebookClientsRowPreview(
            row: row,
            kind: NotebookClientsRowKind.duplicateList,
            name: name,
            problem: 'importDuplicate',
          );
        }
        if (seen.contains(id)) {
          return NotebookClientsRowPreview(
            row: row,
            kind: NotebookClientsRowKind.duplicateFile,
            name: name,
            problem: 'importDuplicateFile',
          );
        }
        seen.add(id);
        return NotebookClientsRowPreview(
          row: row,
          kind: NotebookClientsRowKind.add,
          name: name,
          problem: null,
        );
      }(),
  ];
}

/// Writes the customers a person chose to add. Each becomes a client record
/// of their own, exactly as a saved visit creates one.
Future<int> importNotebookClients(
  NexModuleStore store,
  Iterable<String> names,
) async {
  var added = 0;
  for (final name in names) {
    await ensureNotebookClient(store, name);
    added++;
  }
  return added;
}

/// The sample file, so the format is something a person can see rather
/// than guess: a header and two customers, one of them Persian.
String notebookClientsSampleCsv(String header) =>
    notebookClientsCsvText(['Sara', 'سارا'], header);

/// The customer list, as a file on its way out of the app: written UTF-8
/// with the BOM Excel needs, named clearly, and handed to whatever the
/// platform offers for getting a file out. Returns false when there was
/// nothing to export.
Future<bool> exportNotebookClients(
  NexModuleStore store, {
  required String header,
}) async {
  final clients = await store.list('client');
  if (clients.isEmpty) return false;
  final names = [
    for (final client in clients) notebookText(client.body['person']),
  ]..sort((a, b) => notebookNameSortKey(a).compareTo(notebookNameSortKey(b)));
  final file = File(
    '${Directory.systemTemp.path}${Platform.pathSeparator}'
    'nex-customers-${DateTime.now().millisecondsSinceEpoch}.csv',
  );
  await file.writeAsBytes(
    utf8.encode('\uFEFF${notebookClientsCsvText(names, header)}'),
    flush: true,
  );
  await nexSendFileOut(
    file.path,
    suggestedName: 'nex-customers.csv',
    mimeType: 'text/csv',
  );
  return true;
}

/// The bytes of the sample file, for a caller that keeps the sending to
/// itself (the import sheet, which already has the app's send helper).
List<int> notebookClientsSampleBytes(String header) =>
    utf8.encode('\uFEFF${notebookClientsSampleCsv(header)}');
