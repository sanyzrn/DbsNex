part of 'notebooks_home.dart';

({String en, String fa})? _computeBookInsight({
  required String familyId,
  required NotebookTemplate template,
  required List<ModuleRecord> activePages,
  required int todayCount,
  required int overdueCount,
  required DateTime day,
}) {
  if (activePages.isEmpty) return null;
  if (overdueCount > 0) {
    return (
      en: '$overdueCount overdue',
      fa: '${nexDigits('$overdueCount', persian: true)} مورد عقب‌افتاده',
    );
  }
  if (todayCount > 0) {
    return (
      en: '$todayCount due today',
      fa: '${nexDigits('$todayCount', persian: true)} مورد امروز',
    );
  }
  if (template.orderAmounts) {
    var open = 0;
    for (final page in activePages) {
      final settlement = notebookOrderSettlement(page.body);
      final outstanding = settlement.state == NotebookOrderState.unpaid
          ? settlement.total
          : settlement.balance;
      if (outstanding != null && outstanding > BigInt.zero) open++;
    }
    if (open > 0) {
      return (
        en: open == 1 ? '1 open balance' : '$open open balances',
        fa: '${nexDigits('$open', persian: true)} سفارش با مانده',
      );
    }
  }
  if (familyId == 'my_library') {
    final reading = activePages
        .where((p) => notebookText(p.body['state']) == 'reading')
        .length;
    if (reading > 0) {
      return (
        en: reading == 1 ? '1 currently reading' : '$reading currently reading',
        fa: '${nexDigits('$reading', persian: true)} کتاب در حال خواندن',
      );
    }
  }
  final latestTitle = template.title(activePages.first.body);
  if (latestTitle.isNotEmpty) {
    return (en: latestTitle, fa: latestTitle);
  }
  return null;
}

String? _matchingSnippet(Map<String, Object?> body, String q) {
  for (final part in _searchableParts(body)) {
    if (nexSearchFold(part).toLowerCase().contains(q)) {
      final clean = part.replaceAll(RegExp(r'\s+'), ' ').trim();
      return clean.length <= 72 ? clean : '${clean.substring(0, 71)}…';
    }
  }
  return null;
}

Iterable<String> _searchableParts(Object? value) sync* {
  if (value is String && value.trim().isNotEmpty) yield value;
  if (value is List) {
    for (final entry in value) {
      yield* _searchableParts(entry);
    }
  }
  if (value is Map) {
    for (final entry in value.entries) {
      if (!const {'template', 'id'}.contains(entry.key)) {
        yield* _searchableParts(entry.value);
      }
    }
  }
}

class _FamilyExplorerGrid extends StatelessWidget {
  const _FamilyExplorerGrid({
    required this.catalog,
    required this.persian,
    required this.onSelectFamily,
  });

  final NotebookCatalog catalog;
  final bool persian;
  final ValueChanged<NotebookCatalogFamily> onSelectFamily;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 560 ? 3 : 2;
        final spacing = NexSpacing.sm;
        final itemWidth =
            (constraints.maxWidth - spacing * (columns - 1)) / columns;
        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: [
            for (final family in catalog.families)
              SizedBox(
                width: itemWidth,
                child: Material(
                  color: theme.colorScheme.surfaceContainerLowest,
                  borderRadius: BorderRadius.circular(NexRadius.lg),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    key: ValueKey('explore-family-${family.id}'),
                    onTap: () => onSelectFamily(family),
                    child: Container(
                      padding: const EdgeInsets.all(NexSpacing.sm),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(NexRadius.lg),
                        border: Border.all(
                          color: theme.colorScheme.outlineVariant.withValues(
                            alpha: 0.45,
                          ),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                width: 32,
                                height: 32,
                                decoration: BoxDecoration(
                                  color: nexModuleAccent(
                                    context,
                                    family.id,
                                  ).withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(
                                    NexRadius.sm,
                                  ),
                                ),
                                child: Icon(
                                  family.icon,
                                  size: 18,
                                  color: nexModuleAccent(context, family.id),
                                ),
                              ),
                              const Spacer(),
                              Text(
                                persian
                                    ? '${nexDigits('${family.templates.length}', persian: true)} قالب'
                                    : '${family.templates.length}',
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: nexModuleAccent(context, family.id),
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: NexSpacing.xs),
                          Text(
                            family.label(context),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            family.tagline(context),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _NotebookBookCard extends StatelessWidget {
  const _NotebookBookCard({
    required this.summary,
    required this.persian,
    required this.onOpen,
    required this.onQuickAdd,
    required this.onTogglePin,
    required this.onRename,
    required this.onDelete,
  });

  final _BookSummary summary;
  final bool persian;
  final VoidCallback onOpen;
  final VoidCallback onQuickAdd;
  final VoidCallback onTogglePin;
  final VoidCallback onRename;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final book = summary.book;
    final entry = summary.entry;
    final accent = nexModuleAccent(context, book.familyId);
    final templateTitle = entry?.label(context) ?? book.templateKey;
    final familyTitle = entry?.family.label(context) ?? book.familyId;
    final pageCount = summary.pageCount;
    final pagesLabel = persian
        ? '${nexDigits('$pageCount', persian: true)} برگه'
        : (pageCount == 1 ? '1 page' : '$pageCount pages');
    final insight = persian ? summary.insightFa : summary.insightEn;
    final freshLabel =
        entry?.template.noun.fresh.inContext(context) ??
        (persian ? 'افزودن برگه' : 'New entry');

    return Padding(
      padding: const EdgeInsets.only(bottom: NexSpacing.sm),
      child: Material(
        color: theme.colorScheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(NexRadius.lg),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: ValueKey('notebook-book-${book.id}'),
          onTap: onOpen,
          child: Container(
            decoration: BoxDecoration(
              border: Border.all(
                color: book.pinned
                    ? accent.withValues(alpha: 0.42)
                    : theme.colorScheme.outlineVariant.withValues(alpha: 0.45),
              ),
              borderRadius: BorderRadius.circular(NexRadius.lg),
            ),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(width: 4, color: accent),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsetsDirectional.fromSTEB(
                        NexSpacing.sm,
                        NexSpacing.md,
                        NexSpacing.xs,
                        NexSpacing.md,
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 46,
                            height: 46,
                            decoration: BoxDecoration(
                              color: accent.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(NexRadius.md),
                            ),
                            child: Icon(
                              entry?.template.icon ?? Icons.book_outlined,
                              color: accent,
                            ),
                          ),
                          const SizedBox(width: NexSpacing.md),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Row(
                                  children: [
                                    if (book.pinned) ...[
                                      Icon(
                                        Icons.push_pin,
                                        size: 14,
                                        color: accent,
                                      ),
                                      const SizedBox(width: 4),
                                    ],
                                    Expanded(
                                      child: Text(
                                        book.name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: theme.textTheme.titleMedium
                                            ?.copyWith(
                                              fontWeight: FontWeight.w600,
                                            ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '$templateTitle · $familyTitle',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: theme.colorScheme.onSurfaceVariant,
                                  ),
                                ),
                                if (insight != null && insight.isNotEmpty) ...[
                                  const SizedBox(height: 2),
                                  Text(
                                    insight,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      color: summary.overdueCount > 0
                                          ? theme.colorScheme.error
                                          : accent,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          const SizedBox(width: NexSpacing.xs),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: NexSpacing.sm,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: accent.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(
                                NexRadius.pill,
                              ),
                            ),
                            child: Text(
                              pagesLabel,
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: accent,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          IconButton(
                            key: ValueKey('notebook-book-add-${book.id}'),
                            tooltip: freshLabel,
                            visualDensity: VisualDensity.compact,
                            icon: Icon(Icons.add_circle_outline, color: accent),
                            onPressed: onQuickAdd,
                          ),
                          NexPopupMenuButton<String>(
                            key: ValueKey('notebook-book-menu-${book.id}'),
                            onSelected: (action) {
                              if (action == 'pin') onTogglePin();
                              if (action == 'add') onQuickAdd();
                              if (action == 'rename') onRename();
                              if (action == 'delete') onDelete();
                            },
                            itemBuilder: (context) => [
                              nexMenuItem(
                                value: 'pin',
                                icon: book.pinned
                                    ? Icons.push_pin
                                    : Icons.push_pin_outlined,
                                label: book.pinned
                                    ? (persian ? 'برداشتن سنجاق' : 'Unpin')
                                    : (persian
                                          ? 'سنجاق به بالا'
                                          : 'Pin to top'),
                              ),
                              nexMenuItem(
                                value: 'add',
                                icon: Icons.add_circle_outline,
                                label: freshLabel,
                              ),
                              nexMenuItem(
                                value: 'rename',
                                icon: Icons.edit_outlined,
                                label: persian ? 'تغییر نام' : 'Rename',
                              ),
                              nexMenuItem(
                                value: 'delete',
                                icon: Icons.delete_outline,
                                label: persian ? 'حذف دفتر' : 'Delete notebook',
                                destructive: true,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CrossBookEntryMatchCard extends StatelessWidget {
  const _CrossBookEntryMatchCard({
    required this.match,
    required this.persian,
    required this.onTap,
  });

  final _SearchMatch match;
  final bool persian;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = nexModuleAccent(context, match.book.familyId);
    return Padding(
      padding: const EdgeInsets.only(bottom: NexSpacing.xs),
      child: Material(
        color: theme.colorScheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(NexRadius.md),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: ValueKey(
            'notebook-entry-match-${match.book.id}-${match.record.id}',
          ),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(
              horizontal: NexSpacing.md,
              vertical: NexSpacing.sm,
            ),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(NexRadius.md),
              border: Border.all(
                color: theme.colorScheme.outlineVariant.withValues(alpha: 0.4),
              ),
            ),
            child: Row(
              children: [
                Icon(match.entry.template.icon, size: 18, color: accent),
                const SizedBox(width: NexSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        match.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${match.book.name} · ${match.snippet}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  persian ? Icons.chevron_left : Icons.chevron_right,
                  size: 18,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
