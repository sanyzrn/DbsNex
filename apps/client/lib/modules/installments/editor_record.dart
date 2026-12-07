part of 'editor.dart';

/// Validates the editor values and encodes the saved purchase.
extension _InstallmentEditorRecord on _InstallmentEditorState {
  Map<String, Object?>? _body({required bool keepPreview}) {
    final title = _title.text.trim();
    if (title.isEmpty) {
      _error = installmentsStrings(context, 'validationTitle');
      return null;
    }
    final ownProviderName = _providerName.trim();
    if (_provider == 'other' && ownProviderName.length > 40) {
      _error = installmentsStrings(context, 'providerNameNeeded');
      return null;
    }
    final total = _amount(_total);
    if (total == null || total <= BigInt.zero) {
      _error = installmentsStrings(context, 'validationTotal');
      return null;
    }
    final purchaseDateText = _purchaseDate.text.trim();
    final purchaseDate = instalmentTypedDay(purchaseDateText);
    if (purchaseDateText.isNotEmpty && purchaseDate == null) {
      _error = installmentsStrings(context, 'validationPurchaseDate');
      return null;
    }
    // The first due date is a visible field of this form; an impossible one
    // must stop the save, not fall back to the schedule built before it.
    if (instalmentTypedDay(_firstDue.text) == null) {
      _error = installmentsStrings(context, 'validationDates');
      return null;
    }
    if (_rows.isEmpty) {
      _error = installmentsStrings(context, 'validationRows');
      return null;
    }
    final rows = <Map<String, Object?>>[];
    for (final row in _rows) {
      final amount = _amount(row.amount);
      final due = instalmentTypedDay(row.due.text);
      final deadline = row.deadline.text.trim().isEmpty
          ? null
          : instalmentTypedDay(row.deadline.text);
      if (amount == null || amount <= BigInt.zero) {
        _error = installmentsStrings(context, 'validationRowAmount');
        _invalidRowId ??= row.id;
        return null;
      }
      if (due == null) {
        _error = installmentsStrings(context, 'validationDates');
        _invalidRowId ??= row.id;
        return null;
      }
      if (row.deadline.text.trim().isNotEmpty && deadline == null) {
        _error = installmentsStrings(context, 'validationDates');
        _invalidRowId ??= row.id;
        return null;
      }
      if (deadline != null && deadline.isBefore(due)) {
        _error = installmentsStrings(context, 'validationDeadline');
        _invalidRowId ??= row.id;
        return null;
      }
      rows.add({
        'id': row.id,
        'amountRial': amount.toString(),
        'due': instalmentDayKey(due),
        if (deadline != null) 'deadline': instalmentDayKey(deadline),
      });
    }
    final down = _downOutside ? _amount(_down) : BigInt.zero;
    if (down == null) {
      _error = installmentsStrings(context, 'validationDownPayment');
      return null;
    }
    final rowsSum = rows.fold(
      BigInt.zero,
      (sum, r) => sum + BigInt.parse(r['amountRial'] as String),
    );
    if (rowsSum + down != total) {
      _error = installmentsStrings(context, 'validationRows');
      return null;
    }
    final rawEvents = _existing?.raw['events'];
    final events = <Map<String, Object?>>[
      if (rawEvents is List)
        for (final e in rawEvents)
          if (e is Map)
            {
              for (final key in e.keys)
                if (key is String) key: e[key],
            },
    ];
    if (_firstPaid) {
      final firstId = 'first:${rows.first['id']}';
      final existingFirst = events
          .where((e) => e['id'] == firstId && e['voided'] != true)
          .firstOrNull;
      final rowAmount = rows.first['amountRial'] as String;
      if (existingFirst == null) {
        events.add({
          'id': firstId,
          'rowId': rows.first['id'],
          'kind': 'payment',
          'day': instalmentDayKey(purchaseDate ?? _today),
          'amountRial': rowAmount,
          'pending': false,
          'voided': false,
          'note': '',
          'receiptRef': '',
        });
      } else if (existingFirst['amountRial'] != rowAmount) {
        _error = installmentsStrings(context, 'scheduleLocked');
        return null;
      }
    }
    return {
      ...?_existing?.raw,
      'v': 1,
      'kind': 'purchase',
      'provider': _provider,
      'providerName': _provider == 'other' && ownProviderName.isNotEmpty
          ? ownProviderName
          : null,
      'providerId': _provider == 'other' && _providerCustomId.trim().isNotEmpty
          ? _providerCustomId.trim()
          : null,
      'title': title,
      'totalRial': total.toString(),
      'unit': _unit,
      'purchaseDate': purchaseDate == null
          ? ''
          : instalmentDayKey(purchaseDate),
      'orderNumber': _order.text.trim(),
      'seller': _seller.text.trim(),
      'note': _note.text.trim(),
      'receiptRef': _receipt.text.trim(),
      'archived': _existing?.archived ?? false,
      'rows': rows,
      'events': events,
      'downPaymentRial': down.toString(),
      'firstPaid': _firstPaid,
      'scheduleMode': keepPreview ? 'manual' : _mode,
      'remind': _remind,
      'reminderDays': (_days.isEmpty ? {0} : _days).toList()..sort(),
      'remindDeadline': _remindDeadline,
      'privateAlert': _privateAlert,
    };
  }
}
