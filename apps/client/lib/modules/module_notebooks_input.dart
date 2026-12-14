part of 'module_notebooks.dart';

typedef NotebookTextInputPolicy = ({
  bool enableSuggestions,
  bool autocorrect,
  bool enableIMEPersonalizedLearning,
});

const _notebookStructuredTextKeys = <String>{
  'brandCode',
  'ratio',
  'ink',
  'colorCode',
  'pigment',
  'contact',
  'serviceContact',
  'assetId',
  'checkoutRef',
  'number',
  'file',
  'grade',
  'weight',
  'distance',
};

/// Suggestion, autocorrect, and keyboard-learning policy for a Notebook field.
///
/// Ordinary prose, titles, and names restore keyboard word suggestions while
/// keeping autocorrect and personalized IME learning independent and disabled;
/// numeric, date/time, reference/photo, and structured code/ID/contact fields
/// leave all three disabled.
NotebookTextInputPolicy notebookTextInputPolicy(NotebookField field) {
  final ordinary =
      (field.input == NotebookInput.text ||
          field.input == NotebookInput.notes ||
          field.input == NotebookInput.person) &&
      !_notebookStructuredTextKeys.contains(field.key);
  return (
    enableSuggestions: ordinary,
    autocorrect: false,
    enableIMEPersonalizedLearning: false,
  );
}

/// A whole, non-negative number as the shared engine accepts one — money
/// through its grouping commas. The one reader of a stored amount, so a
/// list row and the record itself can never disagree about what was written.
int? notebookWholeRial(String text, {required bool money}) {
  final value = notebookAscii(money ? nexUngroupMoney(text) : text);
  if (!RegExp(r'^\d+$').hasMatch(value)) return null;
  final parsed = int.tryParse(value);
  return parsed != null && parsed >= 0 && parsed <= 9007199254740991
      ? parsed
      : null;
}

bool notebookHasRow(Map<String, Object?> row, List<NotebookField> columns) =>
    row.entries.any((entry) {
      final isKnown = columns.any((column) => column.key == entry.key);
      return !isKnown ||
          notebookText(entry.value).isNotEmpty ||
          entry.value is List && (entry.value as List).isNotEmpty;
    });

NotebookWords? validateNotebookField(NotebookField field, Object? value) {
  final text = notebookText(value);
  if (field.input == NotebookInput.rows ||
      field.input == NotebookInput.checks) {
    return null;
  }
  if (text.isEmpty) {
    return field.required ? notebookWords('Required', 'ضروری') : null;
  }
  return switch (field.input) {
    NotebookInput.date when notebookDay(text) == null => notebookWords(
      'Choose a valid date.',
      'تاریخ معتبر انتخاب کنید.',
    ),
    NotebookInput.time
        when !RegExp(r'^(?:[01]\d|2[0-3]):[0-5]\d$')
            .hasMatch(notebookAscii(text)) =>
      notebookWords(
        'Enter a time in HH:MM format.',
        'ساعت را به شکل ساعت:دقیقه بنویسید.',
      ),
    NotebookInput.count || NotebookInput.money
        when notebookWholeRial(
              text,
              money: field.input == NotebookInput.money,
            ) ==
            null =>
      notebookWords(
        'Enter a whole number of zero or more.',
        'صفر یا عدد صحیح مثبت بنویسید.',
      ),
    NotebookInput.reference || NotebookInput.photo
        when text.contains('://') && !_isWebReference(text) =>
      notebookWords(
        'Enter a valid HTTP or HTTPS address.',
        'نشانی معتبر HTTP یا HTTPS بنویسید.',
      ),
    _ => null,
  };
}

bool _isWebReference(String value) {
  final uri = Uri.tryParse(value);
  return uri != null &&
      (uri.scheme == 'https' || uri.scheme == 'http') &&
      uri.host.isNotEmpty &&
      !RegExp(r'\s').hasMatch(value);
}

Map<String, Object?> encodeNotebookFields(
  Map<String, Object?> seed,
  List<NotebookField> fields,
  Map<String, Object?> raw,
) {
  final result = {...seed};
  for (final field in fields) {
    final value = raw[field.key];
    final text = notebookText(value);
    final normalized = switch (field.input) {
      NotebookInput.person =>
        text.isEmpty
            ? null
            : {
                ...notebookMap(seed[field.key]),
                ...notebookMap(value),
                'name': text,
              },
      NotebookInput.date => notebookDay(text)?.toIso8601String(),
      NotebookInput.time => text.isEmpty ? null : notebookAscii(text),
      NotebookInput.money || NotebookInput.count => notebookWholeRial(
        text,
        money: field.input == NotebookInput.money,
      ),
      NotebookInput.checks => value is List && value.isNotEmpty ? value : null,
      NotebookInput.rows => [
        for (final row in notebookRows(value))
          if (notebookHasRow(row, field.columns))
            encodeNotebookFields(row, field.columns, row),
      ],
      _ => text.isEmpty ? null : text,
    };
    if (normalized == null || normalized is List && normalized.isEmpty) {
      result.remove(field.key);
    } else {
      result[field.key] = normalized;
    }
  }
  return result;
}
