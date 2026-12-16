import 'logic.dart';
import 'models.dart';

/// The closest record that looks like this manual entry. Nothing is deleted
/// or merged: two genuine purchases can look alike.
ExpenseTx? possibleExpenseDuplicate(
  ExpenseTx proposed,
  Iterable<ExpenseTx> txs,
) {
  final date = proposed.date.toLocal();
  final merchant = _fold(proposed.merchant);
  final note = _fold(proposed.note);
  final account = _fold(proposed.account);
  ExpenseTx? best;
  int? bestGap;
  for (final entry in txs) {
    if (!validExpenseTx(entry) ||
        entry.id == proposed.id ||
        entry.type != proposed.type ||
        entry.amountRial != proposed.amountRial ||
        (entry.categoryId ?? 'cat-other') !=
            (proposed.categoryId ?? 'cat-other')) {
      continue;
    }
    final other = entry.date.toLocal();
    if (date.year != other.year ||
        date.month != other.month ||
        date.day != other.day) {
      continue;
    }
    if (_fold(entry.merchant) != merchant ||
        _fold(entry.note) != note ||
        _fold(entry.account) != account) {
      continue;
    }
    final gap = other.difference(date).abs().inSeconds;
    // Without a note or merchant, require nearby times as well as an exact
    // value. This avoids flagging a morning and evening trip at the same fare.
    if (note.isEmpty && merchant.isEmpty && gap > 15 * 60) continue;
    if (bestGap == null || gap < bestGap) {
      bestGap = gap;
      best = entry;
    }
  }
  return best;
}

String _fold(String? value) =>
    foldExpenseSearch(value ?? '').replaceAll(RegExp(r'\s+'), ' ').trim();

/// Quick picks are explicit, separate for expenses/income, and only use
/// categories that still exist. Nothing is preselected for the user.
List<String> recentExpenseCategoryIds(
  Iterable<ExpenseTx> txs, {
  required String type,
  required Iterable<String> knownCategories,
  int limit = 3,
}) {
  final known = knownCategories.toSet();
  final latest = <String, DateTime>{};
  for (final tx in txs) {
    final category = tx.categoryId;
    if (category == null ||
        !known.contains(category) ||
        tx.type != type ||
        !validExpenseTx(tx)) {
      continue;
    }
    final previous = latest[category];
    if (previous == null || tx.date.isAfter(previous)) {
      latest[category] = tx.date;
    }
  }
  final entries = latest.entries.toList()
    ..sort((a, b) {
      final byDate = b.value.compareTo(a.value);
      return byDate == 0 ? a.key.compareTo(b.key) : byDate;
    });
  return entries.take(limit).map((entry) => entry.key).toList();
}

class PossibleExpenseDuplicate implements Exception {
  const PossibleExpenseDuplicate(this.match);
  final ExpenseTx match;
}

class ExpenseOccurrenceAlreadyLogged implements Exception {
  const ExpenseOccurrenceAlreadyLogged();
}
