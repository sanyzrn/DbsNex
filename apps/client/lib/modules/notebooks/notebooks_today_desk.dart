import 'package:flutter/material.dart';
import 'package:nex_client/modules/module_api.dart';

import 'notebook_book.dart';
import 'notebook_catalog.dart';
import 'notebook_projections.dart';

/// One actual due item scheduled for today, overdue, or upcoming from a
/// specific user notebook.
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

/// Three due-date buckets surfaced on the Notebooks desk: today, overdue (past
/// 90 days), and upcoming (next 7 days).
typedef NotebookDeskBuckets = ({
  List<NotebookTodayItem> today,
  List<NotebookTodayItem> overdue,
  List<NotebookTodayItem> upcoming,
});

/// Loads all actual due items for [today] across [books].
Future<List<NotebookTodayItem>> loadNotebookTodayItems(
  NexModuleStore rootStore,
  List<NotebookBook> books,
  NotebookCatalog catalog, {
  DateTime? now,
}) async =>
    (await loadNotebookDeskBuckets(rootStore, books, catalog, now: now)).today;

/// Loads due items for Today's desk across three actionable horizons:
/// - `today`: due on [now]'s calendar day
/// - `overdue`: unfinished dues in the past 90 days before today
/// - `upcoming`: unfinished dues in the next 7 days after today
Future<NotebookDeskBuckets> loadNotebookDeskBuckets(
  NexModuleStore rootStore,
  List<NotebookBook> books,
  NotebookCatalog catalog, {
  DateTime? now,
}) async {
  final moment = now ?? DateTime.now();
  final day = DateTime(moment.year, moment.month, moment.day);
  final from = DateTime(day.year, day.month, day.day - 90);
  final to = DateTime(day.year, day.month, day.day + 7);
  final today = <NotebookTodayItem>[];
  final overdue = <NotebookTodayItem>[];
  final upcoming = <NotebookTodayItem>[];

  for (final book in books) {
    final entry = catalog.entryFor(book.familyId, book.templateKey);
    if (entry == null) continue;
    final bookStore = NotebookBookStore(
      rootStore,
      bookId: book.id,
      familyId: book.familyId,
      bookName: book.name,
    );
    final pages = await bookStore.list('page');
    if (pages.isEmpty) continue;
    final effective = await notebookEffectiveTemplates([
      entry.template,
    ], bookStore);
    final dues = duesBetween(pages, effective, from, to);
    if (dues.isEmpty) continue;

    final pagesById = {for (final page in pages) page.id: page};
    final tplByKey = {for (final tpl in effective) tpl.key: tpl};
    for (final due in dues) {
      final page = pagesById[due.recordId];
      final tpl = page == null ? null : tplByKey[page.body['template']];
      final timeText = (page != null && tpl != null)
          ? _dueTime(tpl, due, page.body)
          : null;
      final item = NotebookTodayItem(
        book: book,
        entry: entry,
        due: due,
        timeText: timeText,
      );
      if (due.at.isBefore(day)) {
        overdue.add(item);
      } else if (DateUtils.isSameDay(due.at, day)) {
        today.add(item);
      } else {
        upcoming.add(item);
      }
    }
  }

  today.sort(_compareSameDay);
  overdue.sort(_compareByDayThenSameDay);
  upcoming.sort(_compareByDayThenSameDay);
  return (today: today, overdue: overdue, upcoming: upcoming);
}

int _compareSameDay(NotebookTodayItem a, NotebookTodayItem b) {
  final ta = a.timeText ?? '';
  final tb = b.timeText ?? '';
  if (ta.isNotEmpty != tb.isNotEmpty) return ta.isNotEmpty ? -1 : 1;
  if (ta != tb) return ta.compareTo(tb);
  final bookCmp = a.book.name.compareTo(b.book.name);
  if (bookCmp != 0) return bookCmp;
  final titleCmp = a.due.title.compareTo(b.due.title);
  if (titleCmp != 0) return titleCmp;
  return a.due.id.compareTo(b.due.id);
}

int _compareByDayThenSameDay(NotebookTodayItem a, NotebookTodayItem b) {
  final dayCmp = a.due.at.compareTo(b.due.at);
  if (dayCmp != 0) return dayCmp;
  return _compareSameDay(a, b);
}

String? _dueTime(
  NotebookTemplate template,
  ModuleDue due,
  Map<String, Object?> body,
) {
  // A time belongs to a particular date. For example, a ceremony's ready-by
  // time says nothing about the separate trial on the same record.
  final key = switch (due.kind) {
    'appointments.date' => 'start',
    'confectionery.delivery' => 'deliveryTime',
    _ => null,
  };
  if (key == null) return null;
  final field = template.fields
      .where(
        (field) =>
            field.key == key &&
            !field.hidden &&
            field.input == NotebookInput.time,
      )
      .firstOrNull;
  if (field == null || !template.shows(field, body)) return null;
  final time = notebookAscii(notebookText(body[key]));
  if (time.isEmpty || validateNotebookField(field, time) != null) return null;
  return time;
}

enum _DeskTab { today, overdue, upcoming }

/// Compact "Today's desk" card shown at the top of the Notebooks home screen
/// so the user sees today's appointments, fittings, deliveries — plus overdue
/// and upcoming items one tap away — and reaches any exact page directly.
class NotebooksTodayDesk extends StatefulWidget {
  const NotebooksTodayDesk({
    super.key,
    required this.items,
    required this.today,
    required this.onOpenItem,
    this.overdueItems = const [],
    this.upcomingItems = const [],
  });

  final List<NotebookTodayItem> items;
  final List<NotebookTodayItem> overdueItems;
  final List<NotebookTodayItem> upcomingItems;
  final DateTime today;
  final ValueChanged<NotebookTodayItem> onOpenItem;

  @override
  State<NotebooksTodayDesk> createState() => _NotebooksTodayDeskState();
}

class _NotebooksTodayDeskState extends State<NotebooksTodayDesk> {
  static const _collapsedLimit = 4;
  bool _expanded = false;
  _DeskTab _tab = _DeskTab.today;

  @override
  void didUpdateWidget(NotebooksTodayDesk oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_tab == _DeskTab.overdue && widget.overdueItems.isEmpty) {
      _tab = _DeskTab.today;
      _expanded = false;
    } else if (_tab == _DeskTab.upcoming && widget.upcomingItems.isEmpty) {
      _tab = _DeskTab.today;
      _expanded = false;
    }
  }

  List<NotebookTodayItem> get _activeItems => switch (_tab) {
    _DeskTab.today => widget.items,
    _DeskTab.overdue => widget.overdueItems,
    _DeskTab.upcoming => widget.upcomingItems,
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final fa = NexModuleStrings.persian(context);
    final hasOtherTabs =
        widget.overdueItems.isNotEmpty || widget.upcomingItems.isNotEmpty;
    final active = _activeItems;
    final visible = _expanded ? active : active.take(_collapsedLimit).toList();
    final remaining = active.length - visible.length;
    final todayDay = DateUtils.dateOnly(widget.today);
    final date = nexModuleDateLabel(context, todayDay);
    final countLabel = !hasOtherTabs && active.isNotEmpty
        ? (fa
              ? '${nexDigits('${active.length}', persian: true)} موعد'
              : '${active.length} due')
        : null;

    Widget tab(_DeskTab tab, String label, int count) => ChoiceChip(
      key: ValueKey('notebooks-desk-tab-${tab.name}'),
      label: Text('$label (${nexDigits('$count', persian: fa)})'),
      selected: _tab == tab,
      onSelected: (_) => setState(() {
        _tab = tab;
        _expanded = false;
      }),
    );

    return Material(
      key: const ValueKey('notebooks-today-desk'),
      color: scheme.surfaceContainerLow,
      borderRadius: BorderRadius.circular(NexRadius.lg),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ListTile(
            leading: Icon(
              Icons.today_outlined,
              color: nexModuleAccent(context, 'notebooks'),
            ),
            title: Text(
              fa ? 'میز کار امروز' : 'Today’s desk',
              style: theme.textTheme.titleMedium,
            ),
            subtitle: active.isEmpty && !hasOtherTabs
                ? null
                : Text(
                    key: countLabel == null
                        ? null
                        : const ValueKey('notebooks-today-count'),
                    [date, ?countLabel].join(' · '),
                  ),
          ),
          if (hasOtherTabs)
            Padding(
              padding: const EdgeInsetsDirectional.symmetric(
                horizontal: NexSpacing.md,
              ),
              child: Wrap(
                spacing: NexSpacing.xs,
                children: [
                  tab(
                    _DeskTab.today,
                    fa ? 'امروز' : 'Today',
                    widget.items.length,
                  ),
                  if (widget.overdueItems.isNotEmpty)
                    tab(
                      _DeskTab.overdue,
                      fa ? 'عقب‌افتاده' : 'Overdue',
                      widget.overdueItems.length,
                    ),
                  if (widget.upcomingItems.isNotEmpty)
                    tab(
                      _DeskTab.upcoming,
                      fa ? '۷ روز آینده' : 'Next 7 days',
                      widget.upcomingItems.length,
                    ),
                ],
              ),
            ),
          if (active.isEmpty)
            Padding(
              key: const ValueKey('notebooks-today-empty'),
              padding: const EdgeInsetsDirectional.fromSTEB(
                NexSpacing.md,
                0,
                NexSpacing.md,
                NexSpacing.md,
              ),
              child: Text(
                fa ? 'برای امروز موعدی ثبت نشده است.' : 'Nothing is due today.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ),
          for (final item in visible)
            _TodayDeskRow(
              key: ValueKey(
                '${_tab.name}-desk-item-${item.book.id}-${item.due.id}',
              ),
              item: item,
              tab: _tab,
              today: todayDay,
              onTap: () => widget.onOpenItem(item),
            ),
          if (active.length > _collapsedLimit)
            Padding(
              padding: const EdgeInsetsDirectional.symmetric(
                horizontal: NexSpacing.sm,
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
    super.key,
    required this.item,
    required this.tab,
    required this.today,
    required this.onTap,
  });

  final NotebookTodayItem item;
  final _DeskTab tab;
  final DateTime today;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = AppLocalizations.of(context);
    final persian = NexModuleStrings.persian(context);
    final when = tab == _DeskTab.today
        ? null
        : nexDueWhen(l10n, item.due.at, today);
    final details = [
      item.dueLabel(context),
      if (item.timeText case final time?) nexDigits(time, persian: persian),
      ?when,
    ].join(' · ');

    return ListTile(
      leading: Icon(
        item.entry.template.icon,
        color: nexModuleAccent(context, item.book.familyId),
      ),
      title: Text(
        item.displayTitle(context),
        style: theme.textTheme.titleSmall,
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            item.book.name,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: scheme.onSurface,
            ),
          ),
          Text(
            details,
            style: theme.textTheme.bodySmall?.copyWith(
              color: tab == _DeskTab.overdue
                  ? scheme.error
                  : scheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
      trailing: Icon(
        persian ? Icons.chevron_left : Icons.chevron_right,
        color: scheme.onSurfaceVariant,
      ),
      onTap: onTap,
    );
  }
}
