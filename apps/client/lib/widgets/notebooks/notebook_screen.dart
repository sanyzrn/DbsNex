import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:file_selector/file_selector.dart' show XTypeGroup, openFile;
import 'package:flutter/material.dart';

import '../../modules/module_api.dart';
import '../../platform/sharing.dart' show nexSendFileOut;
import '../photo_viewer.dart';

part 'notebook_editor.dart';
part 'notebook_clients.dart';
part 'notebook_clients_sheets.dart';
part 'notebook_csv.dart';
part 'notebook_fields.dart';
part 'notebook_landing.dart';

const notebookScreenStrings = NexModuleStrings(
  en: {
    'add': 'New page',
    'edit': 'Edit page',
    'search': 'Search pages',
    'all': 'All states',
    'month': 'Filter by month',
    'archive': 'Archive page',
    'archiveFilter': 'Archive',
    'archived': 'Archived pages',
    'active': 'Active pages',
    'restore': 'Restore page',
    'empty': 'No pages to show',
    'details': 'Optional details',
    'unset': 'Unrecorded',
    'loadError': 'Could not load pages.',
    'draftReadError': 'Could not read the draft. Retry to open this page.',
    'retry': 'Retry',
    'saveError': 'Could not save. Try again.',
    'client': 'Choose an existing client',
    'history': 'Client visit history',
    'clientSearch': 'Search clients',
    'clientEmpty': 'No client with that name.',
    'visitSummary': '{n} records · latest {date}',
    'copyVisit': 'New visit from previous visit',
    'clientHint': 'Use a name or nickname you can recognize',
    'week': 'This week',
    'copyWeek': 'Use as next week’s checklist',
    'addRow': 'Add row',
    'removeRow': 'Remove row',
    'moveEarlier': 'Move row earlier',
    'moveLater': 'Move row later',
    'reference': 'Filename, document reference or web link',
    'total': 'Order total',
    'balance': 'Balance',
    'editVisit': 'Edit visit',
    'updateVisit': 'Update visit',
    'saveNewVisit': 'Save new visit',
    'bookAppointment': 'Book appointment',
    'bookNew': 'Book new appointment',
    'usePreviousDetails': 'Use details from previous visit',
    'gallery': 'Choose from gallery',
    'camera': 'Take photo',
    'photoOpen': 'Open photo',
    'photoReplace': 'Replace photo',
    'photoRemove': 'Remove photo',
    'photoMissing': 'This photo is not in this library.',
    'arrange': 'Arrange notebooks',
    'arrangeNote': 'Reorder, or hide a notebook from this page. Hidden notebooks keep their pages.',
    'hide': 'Hide',
    'show': 'Show',
    'hidden': 'Hidden',
    'allHidden': 'All notebooks are hidden on this page.',
    'showHidden': 'Show hidden notebooks',
    'pagesCount': '{count} pages',
    'clientsCount': '{count} customers',
    'sortByVisit': 'Most recent record',
    'sortByName': 'Alphabetical',
    'upcoming': 'Upcoming appointments',
    'noHistoryRecords': 'No earlier visit records.',
    'cancelledVisit': 'Cancelled',
    'missedVisit': 'No-show',
    'filteredVisits': 'Showing {n} of {m} records',
    'allServices': 'All services',
    'anyDate': 'Any date',
    'dateFilter': 'Date range',
    'clearDate': 'Clear dates',
    'clientsEmpty': 'No customer matches.',
    'fromDate': 'From {date}',
    'untilDate': 'Until {date}',
    'dateRange': '{from} – {to}',
    'resetFilters': 'Reset filters',
    'exportCustomers': 'Export customers',
    'importCustomers': 'Import customers',
    'exportEmpty': 'There is no customer to export yet.',
    'exportHint': 'A text file with one customer a line. It opens in Excel.',
    'importPick': 'Choose a CSV file',
    'importTitle': 'Import customers',
    'importPreview': '{newCount} to add · {duplicates} possible duplicates · {invalid} invalid',
    'importConfirm': 'Add {n} customers',
    'importDone': '{n} customers added.',
    'importNothing': 'There is nothing to add.',
    'importReadError': 'This file could not be read as UTF-8 text.',
    'importInvalidHeader': 'The first row must be one column, named Name.',
    'importDuplicate': 'Already on this list. Nex files customers by name, so a second entry with the same name would overwrite it — edit the name to keep both.',
    'importDuplicateFile': 'Same name as an earlier row of this file.',
    'importInvalidRow': 'This row has no customer name.',
    'importInvalidColumns': 'This row has more values than the header.',
    'sampleFile': 'Get sample file',
    'csvNameColumn': 'Name',
  },
  fa: {
    'add': 'برگهٔ تازه',
    'edit': 'ویرایش برگه',
    'search': 'جست‌وجوی برگه‌ها',
    'all': 'همهٔ وضعیت‌ها',
    'month': 'فیلتر ماه',
    'archive': 'بایگانی برگه',
    'archiveFilter': 'بایگانی',
    'archived': 'برگه‌های بایگانی‌شده',
    'active': 'برگه‌های فعال',
    'restore': 'بازگردانی برگه',
    'empty': 'برگه‌ای برای نمایش نیست',
    'details': 'جزئیات اختیاری',
    'unset': 'ثبت نشده',
    'loadError': 'بارگذاری برگه‌ها انجام نشد.',
    'draftReadError':
        'خواندن پیش‌نویس انجام نشد. برای باز کردن برگه دوباره تلاش کنید.',
    'retry': 'تلاش دوباره',
    'saveError': 'ذخیره انجام نشد. دوباره تلاش کنید.',
    'client': 'انتخاب مشتری از فهرست',
    'history': 'سابقهٔ مراجعهٔ مشتری‌ها',
    'clientSearch': 'جست‌وجوی مشتری‌ها',
    'clientEmpty': 'مشتری‌ای با این نام نیست.',
    'visitSummary': '{n} برگه · تازه‌ترین {date}',
    'copyVisit': 'مراجعهٔ تازه از روی مراجعهٔ قبلی',
    'clientHint': 'نام یا نشانه‌ای بنویسید که به یاد می‌آورید',
    'week': 'این هفته',
    'copyWeek': 'استفاده برای چک‌لیست هفتهٔ بعد',
    'addRow': 'افزودن ردیف',
    'removeRow': 'برداشتن ردیف',
    'moveEarlier': 'انتقال ردیف به بالا',
    'moveLater': 'انتقال ردیف به پایین',
    'reference': 'نام فایل، مرجع مدرک یا پیوند وب',
    'total': 'مبلغ کل سفارش',
    'balance': 'مانده',
    'editVisit': 'ویرایش مراجعه',
    'updateVisit': 'به‌روزرسانی مراجعه',
    'saveNewVisit': 'ثبت مراجعهٔ تازه',
    'bookAppointment': 'ثبت نوبت',
    'bookNew': 'ثبت نوبت تازه',
    'usePreviousDetails': 'استفاده از جزئیات مراجعهٔ قبلی',
    'gallery': 'انتخاب از گالری',
    'camera': 'گرفتن عکس',
    'photoOpen': 'بازکردن عکس',
    'photoReplace': 'تعویض عکس',
    'photoRemove': 'برداشتن عکس',
    'photoMissing': 'این عکس در این کتابخانه نیست.',
    'arrange': 'چیدمان دفترها',
    'arrangeNote': 'ترتیب را عوض کنید یا دفتری را از این صفحه پنهان کنید. برگه‌های دفتر پنهان می‌مانند.',
    'hide': 'پنهان‌کردن',
    'show': 'نمایش',
    'hidden': 'پنهان',
    'allHidden': 'همهٔ دفترها در این صفحه پنهان‌اند.',
    'showHidden': 'نمایش دفترهای پنهان',
    'pagesCount': '{count} برگه',
    'clientsCount': '{count} مشتری',
    'sortByVisit': 'تازه‌ترین برگه',
    'sortByName': 'بر اساس نام',
    'upcoming': 'نوبت‌های پیش‌رو',
    'noHistoryRecords': 'برگه‌ای از مراجعه‌های قبلی نیست.',
    'cancelledVisit': 'لغوشده',
    'missedVisit': 'عدم مراجعه',
    'filteredVisits': 'نمایش {n} از {m} برگه',
    'allServices': 'همهٔ خدمات',
    'anyDate': 'هر تاریخی',
    'dateFilter': 'بازهٔ تاریخ',
    'clearDate': 'حذف بازهٔ تاریخ',
    'clientsEmpty': 'مشتری‌ای مطابق نیست.',
    'fromDate': 'از {date}',
    'untilDate': 'تا {date}',
    'dateRange': '{from} – {to}',
    'resetFilters': 'پاک‌کردن فیلترها',
    'exportCustomers': 'برون‌بری مشتری‌ها',
    'importCustomers': 'درون‌ریزی مشتری‌ها',
    'exportEmpty': 'هنوز مشتری‌ای برای برون‌بری نیست.',
    'exportHint': 'یک پروندهٔ متنی با یک مشتری در هر سطر. در اکسل باز می‌شود.',
    'importPick': 'انتخاب پروندهٔ CSV',
    'importTitle': 'درون‌ریزی مشتری‌ها',
    'importPreview':
        '{newCount} تازه · {duplicates} نام تکراری · {invalid} نامعتبر',
    'importConfirm': 'افزودن {n} مشتری',
    'importDone': '{n} مشتری افزوده شد.',
    'importNothing': 'چیزی برای افزودن نیست.',
    'importReadError': 'این پرونده به شکل متن UTF-8 خوانده نشد.',
    'importInvalidHeader': 'سطر نخست باید یک ستون باشد با نام «نام».',
    'importDuplicate': 'از قبل در فهرست است. نِکس مشتری‌ها را با نام نگه می‌دارد، پس نام تکراری روی همین مشتری نوشته می‌شود — برای نگه‌داشتن هر دو، نام را کمی تغییر دهید.',
    'importDuplicateFile': 'هم‌نام با سطر بالاتر همین پرونده.',
    'importInvalidRow': 'در این سطر نام مشتری نیست.',
    'importInvalidColumns': 'این سطر بیشتر از سرستون مقدار دارد.',
    'sampleFile': 'نمونهٔ پرونده',
    'csvNameColumn': 'نام',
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
    this.hue = NexHue.slate,
  });

  final NexModuleStore store;
  final List<NotebookTemplate> templates;
  final NexModuleStrings strings;
  final IconData icon;
  final bool sharedClients;
  final String kind;
  final NexHue hue;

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
    return _NotebookLanding(
      store: store,
      templates: templates,
      strings: strings,
      icon: icon,
      hue: hue,
      sharedClients: sharedClients,
      kind: kind,
      title: title,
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
                  // The word, not a lone box-and-arrow icon: that read as
                  // Download to the people who live in this list. Selected is
                  // the archived view; the row below is the way back.
                  if (_archive)
                    Padding(
                      padding: const EdgeInsetsDirectional.only(
                        bottom: NexSpacing.sm,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              key: const ValueKey('notebook-archived-view'),
                              words(context, 'archived'),
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                          ),
                          TextButton(
                            key: const ValueKey('notebook-back-to-active'),
                            onPressed: () => setState(() => _archive = false),
                            child: Text(words(context, 'active')),
                          ),
                        ],
                      ),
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
                      // Beside the month filter, where a person is already
                      // choosing what this list shows.
                      FilterChip(
                        key: const ValueKey('notebook-archive-filter'),
                        avatar: const Icon(Icons.archive_outlined),
                        label: Text(words(context, 'archiveFilter')),
                        selected: _archive,
                        onSelected: (value) => setState(() => _archive = value),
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
