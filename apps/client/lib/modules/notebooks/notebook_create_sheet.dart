import 'package:flutter/material.dart';
import 'package:nex_client/modules/module_api.dart';

import 'notebook_catalog.dart';

typedef NotebookCreationSpec = ({
  String familyId,
  String templateKey,
  String name,
});

Future<NotebookCreationSpec?> showCreateNotebookSheet(
  BuildContext context, {
  required NotebookCatalog catalog,
  NotebookCatalogEntry? initialTemplate,
  String? initialFamilyId,
}) => nexShowSheet<NotebookCreationSpec>(
  context: context,
  builder: (_) => _CreateNotebookSheet(
    catalog: catalog,
    initialTemplate: initialTemplate,
    initialFamilyId: initialFamilyId,
  ),
);

class _CreateNotebookSheet extends StatefulWidget {
  const _CreateNotebookSheet({
    required this.catalog,
    this.initialTemplate,
    this.initialFamilyId,
  });

  final NotebookCatalog catalog;
  final NotebookCatalogEntry? initialTemplate;
  final String? initialFamilyId;

  @override
  State<_CreateNotebookSheet> createState() => _CreateNotebookSheetState();
}

class _CreateNotebookSheetState extends State<_CreateNotebookSheet> {
  final _pickerStorage = PageStorageBucket();
  final _pickerScroll = ScrollController();
  final _search = TextEditingController();
  late final _name = TextEditingController(
    text: widget.initialTemplate?.label(context),
  );
  late String? _familyId = widget.initialFamilyId;
  late NotebookCatalogEntry? _picked = widget.initialTemplate;
  bool _nameError = false;

  bool get _fa => NexModuleStrings.persian(context);

  @override
  void dispose() {
    _pickerScroll.dispose();
    _search.dispose();
    _name.dispose();
    super.dispose();
  }

  void _select(NotebookCatalogEntry entry) {
    FocusScope.of(context).unfocus();
    _name.text = entry.label(context);
    _name.selection = TextSelection(
      baseOffset: 0,
      extentOffset: _name.text.length,
    );
    setState(() {
      _picked = entry;
      _nameError = false;
    });
  }

  void _submit(NotebookCatalogEntry entry) {
    final name = _name.text.trim();
    if (name.isEmpty) {
      setState(() => _nameError = true);
      return;
    }
    Navigator.of(context).pop((
      familyId: entry.familyId,
      templateKey: entry.templateKey,
      name: name,
    ));
  }

  void _updatePicker(VoidCallback update) {
    setState(update);
    if (_pickerScroll.hasClients) _pickerScroll.jumpTo(0);
  }

  @override
  Widget build(BuildContext context) {
    final picked = _picked;
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.86,
      ),
      child: picked == null ? _picker(context) : _preview(context, picked),
    );
  }

  Widget _header(String title, {VoidCallback? onBack}) => Row(
    children: [
      if (onBack != null)
        IconButton(
          key: const ValueKey('notebook-create-back'),
          tooltip: _fa ? 'تغییر قالب' : 'Change template',
          onPressed: onBack,
          icon: const BackButtonIcon(),
        ),
      Expanded(
        child: Text(title, style: Theme.of(context).textTheme.titleLarge),
      ),
      IconButton(
        tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
        onPressed: () => Navigator.of(context).pop(),
        icon: const Icon(Icons.close),
      ),
    ],
  );

  Widget _picker(BuildContext context) {
    final theme = Theme.of(context);
    final terms = nexSearchTokens(_search.text.toLowerCase());
    final entries = widget.catalog.templates.where(
      (entry) =>
          entry.canCreateBook &&
          (_familyId == null || _familyId == entry.familyId),
    );
    final matches = terms.isEmpty
        ? const <_TemplateMatch>[]
        : _searchTemplates(entries, terms);
    final browse = terms.isEmpty;
    const sideGutters = EdgeInsetsDirectional.symmetric(
      horizontal: NexSpacing.md,
    );
    return PageStorage(
      bucket: _pickerStorage,
      child: CustomScrollView(
        key: const PageStorageKey('notebook-template-picker'),
        controller: _pickerScroll,
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        slivers: [
          SliverPadding(
            padding: sideGutters,
            sliver: SliverToBoxAdapter(
              child: _header(_fa ? 'انتخاب قالب دفتر' : 'Choose a template'),
            ),
          ),
          PinnedHeaderSliver(
            child: ColoredBox(
              color: theme.colorScheme.surfaceContainerLowest,
              child: Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(
                  NexSpacing.md,
                  NexSpacing.xs,
                  NexSpacing.md,
                  NexSpacing.xs,
                ),
                child: NexSearchField(
                  controller: _search,
                  fieldKey: const ValueKey('notebook-template-search'),
                  hintText: _fa
                      ? 'جست‌وجوی قالب یا فیلد'
                      : 'Search templates or fields',
                  onChanged: (_) => _updatePicker(() {}),
                ),
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsetsDirectional.fromSTEB(
              NexSpacing.md,
              0,
              NexSpacing.md,
              NexSpacing.lg,
            ),
            sliver: SliverList.list(
              children: [
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    spacing: NexSpacing.xs,
                    children: [
                      ChoiceChip(
                        key: const ValueKey('notebook-family-all'),
                        label: Text(_fa ? 'همهٔ قالب‌ها' : 'All templates'),
                        selected: _familyId == null,
                        onSelected: (_) =>
                            _updatePicker(() => _familyId = null),
                      ),
                      for (final family in widget.catalog.families)
                        ChoiceChip(
                          key: ValueKey('notebook-family-${family.id}'),
                          label: Text(family.label(context)),
                          selected: _familyId == family.id,
                          onSelected: (selected) => _updatePicker(
                            () => _familyId = selected ? family.id : null,
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: NexSpacing.md),
                if (browse) ...[
                  for (final family in widget.catalog.families)
                    if (_familyId == null || family.id == _familyId) ...[
                      Semantics(
                        header: true,
                        child: Text(
                          family.label(context),
                          style: theme.textTheme.titleSmall,
                        ),
                      ),
                      const SizedBox(height: NexSpacing.sm),
                      for (final entry in entries.where(
                        (entry) => entry.familyId == family.id,
                      ))
                        _TemplateTile(
                          entry: entry,
                          onTap: () => _select(entry),
                        ),
                      const SizedBox(height: NexSpacing.md),
                    ],
                ] else if (matches.isEmpty)
                  NexEmptyState(
                    icon: Icons.search_off_outlined,
                    message: _fa
                        ? 'قالبی با این جست‌وجو پیدا نشد.'
                        : 'No templates match this search.',
                    action: _familyId == null
                        ? null
                        : TextButton(
                            onPressed: () =>
                                _updatePicker(() => _familyId = null),
                            child: Text(
                              _fa
                                  ? 'جست‌وجو در همهٔ قالب‌ها'
                                  : 'Search all templates',
                            ),
                          ),
                  )
                else
                  for (final match in matches)
                    _TemplateTile(
                      entry: match.entry,
                      matchedField: match.field,
                      onTap: () => _select(match.entry),
                    ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _preview(BuildContext context, NotebookCatalogEntry entry) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final fields = _previewFields(entry.template);
    final create = FilledButton(
      key: const ValueKey('notebook-create-confirm'),
      onPressed: () => _submit(entry),
      child: Text(_fa ? 'ایجاد دفتر' : 'Create notebook'),
    );
    final details = [
      _header(
        _fa ? 'دفتر جدید' : 'New notebook',
        onBack: () {
          FocusScope.of(context).unfocus();
          setState(() => _picked = null);
        },
      ),
      const SizedBox(height: NexSpacing.sm),
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: _TemplateIcon(entry),
        title: Text(entry.label(context), style: theme.textTheme.titleMedium),
        subtitle: Text(entry.family.label(context)),
      ),
      const SizedBox(height: NexSpacing.md),
      NexAutoDirection(
        controller: _name,
        builder: (context, direction) => TextField(
          key: const ValueKey('notebook-create-name'),
          controller: _name,
          textDirection: direction,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _submit(entry),
          onChanged: (_) {
            if (_nameError) setState(() => _nameError = false);
          },
          decoration: InputDecoration(
            labelText: _fa ? 'نام دفتر' : 'Notebook name',
            errorText: _nameError
                ? (_fa ? 'نام دفتر را وارد کنید.' : 'Enter a notebook name.')
                : null,
          ),
        ),
      ),
      if (fields.isNotEmpty) ...[
        const SizedBox(height: NexSpacing.md),
        DecoratedBox(
          decoration: BoxDecoration(
            color: scheme.surfaceContainerHigh,
            borderRadius: BorderRadius.circular(NexRadius.lg),
          ),
          child: Padding(
            padding: const EdgeInsetsDirectional.all(NexSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _fa ? 'فیلدهای این قالب' : 'Fields in this template',
                  style: theme.textTheme.titleSmall,
                ),
                const SizedBox(height: NexSpacing.xs),
                Text(
                  fields
                      .map((field) => field.label.inContext(context))
                      .join(' · '),
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    ];
    const insets = EdgeInsetsDirectional.fromSTEB(
      NexSpacing.md,
      NexSpacing.xs,
      NexSpacing.md,
      NexSpacing.md,
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxHeight < NexSpacing.xl * 5) {
          return ListView(
            shrinkWrap: true,
            padding: insets,
            children: [
              ...details,
              const SizedBox(height: NexSpacing.sm),
              create,
            ],
          );
        }
        return Padding(
          padding: insets,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Flexible(
                child: SingleChildScrollView(
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: details,
                  ),
                ),
              ),
              const SizedBox(height: NexSpacing.md),
              create,
            ],
          ),
        );
      },
    );
  }
}

List<NotebookField> _previewFields(NotebookTemplate template) {
  final visible = template.fields.where((field) => !field.hidden);
  return [
    ...visible.where((field) => field.required || field.featured),
    ...visible.where((field) => !field.required && !field.featured),
  ].take(4).toList();
}

typedef _TemplateMatch = ({
  NotebookCatalogEntry entry,
  NotebookField? field,
  int rank,
  int index,
});

List<_TemplateMatch> _searchTemplates(
  Iterable<NotebookCatalogEntry> entries,
  List<String> terms,
) {
  String indexText(String en, String fa) =>
      nexSearchIndexText('$en $fa').toLowerCase();
  bool covers(String text) => terms.every(text.contains);
  final results = <_TemplateMatch>[];
  for (final (i, entry) in entries.indexed) {
    final name = indexText(entry.template.en, entry.template.fa);
    final family = entry.family;
    final group = indexText(
      '${family.en} ${family.taglineEn}',
      '${family.fa} ${family.taglineFa}',
    );
    final fields = {
      for (final field in entry.template.fields)
        if (!field.hidden)
          field: [
            indexText(field.en, field.fa),
            for (final column in field.columns)
              if (!column.hidden) indexText(column.en, column.fa),
          ].join(' '),
    };
    final labels = '$name ${fields.values.join(' ')}';
    if (!covers('$labels $group')) continue;
    final rank = covers(name) ? 0 : (covers(labels) ? 1 : 2);
    results.add((
      entry: entry,
      field: rank == 0
          ? null
          : fields.keys
                .where((field) => terms.any(fields[field]!.contains))
                .firstOrNull,
      rank: rank,
      index: i,
    ));
  }
  return results..sort((a, b) {
    final rank = a.rank.compareTo(b.rank);
    return rank != 0 ? rank : a.index.compareTo(b.index);
  });
}

class _TemplateTile extends StatelessWidget {
  const _TemplateTile({
    required this.entry,
    this.matchedField,
    required this.onTap,
  });

  final NotebookCatalogEntry entry;
  final NotebookField? matchedField;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final fields = _previewFields(entry.template);
    final subtitle =
        matchedField?.label.inContext(context) ??
        fields
            .take(2)
            .map((field) => field.label.inContext(context))
            .join(' · ');
    return Padding(
      padding: const EdgeInsetsDirectional.only(bottom: NexSpacing.xs),
      child: Material(
        color: theme.colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(NexRadius.md),
        clipBehavior: Clip.antiAlias,
        child: ListTile(
          key: ValueKey('pick-template-${entry.familyId}-${entry.templateKey}'),
          onTap: onTap,
          leading: _TemplateIcon(entry),
          title: Text(entry.label(context)),
          subtitle: subtitle.isEmpty ? null : Text(subtitle),
          trailing: Icon(
            Directionality.of(context) == TextDirection.rtl
                ? Icons.chevron_left
                : Icons.chevron_right,
          ),
        ),
      ),
    );
  }
}

class _TemplateIcon extends StatelessWidget {
  const _TemplateIcon(this.entry);

  final NotebookCatalogEntry entry;

  @override
  Widget build(BuildContext context) {
    final accent = nexModuleAccent(context, entry.familyId);
    return SizedBox.square(
      dimension: NexSpacing.xl,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: accent.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(NexRadius.sm),
        ),
        child: Icon(entry.template.icon, color: accent, size: 18),
      ),
    );
  }
}
