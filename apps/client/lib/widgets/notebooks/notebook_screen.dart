import 'dart:async';

import 'package:flutter/material.dart';

import '../../modules/module_api.dart';

part 'notebook_editor.dart';
part 'notebook_clients.dart';
part 'notebook_fields.dart';

const notebookScreenStrings = NexModuleStrings(
  en: {
    'add': 'New page',
    'edit': 'Edit page',
    'search': 'Search pages',
    'all': 'All states',
    'month': 'Filter by month',
    'archive': 'Archive page',
    'archived': 'Archived pages',
    'active': 'Active pages',
    'restore': 'Restore page',
    'empty': 'No pages to show',
    'details': 'Optional details',
    'unset': 'Unrecorded',
    'loadError': 'Could not load pages.',
    'saveError': 'Could not save. Try again.',
    'client': 'Choose an existing client',
    'history': 'Client visit history',
    'clientSearch': 'Search clients',
    'clientEmpty': 'No client with that name.',
    'visitSummary': '{n} visits · last {date}',
    'copyVisit': 'New visit from previous visit',
    'clientHint': 'Use a name or nickname you can recognize',
    'week': 'This week',
    'copyWeek': 'Use as next week’s checklist',
    'addRow': 'Add row',
    'removeRow': 'Remove row',
    'moveEarlier': 'Move row earlier',
    'reference': 'Filename, document reference or web link',
    'total': 'Order total',
    'balance': 'Balance',
  },
  fa: {
    'add': 'برگهٔ تازه',
    'edit': 'ویرایش برگه',
    'search': 'جست‌وجوی برگه‌ها',
    'all': 'همهٔ وضعیت‌ها',
    'month': 'فیلتر ماه',
    'archive': 'بایگانی برگه',
    'archived': 'برگه‌های بایگانی‌شده',
    'active': 'برگه‌های فعال',
    'restore': 'بازگردانی برگه',
    'empty': 'برگه‌ای برای نمایش نیست',
    'details': 'جزئیات اختیاری',
    'unset': 'ثبت نشده',
    'loadError': 'بارگذاری برگه‌ها انجام نشد.',
    'saveError': 'ذخیره انجام نشد. دوباره تلاش کنید.',
    'client': 'انتخاب مشتری از فهرست',
    'history': 'سابقهٔ مراجعهٔ مشتری‌ها',
    'clientSearch': 'جست‌وجوی مشتری‌ها',
    'clientEmpty': 'مشتری‌ای با این نام نیست.',
    'visitSummary': '{n} مراجعه · آخرین {date}',
    'copyVisit': 'مراجعهٔ تازه از روی مراجعهٔ قبلی',
    'clientHint': 'نام یا نشانه‌ای بنویسید که به یاد می‌آورید',
    'week': 'این هفته',
    'copyWeek': 'استفاده برای چک‌لیست هفتهٔ بعد',
    'addRow': 'افزودن ردیف',
    'removeRow': 'برداشتن ردیف',
    'moveEarlier': 'انتقال ردیف به بالا',
    'reference': 'نام فایل، مرجع مدرک یا پیوند وب',
    'total': 'مبلغ کل سفارش',
    'balance': 'مانده',
  },
);

Future<T?> _notebookPush<T>(BuildContext context, Widget page) {
  final solar = NexModuleCalendar.solarOf(context);
  return Navigator.of(context).push(
    NexPageRoute<T>(
      builder: (_) => NexModuleCalendar(solar: solar, child: page),
    ),
  );
}

class NotebookScreen extends StatelessWidget {
  const NotebookScreen({
    super.key,
    required this.store,
    required this.templates,
    required this.strings,
    required this.icon,
    this.sharedClients = false,
    this.kind = 'page',
  });

  final NexModuleStore store;
  final List<NotebookTemplate> templates;
  final NexModuleStrings strings;
  final IconData icon;
  final bool sharedClients;
  final String kind;

  @override
  Widget build(BuildContext context) {
    final title = strings(context, 'title');
    if (templates.length == 1) {
      return _NotebookPages(
        template: templates.single,
        store: store,
        kind: kind,
        sharedClients: sharedClients,
        title: title,
        hero: _hero(context),
      );
    }
    return Scaffold(
      appBar: NexAppBar(title: Text(title)),
      body: ListView(
        padding: const EdgeInsetsDirectional.all(NexSpacing.md),
        children: [
          _hero(context),
          const SizedBox(height: NexSpacing.md),
          if (sharedClients)
            ListTile(
              key: const ValueKey('notebook-client-history'),
              leading: const Icon(Icons.people_outline),
              title: Text(notebookScreenStrings(context, 'history')),
              onTap: () => _notebookPush<void>(
                context,
                _NotebookClients(store: store, templates: templates),
              ),
            ),
          for (final template in templates)
            ListTile(
              key: ValueKey('notebook-template-${template.key}'),
              title: Text(template.label.inContext(context)),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => _notebookPush<void>(
                context,
                _NotebookPages(
                  template: template,
                  store: store,
                  kind: kind,
                  sharedClients: sharedClients,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _hero(BuildContext context) => NexModuleHero(
    icon: icon,
    moduleId: store.module,
    headline: strings(context, 'title'),
    caption: strings(context, 'tagline'),
  );
}

class _NotebookPages extends StatefulWidget {
  const _NotebookPages({
    required this.template,
    required this.store,
    required this.kind,
    required this.sharedClients,
    this.title,
    this.hero,
  });

  final NotebookTemplate template;
  final NexModuleStore store;
  final String kind;
  final bool sharedClients;
  final String? title;
  final Widget? hero;

  @override
  State<_NotebookPages> createState() => _NotebookPagesState();
}

class _NotebookPagesState extends State<_NotebookPages> {
  final _search = TextEditingController();
  late final StreamSubscription<void> _changes;
  late Future<List<ModuleRecord>> _pages;
  bool _archive = false;
  bool _opening = false;
  NexModuleMonth? _month;
  bool _week = false;
  String? _status;

  @override
  void initState() {
    super.initState();
    _pages = widget.store.list(widget.kind);
    _changes = widget.store.changes.listen((_) => _reload());
  }

  void _reload() {
    if (!mounted) return;
    setState(() {
      _pages = widget.store.list(widget.kind);
    });
  }

  @override
  void dispose() {
    unawaited(_changes.cancel());
    _search.dispose();
    super.dispose();
  }

  Future<void> _edit([ModuleRecord? record]) async {
    if (_opening) return;
    _opening = true;
    try {
      final clients = widget.sharedClients
          ? await widget.store.list('client')
          : <ModuleRecord>[];
      if (!mounted) return;
      await _notebookPush<void>(
        context,
        _NotebookEditor(
          store: widget.store,
          template: widget.template,
          kind: widget.kind,
          clients: clients,
          sharedClients: widget.sharedClients,
          record: record,
        ),
      );
      _reload();
    } catch (_) {
      if (mounted) {
        nexShowBanner(
          context,
          message: notebookScreenStrings(context, 'loadError'),
        );
      }
    } finally {
      _opening = false;
    }
  }

  Future<void> _pickMonth() async {
    final solar = NexModuleCalendar.solarOf(context);
    final day = await nexPickModuleDate(
      context,
      initial: _month?.first ?? DateTime.now(),
      first: DateTime(1900),
      last: DateTime(2100, 12, 31),
    );
    if (mounted && day != null) {
      setState(() {
        _week = false;
        _month = NexModuleMonth.of(day, solar: solar);
      });
    }
  }

  bool _matches(ModuleRecord record) {
    final body = record.body;
    if (body['template'] != widget.template.key ||
        (body['archived'] == true) != _archive) {
      return false;
    }
    final status = notebookText(body[widget.template.statusKey]);
    if (_status != null && status != _status) return false;
    if (_month case final month?) {
      final date = notebookDay(body[widget.template.dateKey]);
      if (date == null ||
          NexModuleMonth.of(date, solar: month.solar) != month) {
        return false;
      }
    }
    if (_week) {
      final today = DateTime.now();
      final startDay = NexModuleCalendar.solarOf(context)
          ? DateTime.saturday
          : DateTime.monday;
      final start = DateTime(
        today.year,
        today.month,
        today.day - (today.weekday - startDay) % 7,
      );
      final end = DateTime(start.year, start.month, start.day + 7);
      final keys = [
        widget.template.dateKey,
        for (final field in widget.template.fields)
          if (field.due && !widget.template.complete(body)) field.key,
      ];
      if (!keys.any((key) {
        final day = notebookDay(body[key]);
        return day != null && !day.isBefore(start) && day.isBefore(end);
      })) {
        return false;
      }
    }
    final query = nexSearchFold(_search.text.trim()).toLowerCase();
    return query.isEmpty ||
        _searchable(body)
            .any((part) => nexSearchFold(part).toLowerCase().contains(query));
  }

  Iterable<String> _searchable(Object? value) sync* {
    if (value is String) yield value;
    if (value is List) {
      for (final entry in value) {
        yield* _searchable(entry);
      }
    }
    if (value is Map) {
      for (final entry in value.entries) {
        if (!const {'template', 'id'}.contains(entry.key)) {
          yield* _searchable(entry.value);
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final words = notebookScreenStrings;
    final status = widget.template.status;
    final month = _month;
    return Scaffold(
      appBar: NexAppBar(
        title: Text(widget.title ?? widget.template.label.inContext(context)),
        actions: [
          IconButton(
            key: const ValueKey('notebook-archive-filter'),
            tooltip: words(context, _archive ? 'active' : 'archived'),
            onPressed: () => setState(() => _archive = !_archive),
            icon: Icon(
              _archive ? Icons.inbox_outlined : Icons.archive_outlined,
            ),
          ),
        ],
      ),
      floatingActionButton: _archive
          ? null
          : FloatingActionButton.extended(
              key: const ValueKey('notebook-new'),
              heroTag: null,
              onPressed: _edit,
              icon: const Icon(Icons.add),
              label: Text(words(context, 'add')),
            ),
      body: FutureBuilder<List<ModuleRecord>>(
        future: _pages,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(
              child: TextButton(
                onPressed: _reload,
                child: Text(words(context, 'loadError')),
              ),
            );
          }
          final rows =
              (snapshot.data ?? const <ModuleRecord>[]).where(_matches).toList()
                ..sort((a, b) {
                  final left =
                      notebookDay(a.body[widget.template.dateKey]) ??
                      a.updatedAt;
                  final right =
                      notebookDay(b.body[widget.template.dateKey]) ??
                      b.updatedAt;
                  final byDay = right.compareTo(left);
                  return byDay != 0
                      ? byDay
                      : b.updatedAt.compareTo(a.updatedAt);
                });
          return ListView.builder(
            padding: const EdgeInsetsDirectional.fromSTEB(
              NexSpacing.md,
              NexSpacing.sm,
              NexSpacing.md,
              NexSpacing.xl * 3,
            ),
            itemCount: 1 + (rows.isEmpty ? 1 : rows.length),
            itemBuilder: (context, index) {
              if (index > 0) {
                return rows.isEmpty
                    ? Padding(
                        padding: const EdgeInsetsDirectional.all(NexSpacing.lg),
                        child: Center(
                          child:
                              snapshot.connectionState ==
                                  ConnectionState.waiting
                              ? const CircularProgressIndicator()
                              : Text(words(context, 'empty')),
                        ),
                      )
                    : _row(context, rows[index - 1]);
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (widget.hero case final hero?) ...[
                    hero,
                    const SizedBox(height: NexSpacing.md),
                  ],
                  if (_archive)
                    Text(
                      words(context, 'archived'),
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  NexSearchField(
                    controller: _search,
                    hintText: words(context, 'search'),
                    private: true,
                    onChanged: (_) => setState(() {}),
                  ),
                  Wrap(
                    spacing: NexSpacing.sm,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      if (widget.template.dateKey != null)
                        ActionChip(
                          avatar: const Icon(Icons.calendar_month_outlined),
                          label: Text(
                            month?.title(context) ?? words(context, 'month'),
                          ),
                          onPressed: _pickMonth,
                        ),
                      if (const {
                        'study',
                        'appointments',
                        'housekeeping',
                      }.contains(widget.template.key))
                        FilterChip(
                          label: Text(words(context, 'week')),
                          selected: _week,
                          onSelected: (value) => setState(() {
                            _week = value;
                            _month = null;
                          }),
                        ),
                      if (month != null)
                        IconButton(
                          tooltip: MaterialLocalizations.of(context)
                              .deleteButtonTooltip,
                          onPressed: () => setState(() => _month = null),
                          icon: const Icon(Icons.close),
                        ),
                      if (status != null)
                        DropdownButton<String?>(
                          isDense: true,
                          value: _status,
                          onChanged: (value) => setState(() => _status = value),
                          items: [
                            DropdownMenuItem(
                              value: null,
                              child: Text(words(context, 'all')),
                            ),
                            DropdownMenuItem(
                              value: '',
                              child: Text(words(context, 'unset')),
                            ),
                            for (final option in status.options)
                              DropdownMenuItem(
                                value: option.key,
                                child: Text(option.label.inContext(context)),
                              ),
                          ],
                        ),
                    ],
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }

  Widget _row(BuildContext context, ModuleRecord record) {
    final template = widget.template;
    final body = record.body;
    final title = template.title(body);
    final date = notebookDay(body[template.dateKey]);
    final status = template.status?.options
        .where((option) => option.key == body[template.statusKey])
        .firstOrNull;
    final detail = [
      if (date != null) nexModuleDateLabel(context, date),
      if (status != null) status.label.inContext(context),
    ];
    return ListTile(
      key: ValueKey('notebook-page-${record.id}'),
      title: Text(
        template.titleKey == template.dateKey && date != null
            ? nexModuleDateLabel(context, date)
            : title.isEmpty
            ? template.label.inContext(context)
            : title,
      ),
      subtitle: detail.isEmpty ? null : Text(detail.join(' · ')),
      onTap: () => _edit(record),
    );
  }
}
