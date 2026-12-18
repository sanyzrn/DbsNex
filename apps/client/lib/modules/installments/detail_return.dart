part of 'detail.dart';

extension _InstallmentDetailReturn on _InstallmentDetailPageState {
  Future<void> _recordReturn() async {
    final record = _record;
    if (record == null) return;
    final draft = await showInstallmentReturnSheet(
      context,
      record: record,
      today: _today,
      ownsDebt: _ownsDebt,
    );
    if (draft == null || !mounted) return;
    try {
      final updated = await _repo.recordReturn(
        record,
        day: draft.day,
        cancelOpen: draft.cancelOpen,
        rowId: draft.rowId,
        reduction: draft.reduction,
        received: draft.received,
        l10n: _l10n,
      );
      await _afterWrite(updated, 'returnSaved');
    } catch (error) {
      if (!mounted) return;
      final message = switch (error) {
        InstallmentFailure(code: 'conflict') => 'validationConflict',
        InstallmentFailure(code: 'returnOnStatement') => 'returnOnStatement',
        _ => 'returnFailed',
      };
      nexShowBanner(
        context,
        message: installmentsStrings(context, message),
        kind: NexBannerKind.failed,
      );
    }
  }
}
