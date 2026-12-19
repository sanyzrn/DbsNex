import 'package:flutter/material.dart';
import 'package:nex_ui/nex_ui.dart';

import '../l10n/app_localizations.dart';
import '../modules/module_dates.dart';
import '../modules/module_hero.dart';
import '../modules/module_notebooks_shelf.dart';
import '../modules/module_shared.dart';
import '../modules/nex_module_store.dart';
import '../modules/nex_stored_module.dart';
import '../modules/words/words_review_page.dart';
import '../platform/module_notification.dart';
import '../platform/module_notification_route.dart';
import '../platform/nex_preferences.dart';
import '../platform/nex_services.dart';
import 'nex_dialog.dart';
import 'nex_shelf.dart';

/// Opens the tapped module's local preview, then follows the chosen action.
Future<void> nexShowModulePeek(
  BuildContext context, {
  required NexStoredModule module,
  required NexServices services,
  required NexPreferences preferences,
}) async {
  final action = await nexShowSheet<Object>(
    context: context,
    builder: (_) => ModulePeek(
      module: module,
      services: services,
      preferences: preferences,
    ),
  );
  if (action == null || !context.mounted) return;
  if (action is NexModuleTarget) {
    await nexOpenModuleNotification(
      context,
      target: action,
      services: services,
      preferences: preferences,
    );
    return;
  }

  if (!module.available || !module.isOn(preferences)) return;
  await Navigator.of(context).push(
    NexPageRoute<void>(
      builder: (_) => action == _PeekAction.review
          ? NexModuleCalendar(
              solar: preferences.solarCalendar,
              child: WordsReviewPage(
                store: NexModuleStore(services, module.id),
              ),
            )
          : module.open(services: services, preferences: preferences),
    ),
  );
}

enum _PeekAction { open, review }

class ModulePeek extends StatefulWidget {
  const ModulePeek({
    super.key,
    required this.module,
    required this.services,
    required this.preferences,
    this.clock,
  });

  final NexStoredModule module;
  final NexServices services;
  final NexPreferences preferences;
  final DateTime Function()? clock;

  static const ahead = Duration(days: 31);

  @override
  State<ModulePeek> createState() => _ModulePeekState();
}

class _ModulePeekState extends State<ModulePeek> {
  late final _now = widget.clock?.call() ?? DateTime.now();
  late final _today = DateUtils.dateOnly(_now);
  Future<(ModuleGlance?, List<ModuleDue>)>? _data;
  String? _locale;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final l = AppLocalizations.of(context);
    if (_locale == l.localeName) return;
    _locale = l.localeName;
    _data = _load(l);
  }

  Future<(ModuleGlance?, List<ModuleDue>)> _load(AppLocalizations l) async {
    final store = NexModuleStore(widget.services, widget.module.id);
    ModuleGlance? glance;
    var dues = const <ModuleDue>[];
    try {
      glance = await widget.module.glance(store, l, _now);
    } catch (_) {
      // The module itself still opens if local storage is unavailable.
    }
    try {
      dues = [
        for (final due in await widget.module.dues(
          store,
          _today.subtract(const Duration(days: 60)),
          _today.add(ModulePeek.ahead),
        ))
          if (!due.isOver(_today)) due,
      ]..sort((a, b) => a.at.compareTo(b.at));
    } catch (_) {}
    return (glance, dues);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final accent = nexModuleAccent(context, widget.module.id);
    final title = widget.module.title(l);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        NexSpacing.md,
        NexSpacing.sm,
        NexSpacing.md,
        NexSpacing.md,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Flexible(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      NexIconTile(widget.module.icon, color: accent),
                      const SizedBox(width: NexSpacing.sm),
                      Expanded(
                        child: Text(title, style: theme.textTheme.titleLarge),
                      ),
                      if (NexDesktopScope.isDesktop(context))
                        CloseButton(
                          onPressed: () => Navigator.maybePop(context),
                        ),
                    ],
                  ),
                  const SizedBox(height: NexSpacing.md),
                  FutureBuilder<(ModuleGlance?, List<ModuleDue>)>(
                    future: _data,
                    builder: (context, snapshot) {
                      if (!snapshot.hasData) {
                        final reduced = MediaQuery.disableAnimationsOf(context);
                        // Leave the full-module action available while loading.
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          spacing: NexSpacing.sm,
                          children: [
                            Text(
                              l.pinModuleLoading,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                            ExcludeSemantics(
                              child: LinearProgressIndicator(
                                value: reduced ? 0.35 : null,
                                minHeight: NexSpacing.xs,
                                borderRadius: BorderRadius.circular(
                                  NexRadius.pill,
                                ),
                                color: accent,
                                backgroundColor: accent.withValues(alpha: 0.16),
                              ),
                            ),
                          ],
                        );
                      }
                      final (glance, dues) = snapshot.data!;
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        spacing: NexSpacing.md,
                        children: [
                          if (glance != null)
                            _PeekSpotlight(glance: glance, accent: accent),
                          if (dues.isNotEmpty)
                            _PeekAgenda(
                              module: widget.module,
                              dues: dues,
                              today: _today,
                            ),
                          if (glance != null && glance.facts.isNotEmpty)
                            _PeekFacts(facts: glance.facts),
                          if (glance == null && dues.isEmpty)
                            Text(
                              l.peekNothing,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                        ],
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: NexSpacing.md),
          FilledButton.icon(
            key: const ValueKey('peek-open'),
            onPressed: () => Navigator.of(context).pop(_PeekAction.open),
            icon: const Icon(Icons.arrow_forward_rounded),
            label: Text(l.peekOpen(title)),
          ),
        ],
      ),
    );
  }
}

class _PeekSpotlight extends StatelessWidget {
  const _PeekSpotlight({required this.glance, required this.accent});

  final ModuleGlance glance;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return NexSurface(
      color: Color.alphaBlend(
        accent.withValues(alpha: 0.10),
        colors.surfaceContainerLow,
      ),
      border: BorderSide(color: accent.withValues(alpha: 0.35)),
      child: Padding(
        padding: const EdgeInsets.all(NexSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: NexSpacing.xs,
          children: [
            Text(
              glance.headline,
              textDirection: nexDirectionOf(glance.headline),
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            if (glance.detail case final detail?)
              Text(
                detail,
                textDirection: nexDirectionOf(detail),
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
            if (glance.progress case final progress?)
              Padding(
                padding: const EdgeInsets.only(top: NexSpacing.sm),
                child: ExcludeSemantics(
                  // The metric above already says the same thing.
                  child: LinearProgressIndicator(
                    value: progress.clamp(0.0, 1.0),
                    minHeight: NexSpacing.xs,
                    borderRadius: BorderRadius.circular(NexRadius.pill),
                    color: accent,
                    backgroundColor: accent.withValues(alpha: 0.16),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _PeekAgenda extends StatelessWidget {
  const _PeekAgenda({
    required this.module,
    required this.dues,
    required this.today,
  });

  final NexStoredModule module;
  final List<ModuleDue> dues;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    // Notebook templates have named due fields. Preserve those labels in
    // Peek, with the private page title covered until the notebook opens.
    final notebook = module is NotebookShelfModule || module.id == 'notebooks';
    final private = dues.where((due) => due.private && !notebook);
    final visible = dues.where((due) => !due.private || notebook);
    const limit = 4;
    final rows = [
      if (private.isNotEmpty)
        _AgendaRow(
          title: l.peekPrivateDates(private.length),
          when: nexDueWhen(l, private.first.at, today),
          late: private.first.at.isBefore(today),
          icon: Icons.lock_outline,
          onTap: () => Navigator.of(context).pop(_PeekAction.open),
        ),
      for (final due in visible.take(limit)) _dueRow(context, due, l),
    ];
    final more = visible.length - limit;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        NexShelfHeading(icon: Icons.event_outlined, title: l.peekComing),
        const SizedBox(height: NexSpacing.sm),
        for (final (index, row) in rows.indexed)
          NexGroupedRow(index: index, count: rows.length, child: row),
        if (more > 0)
          Padding(
            padding: const EdgeInsetsDirectional.only(
              start: NexSpacing.md,
              top: NexSpacing.sm,
            ),
            child: Text(
              l.toolDatesMore(more),
              style: theme.textTheme.labelSmall,
            ),
          ),
      ],
    );
  }

  Widget _dueRow(BuildContext context, ModuleDue due, AppLocalizations l) {
    final label =
        module.dueLabel(l, due.kind) ??
        due.labelFor(persian: l.localeName.startsWith('fa'));
    final name = due.private ? '' : due.title;
    final title = switch (label) {
      null => name,
      final label when name.isEmpty => label,
      final label => l.toolDatesWhat(name, label),
    };
    final action = _dueAction(due);
    return _AgendaRow(
      title: title.isEmpty ? module.title(l) : title,
      when: nexDueWhen(l, due.at, today),
      late: due.at.isBefore(today),
      icon: action == _PeekAction.review
          ? Icons.school_outlined
          : Icons.event_outlined,
      onTap: action == null ? null : () => Navigator.of(context).pop(action),
    );
  }

  Object? _dueAction(ModuleDue due) {
    if (module.id == 'words' && due.kind.startsWith('words-review:')) {
      return _PeekAction.review;
    }
    if (due.recordId.isEmpty) return null;
    final kind = due.recordKind;
    final supported = switch ((module.id, kind)) {
      ('habits', 'habit') => due.kind == 'habit',
      ('occasions', 'occasion') ||
      ('lent_borrowed', 'loan') ||
      ('parking', 'session') ||
      ('maintenance', 'asset') ||
      ('warranty', 'warranty') => true,
      ('notebooks', final kind) =>
        kind.startsWith('b:') && kind.endsWith(':page'),
      (_, 'page') => module is NotebookShelfModule,
      _ => false,
    };
    if (!supported) return null;
    return NexModuleTarget(module.id, kind: kind, id: due.recordId);
  }
}

class _AgendaRow extends StatelessWidget {
  const _AgendaRow({
    required this.title,
    required this.when,
    required this.late,
    required this.icon,
    this.onTap,
  });

  final String title;
  final String when;
  final bool late;
  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final tint = late ? colors.error : colors.onSurfaceVariant;
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: nexMinTapTarget),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: NexSpacing.md,
            vertical: NexSpacing.sm,
          ),
          child: Row(
            children: [
              Icon(icon, size: 18, color: tint),
              const SizedBox(width: NexSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: Text(
                        title,
                        textDirection: nexDirectionOf(title),
                        style: theme.textTheme.bodyMedium,
                      ),
                    ),
                    Text(
                      when,
                      style: theme.textTheme.labelMedium?.copyWith(color: tint),
                    ),
                  ],
                ),
              ),
              if (onTap != null) ...[
                const SizedBox(width: NexSpacing.sm),
                Icon(
                  Icons.arrow_forward_rounded,
                  size: 18,
                  color: colors.onSurfaceVariant,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _PeekFacts extends StatefulWidget {
  const _PeekFacts({required this.facts});

  final List<ModuleGlanceFact> facts;

  @override
  State<_PeekFacts> createState() => _PeekFactsState();
}

class _PeekFactsState extends State<_PeekFacts> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    const limit = 4;
    final shown = _expanded ? widget.facts : widget.facts.take(limit);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        NexShelfHeading(icon: Icons.list_alt_outlined, title: l.peekFacts),
        const SizedBox(height: NexSpacing.sm),
        for (final (index, fact) in shown.indexed)
          NexGroupedRow(
            index: index,
            count: shown.length,
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: NexSpacing.md,
                vertical: NexSpacing.sm,
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: Text(
                        fact.label,
                        textDirection: nexDirectionOf(fact.label),
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ),
                  if (fact.value.isNotEmpty) ...[
                    const SizedBox(width: NexSpacing.sm),
                    Flexible(
                      child: Align(
                        alignment: AlignmentDirectional.centerEnd,
                        child: Text(
                          fact.value,
                          textDirection: nexDirectionOf(fact.value),
                          style: fact.strong
                              ? theme.textTheme.titleSmall
                              : theme.textTheme.bodyMedium,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        if (widget.facts.length > limit)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              onPressed: () {
                nexTick();
                setState(() => _expanded = !_expanded);
              },
              icon: Icon(_expanded ? Icons.expand_less : Icons.expand_more),
              label: Text(
                _expanded
                    ? l.peekFewerFacts
                    : l.toolDatesMore(widget.facts.length - limit),
              ),
            ),
          ),
      ],
    );
  }
}
