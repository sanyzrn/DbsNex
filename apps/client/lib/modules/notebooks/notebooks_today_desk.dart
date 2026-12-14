import 'package:flutter/material.dart';
import 'package:nex_client/modules/module_api.dart';

import 'notebook_book.dart';
import 'notebook_catalog.dart';

/// One actual due item scheduled for today from a specific user notebook.
class NotebookTodayItem {
  const NotebookTodayItem({
    required this.book,
    required this.entry,
    required this.due,
    this.timeText,
  });

  final NotebookBook book;
  final NotebookCatalogEntry entry;
  final ModuleDue due;
  final String? timeText;

  /// Stable key unique across books, records, and multiple due fields on the
  /// same record (for example `fitting` and `delivery`).
  String get uniqueKey => '${book.id}:${due.id}';

  String dueLabel(BuildContext context) {
    final persian = Localizations.localeOf(context).languageCode == 'fa';
    final label = persian ? due.labelFa : due.labelEn;
    if (label != null && label.trim().isNotEmpty) return label.trim();
    return persian ? 'موعد' : 'Due';
  }

  String displayTitle(BuildContext context) {
    final title = due.title.trim();
    return title.isNotEmpty ? title : entry.label(context);
  }
}

/// Loads all actual due items for [today] across [books].
///
/// Relies on [notebookDues] with each book's effective template and isolated
/// [NotebookBookStore], so:
/// - Only actual due date fields (`field.due && !field.hidden`) are included
///   (never recording dates or reminder/alarm timestamps).
/// - Completed, archived, and cancelled/no-show pages are excluded.
/// - A single page with multiple due dates today (e.g. fitting and delivery)
///   produces one item per due field with its own localized label.
Future<List<NotebookTodayItem>> loadNotebookTodayItems(
  NexModuleStore rootStore,
  List<NotebookBook> books,
  NotebookCatalog catalog, {
  DateTime? now,
}) async {
  final moment = now ?? DateTime.now();
  final day = DateTime(moment.year, moment.month, moment.day);
  final items = <NotebookTodayItem>[];

  for (final book in books) {
    final entry = catalog.entryFor(book.familyId, book.templateKey);
    if (entry == null) continue;
    final bookStore = NotebookBookStore(
      rootStore,
      bookId: book.id,
      familyId: book.familyId,
    );
    final pages = await bookStore.list('page');
    if (pages.isEmpty) continue;
    final effective = await notebookEffectiveTemplates([
      entry.template,
    ], bookStore);
    final dues = notebookDues(pages, effective, day, day);
    if (dues.isEmpty) continue;

    final pagesById = {for (final page in pages) page.id: page};
    final tplByKey = {for (final tpl in effective) tpl.key: tpl};
    for (final due in dues) {
      final page = pagesById[due.recordId];
      if (page != null && _isDoneInStages(due, page.body)) continue;
      final tpl = page == null ? null : tplByKey[page.body['template']];
      final timeText = (page != null && tpl != null)
          ? _firstTimeValue(tpl, page.body)
          : null;
      items.add(
        NotebookTodayItem(
          book: book,
          entry: entry,
          due: due,
          timeText: timeText,
        ),
      );
    }
  }

  items.sort((a, b) {
    final ta = a.timeText ?? '';
    final tb = b.timeText ?? '';
    if (ta.isNotEmpty != tb.isNotEmpty) return ta.isNotEmpty ? -1 : 1;
    if (ta != tb) return ta.compareTo(tb);
    final bookCmp = a.book.name.compareTo(b.book.name);
    if (bookCmp != 0) return bookCmp;
    final titleCmp = a.due.title.compareTo(b.due.title);
    if (titleCmp != 0) return titleCmp;
    return a.due.id.compareTo(b.due.id);
  });
  return items;
}

bool _isDoneInStages(ModuleDue due, Map<String, Object?> body) {
  final stages = body['stages'];
  if (stages is! List) return false;
  if (stages.contains('deliver')) return true;
  if (due.kind == 'tailoring.fitting' && stages.contains('fit')) return true;
  return false;
}

String? _firstTimeValue(NotebookTemplate template, Map<String, Object?> body) {
  for (final field in template.fields) {
    if (field.hidden || field.input != NotebookInput.time) continue;
    final raw = body[field.key];
    if (raw is String && raw.trim().isNotEmpty) return raw.trim();
  }
  return null;
}

/// Compact "Today's desk" card shown at the top of the Notebooks home screen
/// so the user sees today's appointments, fittings, and deliveries at a glance
/// and reaches any exact page in one tap while keeping the shelf primary.
class NotebooksTodayDesk extends StatefulWidget {
  const NotebooksTodayDesk({
    super.key,
    required this.items,
    required this.today,
    required this.onOpenItem,
  });

  final List<NotebookTodayItem> items;
  final DateTime today;
  final ValueChanged<NotebookTodayItem> onOpenItem;

  @override
  State<NotebooksTodayDesk> createState() => _NotebooksTodayDeskState();
}

class _NotebooksTodayDeskState extends State<NotebooksTodayDesk> {
  static const _collapsedLimit = 4;
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final fa = Localizations.localeOf(context).languageCode == 'fa';
    final accent = nexModuleAccent(context, 'notebooks');
    final items = widget.items;
    final visible = _expanded || items.length <= _collapsedLimit
        ? items
        : items.take(_collapsedLimit).toList();
    final remaining = items.length - visible.length;
    final dateLabel = nexModuleDateLabel(context, widget.today);

    if (items.isEmpty) {
      return Container(
        key: const ValueKey('notebooks-today-desk'),
        decoration: BoxDecoration(
          color: theme.colorScheme.surfaceContainerLowest,
          borderRadius: BorderRadius.circular(NexRadius.lg),
          border: Border.all(
            color: theme.colorScheme.outlineVariant.withValues(alpha: 0.45),
          ),
        ),
        padding: const EdgeInsets.symmetric(
          horizontal: NexSpacing.md,
          vertical: NexSpacing.sm,
        ),
        child: Row(
          key: const ValueKey('notebooks-today-empty'),
          children: [
            Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(NexRadius.sm),
              ),
              child: Icon(
                Icons.event_available_outlined,
                size: 16,
                color: accent,
              ),
            ),
            const SizedBox(width: NexSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    fa ? 'میز کار امروز' : 'Today’s desk',
                    style: theme.textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    fa
                        ? 'امروز نوبت، پرو یا تحویلی ثبت نشده است.'
                        : 'No appointments, fittings, or deliveries due today.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      key: const ValueKey('notebooks-today-desk'),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(NexRadius.lg),
        border: Border.all(color: accent.withValues(alpha: 0.28)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              NexSpacing.md,
              NexSpacing.sm,
              NexSpacing.md,
              NexSpacing.xs,
            ),
            child: Row(
              children: [
                Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.13),
                    borderRadius: BorderRadius.circular(NexRadius.sm),
                  ),
                  child: Icon(Icons.today_outlined, size: 16, color: accent),
                ),
                const SizedBox(width: NexSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        fa ? 'میز کار امروز' : 'Today’s desk',
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        dateLabel,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  key: const ValueKey('notebooks-today-count'),
                  padding: const EdgeInsets.symmetric(
                    horizontal: NexSpacing.sm,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(NexRadius.pill),
                  ),
                  child: Text(
                    fa
                        ? '${nexDigits('${items.length}', persian: true)} مورد'
                        : '${items.length} due',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: accent,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
          for (var i = 0; i < visible.length; i++) ...[
            if (i > 0)
              Divider(
                height: 1,
                indent: NexSpacing.md,
                endIndent: NexSpacing.md,
                color: theme.colorScheme.outlineVariant.withValues(alpha: 0.35),
              ),
            _TodayDeskRow(
              item: visible[i],
              persian: fa,
              onTap: () => widget.onOpenItem(visible[i]),
            ),
          ],
          if (items.length > _collapsedLimit)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                NexSpacing.sm,
                0,
                NexSpacing.sm,
                NexSpacing.xs,
              ),
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton(
                  key: const ValueKey('notebooks-today-toggle'),
                  onPressed: () => setState(() => _expanded = !_expanded),
                  child: Text(
                    _expanded
                        ? (fa ? 'نمایش کمتر' : 'Show less')
                        : (fa
                              ? 'نمایش ${nexDigits('$remaining', persian: true)} مورد دیگر'
                              : 'Show $remaining more'),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _TodayDeskRow extends StatelessWidget {
  const _TodayDeskRow({
    required this.item,
    required this.persian,
    required this.onTap,
  });

  final NotebookTodayItem item;
  final bool persian;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = nexModuleAccent(context, item.book.familyId);
    final title = item.displayTitle(context);
    final dueLabel = item.dueLabel(context);
    final subtitle = item.timeText == null
        ? item.book.name
        : '${item.book.name} · ${nexDigits(item.timeText!, persian: persian)}';

    return InkWell(
      key: ValueKey('today-desk-item-${item.book.id}-${item.due.id}'),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: NexSpacing.md,
          vertical: NexSpacing.sm,
        ),
        child: Row(
          children: [
            Container(
              width: 3.5,
              height: 36,
              decoration: BoxDecoration(
                color: accent,
                borderRadius: BorderRadius.circular(NexRadius.pill),
              ),
            ),
            const SizedBox(width: NexSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(width: NexSpacing.xs),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: accent.withValues(alpha: 0.13),
                          borderRadius: BorderRadius.circular(NexRadius.pill),
                        ),
                        child: Text(
                          dueLabel,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: accent,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      Icon(
                        item.entry.template.icon,
                        size: 13,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: NexSpacing.xs),
            Icon(
              persian ? Icons.chevron_left : Icons.chevron_right,
              size: 18,
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ],
        ),
      ),
    );
  }
}
