import 'dart:async';

import 'package:flutter/material.dart';
import 'package:nex_client/modules/module_api.dart';

import 'local_writes.dart';
import 'medicine_detail.dart';
import 'medicine_fields.dart';
import 'medicine_models.dart';
import 'medicine_repository.dart';
import 'medicine_schedule.dart';
import 'medicine_shared.dart';
import 'medicine_strings.dart';

part 'medicine_today_rows.dart';

/// One routine moment of one medicine on one day.
class _DoseSlot {
  const _DoseSlot({
    required this.medicine,
    required this.at,
    required this.day,
    required this.time,
    required this.yesterday,
    this.log,
  });

  final ModuleRecord medicine;
  final DateTime at;

  /// The civil day the moment belongs to, so two days can never share a
  /// key or a row's identity.
  final String day;
  final String time;
  final bool yesterday;

  /// The dose already logged for this moment, if any. Nothing is inferred:
  /// an unlogged moment simply has none.
  final ModuleRecord? log;
}

/// «Today» — the routine the person wrote, for today, with Taken and
/// Skipped one tap away, and yesterday's unrecorded moments offered the
/// next morning without ever calling them missed.
///
/// The module never decides whether a dose was needed or taken; it only
/// writes down what the person says happened, at the moment the routine
/// named.
class MedicineTodayPage extends StatefulWidget {
  const MedicineTodayPage({super.key, required this.store, this.clock});

  final NexModuleStore store;
  final DateTime Function()? clock;

  @override
  State<MedicineTodayPage> createState() => _MedicineTodayPageState();
}

class _MedicineTodayPageState extends State<MedicineTodayPage>
    with WidgetsBindingObserver {
  List<ModuleRecord> _medicines = const [];
  Map<String, ModuleRecord> _logs = const {};
  StreamSubscription<void>? _changes;
  int _loadSeq = 0;
  bool _loading = true;
  bool _loadFailed = false;
  Timer? _minuteTick;
  VoidCallback? _hideUndoBanner;
  String? _offeredDoseId;

  DateTime get _now => (widget.clock?.call() ?? DateTime.now()).toLocal();

  static DateTime _minuteOf(DateTime at) =>
      DateTime(at.year, at.month, at.day, at.hour, at.minute);

  /// The moments a write is in flight for, as `day|medicine|time`. Only
  /// those rows’ buttons wait; the rest of the page stays usable, so
  /// logging a morning’s doses is one tap after another.
  final Set<String> _busySlots = {};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _changes = widget.store.changes.listen((_) => unawaited(_load()));
    _armMinuteTick();
    unawaited(_load());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _minuteTick?.cancel();
    _hideUndoBanner?.call();
    unawaited(_changes?.cancel());
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // A page left open overnight must not still say "today" about
    // yesterday: coming back to the app rereads the day.
    if (state == AppLifecycleState.resumed) {
      _armMinuteTick();
      unawaited(_load());
    } else {
      _minuteTick?.cancel();
    }
  }

  void _armMinuteTick() {
    _minuteTick?.cancel();
    if (widget.clock != null) return;
    final now = _now;
    final nextMinute = _minuteOf(now).add(const Duration(minutes: 1));
    _minuteTick = Timer(nextMinute.difference(now), () {
      setState(() {});
      _armMinuteTick();
    });
  }

  Future<void> _load() async {
    final seq = ++_loadSeq;
    try {
      await LocalWrites.recover(widget.store);
      final medicines = await widget.store.list(MedicineModels.medicine);
      final doses = await widget.store.list(MedicineModels.dose);
      if (!mounted || seq != _loadSeq) {
        return;
      }
      final logs = <String, ModuleRecord>{};
      for (final dose in doses) {
        if (MedicineShared.answeredKey(dose) case final key?) {
          logs.putIfAbsent(key, () => dose);
        }
      }
      setState(() {
        _medicines = medicines;
        _logs = logs;
        _loading = false;
        _loadFailed = false;
      });
    } catch (_) {
      if (!mounted || seq != _loadSeq) {
        return;
      }
      setState(() {
        _loading = false;
        _loadFailed = true;
      });
    }
  }

  /// Every routine moment of [day] for the medicines still on the list,
  /// matched to the log that answers it.
  List<_DoseSlot> _slotsFor(DateTime day, {required bool yesterday}) {
    final start = DateTime(day.year, day.month, day.day);
    final end = DateTime(day.year, day.month, day.day, 23, 59, 59);
    final out = <_DoseSlot>[];
    for (final medicine in _medicines) {
      final body = medicine.body;
      if (MedicineModels.readArchived(body)) {
        continue;
      }
      final schedule = MedicineSchedule.of(body);
      if (!schedule.hasTimes) {
        continue;
      }
      for (final at in schedule.occurrences(
        from: start.subtract(const Duration(microseconds: 1)),
        until: end,
      )) {
        final time = _hhmm(at);
        out.add(
          _DoseSlot(
            medicine: medicine,
            at: at,
            day: '${at.year}-${at.month}-${at.day}',
            time: time,
            yesterday: yesterday,
            log: _logs[MedicineShared.slotKey(medicine.id, at, time)],
          ),
        );
      }
    }
    out.sort((a, b) {
      final time = a.at.compareTo(b.at);
      // Updating stock changes the store's most-recent-first order.
      return time == 0 ? a.medicine.id.compareTo(b.medicine.id) : time;
    });
    return out;
  }

  String _slotKey(_DoseSlot slot) =>
      MedicineShared.slotKey(slot.medicine.id, slot.at, slot.time);

  Future<void> _log(_DoseSlot slot, String action) async {
    final key = _slotKey(slot);
    if (_busySlots.contains(key) || _logs.containsKey(key)) {
      return;
    }
    final recordedAt = _now;
    setState(() => _busySlots.add(key));
    try {
      final doseId = await MedicineRepository.log(
        widget.store,
        slot.medicine.id,
        action,
        at: slot.at,
        slot: slot.time,
        recordedAt: recordedAt,
      );
      await _load();
      if (!mounted) return;
      if (doseId == null) {
        nexShowBanner(
          context,
          message: medicineStrings(context, 'slotAlreadyLogged'),
        );
        return;
      }
      _hideUndoBanner?.call();
      _offeredDoseId = doseId;
      final banner = nexShowBanner(
        context,
        message: medicineStrings(
          context,
          action == MedicineModels.taken ? 'takenSaved' : 'skippedSaved',
        ),
        actionLabel: AppLocalizations.of(context).undo,
        actionKey: const ValueKey('medicine-today-undo'),
        onAction: () => unawaited(_undoLog(slot, doseId)),
      );
      _hideUndoBanner = banner?.hide;
    } catch (_) {
      if (mounted) {
        NexBannerHost.of(context)?.show(
          kind: NexBannerKind.failed,
          message: medicineStrings(context, 'saveFailed'),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _busySlots.remove(key));
      }
    }
  }

  Future<void> _confirmLogDeletion(_DoseSlot slot, String doseId) async {
    final confirmed = await nexShowDialog<bool>(
      context: context,
      builder: (context) {
        final s = medicineStrings;
        final l10n = AppLocalizations.of(context);
        final name = MedicineModels.readString(slot.medicine.body, 'name');
        final time = s(context, 'scheduledTime', {
          'time': MedicineFields.hm(context, slot.at),
        });
        return NexAlertDialog(
          title: Text(s(context, 'deleteTodayLogQuestion')),
          content: NexDialogBody(child: Text('$name\n$time')),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(l10n.cancel),
            ),
            TextButton(
              key: const ValueKey('medicine-today-delete-confirm'),
              style: TextButton.styleFrom(
                foregroundColor: Theme.of(context).colorScheme.error,
              ),
              onPressed: () => Navigator.pop(context, true),
              child: Text(l10n.delete),
            ),
          ],
        );
      },
    );
    if (confirmed == true) await _undoLog(slot, doseId);
  }

  Future<void> _undoLog(_DoseSlot slot, String doseId) async {
    final key = _slotKey(slot);
    if (!mounted || _busySlots.contains(key) || _logs[key]?.id != doseId) {
      return;
    }
    setState(() => _busySlots.add(key));
    try {
      await MedicineRepository.deleteDose(
        widget.store,
        slot.medicine.id,
        doseId,
      );
      if (!mounted) {
        return;
      }
      if (_offeredDoseId == doseId) {
        _hideUndoBanner?.call();
        _hideUndoBanner = null;
        _offeredDoseId = null;
      }
      nexShowBanner(context, message: medicineStrings(context, 'logUndone'));
      await _load();
    } catch (_) {
      if (mounted) {
        NexBannerHost.of(context)?.show(
          kind: NexBannerKind.failed,
          message: medicineStrings(context, 'undoFailed'),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _busySlots.remove(key));
      }
    }
  }

  Future<void> _open(ModuleRecord record) async {
    await nexShowSheet<void>(
      context: context,
      builder: (_) => MedicineDetailSheet(store: widget.store, record: record),
    );
  }

  @override
  Widget build(BuildContext context) {
    final strings = medicineStrings;
    final theme = Theme.of(context);
    final now = _now;
    final minute = _minuteOf(now);
    final today = _slotsFor(now, yesterday: false);
    final yesterday = _slotsFor(
      DateTime(now.year, now.month, now.day - 1),
      yesterday: true,
    ).where((slot) => slot.log == null).toList();
    final next = today
        .where((slot) => slot.log == null && !slot.at.isBefore(minute))
        .firstOrNull;
    final logged = today.where((slot) => slot.log != null).length;

    return Scaffold(
      appBar: NexAppBar(title: Text(strings(context, 'today'))),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _loadFailed
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(strings(context, 'loadFailed')),
                  TextButton(
                    onPressed: () => unawaited(_load()),
                    child: Text(strings(context, 'retry')),
                  ),
                ],
              ),
            )
          : today.isEmpty && yesterday.isEmpty
          ? LayoutBuilder(
              builder: (context, constraints) => SingleChildScrollView(
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: constraints.maxHeight),
                  child: NexEmptyState(
                    key: const ValueKey('medicine-today-empty'),
                    icon: Icons.schedule_outlined,
                    message: strings(context, 'todayEmpty'),
                  ),
                ),
              ),
            )
          : NexScrollFrame(
              child: ListView(
                padding: EdgeInsets.fromLTRB(
                  NexSpacing.md,
                  NexSpacing.md,
                  NexSpacing.md,
                  NexSpacing.xl + nexBottomInset(context),
                ),
                children: [
                  if (today.isNotEmpty) ...[
                    _nextDose(context, next, allLogged: logged == today.length),
                    const SizedBox(height: NexSpacing.lg),
                    _todayProgress(
                      context,
                      total: today.length,
                      logged: logged,
                    ),
                    for (final slot in today) _slotRow(context, slot, minute),
                  ],
                  if (yesterday.isNotEmpty) ...[
                    if (today.isNotEmpty) const SizedBox(height: NexSpacing.md),
                    Text(
                      strings(context, 'yesterdayNoRecord'),
                      style: theme.textTheme.titleMedium,
                    ),
                    const SizedBox(height: NexSpacing.sm),
                    for (final slot in yesterday)
                      _slotRow(context, slot, minute),
                  ],
                  const SizedBox(height: NexSpacing.md),
                  Text(
                    strings(context, 'safetyNote'),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
    );
  }

  static String _hhmm(DateTime at) =>
      '${at.hour.toString().padLeft(2, '0')}:'
      '${at.minute.toString().padLeft(2, '0')}';
}
