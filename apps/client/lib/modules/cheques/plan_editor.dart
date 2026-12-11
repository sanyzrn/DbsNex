import 'dart:async';

import 'package:flutter/material.dart';
import 'package:nex_client/modules/module_api.dart';

import 'plan_model.dart';
import 'plan_repository.dart';
import 'repository.dart';
import 'privacy.dart';
import 'reminders.dart';
import 'strings.dart';
import 'values.dart';
import 'widgets.dart';
import 'draft_guard.dart';
import 'editor_options.dart';
import 'amount_field.dart';
import 'irr_unit.dart';

class PlanEditor extends StatefulWidget {
  const PlanEditor({super.key, required this.repo, this.plan});
  final PlanRepository repo;
  final InstalmentPlan? plan;
  @override
  State<PlanEditor> createState() => _PlanEditorState();
}

class _PlanEditorState extends State<PlanEditor> {
  late final fields = {
    'title': TextEditingController(text: widget.plan?.title ?? ''),
    'total': TextEditingController(text: widget.plan?.total?.toString() ?? ''),
    'count': TextEditingController(text: '${widget.plan?.count ?? 4}'),
    'before': TextEditingController(
      text: '${widget.plan?.raw['beforeDays'] ?? 3}',
    ),
    'months': TextEditingController(text: '${widget.plan?.months ?? 1}'),
  };
  late DateTime day = widget.plan?.first ?? DateTime.now();
  late String calendar = widget.plan?.raw['calendar'] as String? ?? 'jalali',
      id = widget.plan?.id ?? widget.repo.store.newId();
  late bool remind = widget.plan?.raw['remind'] == true;
  late int minutes = widget.plan?.raw['minutes'] as int? ?? 540;
  late final draft = NexModuleFormDraft(
    widget.repo.store,
    'plan:${widget.plan?.id ?? 'new'}',
    widget.plan?.raw ?? const {},
    fields,
    () => {
      'recordId': id,
      'day': chequeDayKey(day),
      'calendar': calendar,
      'remind': remind,
      'minutes': minutes,
    },
  );
  bool loading = true, failed = false, busy = false;
  String? error;
  InstalmentPlan? committed;
  @override
  void initState() {
    super.initState();
    unawaited(load());
  }

  Future<void> load() async {
    final data = await draft.load();
    if (!mounted) return;
    if (draft.loadFailed) {
      setState(() {
        loading = false;
        failed = true;
      });
      return;
    }
    if (data != null) {
      draft.apply(data);
      day = chequeDay(data['day']) ?? day;
      if (['jalali', 'gregorian'].contains(data['calendar'])) {
        calendar = data['calendar'] as String;
      }
      if (widget.plan == null && data['recordId'] is String) {
        id = data['recordId'] as String;
      }
      remind = data['remind'] == true;
      if (data['minutes'] case final int value
          when value >= 0 && value < 1440) {
        minutes = value;
      }
    }
    final before = int.tryParse(chequeDigits(fields['before']!.text));
    if (!{
      1,
      3,
      7,
      14,
      30,
      if (widget.plan != null) widget.plan!.raw['beforeDays'],
    }.contains(before)) {
      fields['before']!.text = '3';
    }
    draft.start();
    setState(() {
      loading = false;
      failed = false;
    });
  }

  @override
  void dispose() {
    draft.close();
    for (final c in fields.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> save() async {
    if (busy || loading || failed) return;
    setState(() => busy = true);
    try {
      committed ??= await widget.repo.save(id, widget.plan?.raw, {
        'title': fields['title']!.text.trim(),
        'totalRial':
            editableAmount(
              fields['total']!.text,
              'rial',
              original: widget.plan?.total,
            )?.toString() ??
            '',
        'count': int.tryParse(chequeDigits(fields['count']!.text)) ?? 0,
        'months': int.tryParse(chequeDigits(fields['months']!.text)) ?? 0,
        'first': chequeDayKey(day),
        'calendar': calendar,
        'remind': remind,
        'beforeDays': int.tryParse(chequeDigits(fields['before']!.text)) ?? -1,
        'minutes': minutes,
      });
      if (!await draft.clear()) {
        if (mounted) {
          setState(() {
            busy = false;
            error = chequeStrings(context, 'cleanup');
          });
        }
        return;
      }
      if (mounted) {
        final now = DateTime.now();
        final today = DateUtils.dateOnly(now);
        final saved = committed!;
        final cheques = saved.cheques();
        final hasOpenCurrent = cheques.any(
          (c) =>
              !c.closed && c.actionDay != null && !c.actionDay!.isBefore(today),
        );
        final missed =
            saved.raw['remind'] == true &&
            hasOpenCurrent &&
            cheques.every((c) => chequeAlarmPlan(c, now).isEmpty);
        var ok = false;
        try {
          ok = await renewPlans(
            widget.repo.store,
            AppLocalizations.of(context),
            planId: id,
            now: now,
          );
        } catch (_) {
          ok = false;
        }
        if (mounted) {
          if (!ok || missed) {
            nexShowBanner(
              context,
              message: chequeStrings(
                context,
                ok ? 'planRemindElapsed' : 'remindError',
              ),
              kind: NexBannerKind.failed,
            );
          }
          Navigator.pop(context);
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          busy = false;
          error = chequeStrings(
            context,
            e is ChequeFailure ? e.code : 'saveError',
          );
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = chequeStrings;
    return DraftGuard(
      draft: draft,
      busy: () => busy || loading,
      child: Scaffold(
        appBar: NexAppBar(
          title: Text(s(context, widget.plan == null ? 'addPlan' : 'editPlan')),
          actions: const [ChequePrivacyButton()],
        ),
        body: failed
            ? NexEmptyState(
                icon: Icons.refresh,
                message: s(context, 'readError'),
                action: TextButton(
                  onPressed: load,
                  child: Text(s(context, 'retry')),
                ),
              )
            : ListView(
                padding: const EdgeInsets.all(NexSpacing.md),
                children: [
                  AbsorbPointer(
                    absorbing: loading || busy || committed != null,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        TextButton(
                          onPressed: () {
                            setState(() {
                              fields['count']!.text = '4';
                              fields['months']!.text = '1';
                            });
                            draft.changed();
                          },
                          child: Text(s(context, 'bnpl')),
                        ),
                        for (final k in fields.keys.where((k) => k != 'before'))
                          Padding(
                            padding: const EdgeInsets.only(
                              bottom: NexSpacing.md,
                            ),
                            child: ChequePrivateInput(
                              hidden: k == 'total' && chequeHidden(context),
                              child: k == 'total'
                                  ? AmountField(
                                      fieldKey: const ValueKey('plan-total'),
                                      controller: fields[k]!,
                                      currency: 'IRR',
                                      digits: 0,
                                      unit: IrrUnit.rial,
                                      label: s(context, 'plan_total'),
                                    )
                                  : NexTextField(
                                      key: ValueKey('plan-$k'),
                                      controller: fields[k]!,
                                      minLines: 1,
                                      maxLines: 1,
                                      maxLength: k == 'title' ? 100 : 32,
                                      keyboardType: k == 'title'
                                          ? TextInputType.text
                                          : TextInputType.number,
                                      decoration: InputDecoration(
                                        labelText: s(context, 'plan_$k'),
                                        counterText: '',
                                      ),
                                    ),
                            ),
                          ),
                        Text(s(context, 'planHint')),
                        DropdownButtonFormField<int>(
                          isExpanded: true,
                          borderRadius: nexDropdownRadius,
                          dropdownColor: nexDropdownColor(context),
                          initialValue:
                              int.tryParse(
                                chequeDigits(fields['before']!.text),
                              ) ??
                              3,
                          decoration: InputDecoration(
                            labelText: s(context, 'plan_before'),
                          ),
                          items: [
                            for (final d in {
                              1,
                              3,
                              7,
                              14,
                              30,
                              if (widget.plan != null)
                                widget.plan!.raw['beforeDays'] as int,
                            })
                              DropdownMenuItem(
                                value: d,
                                child: Text(s(context, 'remindDays', {'n': d})),
                              ),
                          ],
                          onChanged: (d) {
                            if (d != null) {
                              fields['before']!.text = '$d';
                              draft.changed();
                            }
                          },
                        ),
                        ChequeChoices(
                          values: const ['jalali', 'gregorian'],
                          value: calendar,
                          onChanged: (v) {
                            setState(() => calendar = v);
                            draft.changed();
                          },
                        ),
                        TextButton.icon(
                          onPressed: () async {
                            final d = await nexPickModuleDate(
                              context,
                              initial: day,
                              first: DateTime(1900),
                              last: DateTime(2090),
                            );
                            if (d != null && mounted) {
                              setState(() => day = d);
                              draft.changed();
                            }
                          },
                          icon: const Icon(Icons.calendar_month_outlined),
                          label: Text(nexModuleDateLabel(context, day)),
                        ),
                        SwitchListTile.adaptive(
                          value: remind,
                          onChanged: (v) {
                            setState(() => remind = v);
                            draft.changed();
                          },
                          title: Text(s(context, 'remind')),
                        ),
                        if (remind)
                          ChequeReminderTime(
                            minutes: minutes,
                            onChanged: (value) {
                              setState(() => minutes = value);
                              draft.changed();
                            },
                          ),
                      ],
                    ),
                  ),
                  if (error != null) Text(error!),
                  FilledButton(
                    onPressed: loading || busy ? null : save,
                    child: Text(s(context, 'savePlan')),
                  ),
                ],
              ),
      ),
    );
  }
}
