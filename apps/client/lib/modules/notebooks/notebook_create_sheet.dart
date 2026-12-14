import 'package:flutter/material.dart';
import 'package:nex_client/modules/module_api.dart';

import 'notebook_catalog.dart';

/// Result returned when the user finishes the two-step "Create notebook" flow.
typedef NotebookCreationSpec = ({
  String familyId,
  String templateKey,
  String name,
});

/// Opens the two-step "Create notebook" bottom sheet:
/// 1. Browse all 36 templates across 6 families, search by name or capability
/// 2. Preview what's inside, name the new notebook, and jump straight into it.
///
/// When [initialTemplate] is supplied (for example from a quick-start chip),
/// the sheet starts directly on Step 2 with the option to go back and switch.
/// When [initialFamilyId] is supplied, the template list starts filtered to
/// that family.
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
  final _search = TextEditingController();
  final _name = TextEditingController();
  String _query = '';
  late String? _selectedFamilyId = widget.initialFamilyId;
  NotebookCatalogEntry? _picked;
  bool _nameError = false;

  @override
  void initState() {
    super.initState();
    final initial = widget.initialTemplate;
    _picked = initial?.canCreateBook == true ? initial : null;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_picked != null && _name.text.isEmpty) {
      _name.text = _picked!.label(context);
    }
  }

  @override
  void dispose() {
    _search.dispose();
    _name.dispose();
    super.dispose();
  }

  bool get _persian => Localizations.localeOf(context).languageCode == 'fa';

  void _selectTemplate(NotebookCatalogEntry entry) {
    if (!entry.canCreateBook) return;
    setState(() {
      _picked = entry;
      _name.text = entry.label(context);
      _name.selection = TextSelection(
        baseOffset: 0,
        extentOffset: _name.text.length,
      );
      _nameError = false;
    });
  }

  void _submit() {
    final entry = _picked;
    if (entry == null || !entry.canCreateBook) return;
    final trimmed = _name.text.trim();
    if (trimmed.isEmpty) {
      setState(() => _nameError = true);
      return;
    }
    Navigator.of(context).pop((
      familyId: entry.familyId,
      templateKey: entry.templateKey,
      name: trimmed,
    ));
  }

  bool _matchesQuery(
    NotebookCatalogFamily family,
    NotebookTemplate tpl,
    String foldedQuery,
  ) {
    bool has(String text) =>
        nexSearchFold(text).toLowerCase().contains(foldedQuery);
    if (has(tpl.en) ||
        has(tpl.fa) ||
        has(family.en) ||
        has(family.fa) ||
        has(family.taglineEn) ||
        has(family.taglineFa)) {
      return true;
    }
    for (final field in tpl.fields) {
      if (field.hidden) continue;
      if (has(field.en) || has(field.fa)) return true;
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final picked = _picked;
    return Padding(
      padding: EdgeInsets.only(bottom: media.viewInsets.bottom),
      child: SafeArea(
        top: false,
        child: picked == null
            ? SizedBox(
                height: media.size.height * 0.86,
                child: _buildTemplatePicker(context),
              )
            : _buildNameStep(context, picked),
      ),
    );
  }

  Widget _buildTemplatePicker(BuildContext context) {
    final theme = Theme.of(context);
    final fa = _persian;
    final q = nexSearchFold(_query.trim()).toLowerCase();
    final totalCount = widget.catalog.templates.length;
    final subtitle = fa
        ? '${nexDigits('$totalCount', persian: true)} قالب آماده در ${nexDigits('${widget.catalog.families.length}', persian: true)} خانواده — هر کدام با برگه‌ها و ابزارهای تخصصی خود'
        : '$totalCount ready templates across ${widget.catalog.families.length} families — each with dedicated views and tools.';
    final families = [
      for (final family in widget.catalog.families)
        if (_selectedFamilyId == null || family.id == _selectedFamilyId) family,
    ];
    final filteredGroups =
        <(NotebookCatalogFamily, List<NotebookCatalogEntry>)>[
          for (final family in families)
            () {
              final items = [
                for (final tpl in family.templates)
                  if (q.isEmpty || _matchesQuery(family, tpl, q))
                    NotebookCatalogEntry(family: family, template: tpl),
              ];
              return (family, items);
            }(),
        ].where((group) => group.$2.isNotEmpty).toList();

    return Column(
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
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      fa ? 'انتخاب قالب دفتر' : 'Choose a template',
                      style: theme.textTheme.titleLarge,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.close),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: NexSpacing.md),
          child: NexSearchField(
            controller: _search,
            fieldKey: const ValueKey('notebook-template-search'),
            hintText: fa
                ? 'جستجو در ۳۶ قالب و فیلدها (مثلاً خیاطی، پرو، کتاب...)'
                : 'Search 36 templates & fields (e.g. tailoring, fitting, book...)',
            onChanged: (value) => setState(() => _query = value),
          ),
        ),
        const SizedBox(height: NexSpacing.sm),
        SizedBox(
          height: 40,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: NexSpacing.md),
            children: [
              Padding(
                padding: const EdgeInsetsDirectional.only(end: NexSpacing.xs),
                child: ChoiceChip(
                  key: const ValueKey('notebook-family-all'),
                  label: Text(
                    fa
                        ? 'همه (${nexDigits('$totalCount', persian: true)})'
                        : 'All ($totalCount)',
                  ),
                  selected: _selectedFamilyId == null,
                  onSelected: (_) => setState(() => _selectedFamilyId = null),
                ),
              ),
              for (final family in widget.catalog.families)
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: NexSpacing.xs),
                  child: ChoiceChip(
                    key: ValueKey('notebook-family-${family.id}'),
                    avatar: Icon(family.icon, size: 16),
                    label: Text(family.label(context)),
                    selected: _selectedFamilyId == family.id,
                    onSelected: (_) => setState(
                      () => _selectedFamilyId = _selectedFamilyId == family.id
                          ? null
                          : family.id,
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: NexSpacing.sm),
        Expanded(
          child: filteredGroups.isEmpty
              ? NexEmptyState(
                  icon: Icons.search_off_outlined,
                  message: fa
                      ? 'قالبی با این عبارت پیدا نشد.'
                      : 'No template matches that search.',
                )
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(
                    NexSpacing.md,
                    0,
                    NexSpacing.md,
                    NexSpacing.lg,
                  ),
                  itemCount: filteredGroups.length,
                  itemBuilder: (context, index) {
                    final (family, entries) = filteredGroups[index];
                    final accent = nexModuleAccent(context, family.id);
                    return Padding(
                      padding: const EdgeInsets.only(bottom: NexSpacing.md),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(family.icon, size: 18, color: accent),
                              const SizedBox(width: NexSpacing.xs),
                              Expanded(
                                child: Text(
                                  family.label(context),
                                  style: theme.textTheme.titleSmall?.copyWith(
                                    color: accent,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              Text(
                                nexDigits('${entries.length}', persian: fa),
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            family.tagline(context),
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: NexSpacing.xs),
                          for (final entry in entries)
                            _TemplateChoiceTile(
                              entry: entry,
                              accent: accent,
                              persian: fa,
                              onTap: () => _selectTemplate(entry),
                            ),
                        ],
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildNameStep(BuildContext context, NotebookCatalogEntry entry) {
    final theme = Theme.of(context);
    final fa = _persian;
    final accent = nexModuleAccent(context, entry.familyId);
    final capabilities = _templateCapabilityTags(entry, fa);
    final visibleFields = [
      for (final field in entry.template.fields)
        if (!field.hidden) field,
    ];
    final suggestions = _nameSuggestions(entry, fa);

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(
        NexSpacing.md,
        NexSpacing.sm,
        NexSpacing.md,
        NexSpacing.lg,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              IconButton(
                key: const ValueKey('notebook-create-back'),
                tooltip: fa ? 'تغییر قالب' : 'Change template',
                onPressed: () => setState(() {
                  _picked = null;
                  _nameError = false;
                }),
                icon: const Icon(Icons.arrow_back),
              ),
              Expanded(
                child: Text(
                  fa ? 'نام‌گذاری دفتر جدید' : 'Name your notebook',
                  style: theme.textTheme.titleLarge,
                ),
              ),
              IconButton(
                tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.close),
              ),
            ],
          ),
          const SizedBox(height: NexSpacing.sm),
          Container(
            padding: const EdgeInsets.all(NexSpacing.md),
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(NexRadius.md),
              border: Border.all(color: accent.withValues(alpha: 0.25)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: accent.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(NexRadius.sm),
                      ),
                      child: Icon(entry.template.icon, color: accent),
                    ),
                    const SizedBox(width: NexSpacing.sm),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            entry.label(context),
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            entry.family.label(context),
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                if (capabilities.isNotEmpty || visibleFields.isNotEmpty) ...[
                  const SizedBox(height: NexSpacing.sm),
                  if (capabilities.isNotEmpty)
                    Text(
                      capabilities.join(' · '),
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: accent,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  if (visibleFields.isNotEmpty) ...[
                    const SizedBox(height: NexSpacing.xs),
                    Wrap(
                      spacing: NexSpacing.xs,
                      runSpacing: NexSpacing.xs,
                      children: [
                        for (final field in visibleFields.take(6))
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: NexSpacing.sm,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: theme.colorScheme.surfaceContainerLowest
                                  .withValues(alpha: 0.85),
                              borderRadius: BorderRadius.circular(
                                NexRadius.pill,
                              ),
                            ),
                            child: Text(
                              field.label.inContext(context),
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                        if (visibleFields.length > 6)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: NexSpacing.sm,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: theme.colorScheme.surfaceContainerLowest
                                  .withValues(alpha: 0.85),
                              borderRadius: BorderRadius.circular(
                                NexRadius.pill,
                              ),
                            ),
                            child: Text(
                              fa
                                  ? '+${nexDigits('${visibleFields.length - 6}', persian: true)}'
                                  : '+${visibleFields.length - 6}',
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ],
              ],
            ),
          ),
          const SizedBox(height: NexSpacing.md),
          NexAutoDirection(
            controller: _name,
            builder: (context, direction) => TextField(
              key: const ValueKey('notebook-create-name'),
              controller: _name,
              textDirection: direction,
              autofocus: true,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _submit(),
              onChanged: (_) {
                if (_nameError) setState(() => _nameError = false);
              },
              decoration: InputDecoration(
                labelText: fa ? 'نام دفتر' : 'Notebook name',
                hintText: fa
                    ? 'مثلاً کارگاه ۱، شعبه غرب، ژورنال شبانه'
                    : 'e.g. Studio 1, Evening Journal',
                errorText: _nameError
                    ? (fa
                          ? 'لطفاً یک نام برای دفتر وارد کنید.'
                          : 'Enter a name for this notebook.')
                    : null,
              ),
            ),
          ),
          const SizedBox(height: NexSpacing.xs),
          Wrap(
            spacing: NexSpacing.xs,
            runSpacing: NexSpacing.xs,
            children: [
              for (final suggestion in suggestions)
                ChoiceChip(
                  label: Text(suggestion),
                  selected: _name.text.trim() == suggestion,
                  onSelected: (_) => setState(() {
                    _name.text = suggestion;
                    _name.selection = TextSelection.collapsed(
                      offset: suggestion.length,
                    );
                    _nameError = false;
                  }),
                ),
            ],
          ),
          const SizedBox(height: NexSpacing.xs),
          Text(
            fa
                ? 'برگه‌ها، عکس‌ها و یادآورهای این دفتر کاملاً مستقل ذخیره می‌شوند.'
                : 'Pages, photos and reminders stay completely separate for this notebook.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: NexSpacing.md),
          FilledButton.icon(
            key: const ValueKey('notebook-create-confirm'),
            onPressed: _submit,
            icon: const Icon(Icons.check),
            label: Text(fa ? 'ایجاد و ورود به دفتر' : 'Create & open notebook'),
          ),
        ],
      ),
    );
  }

  List<String> _nameSuggestions(NotebookCatalogEntry entry, bool fa) {
    final base = fa ? entry.template.fa : entry.template.en;
    return fa
        ? [base, '$base — شخصی', '$base — کار', '$base ۲']
        : [base, '$base — Personal', '$base — Work', '$base 2'];
  }
}

List<String> _templateCapabilityTags(NotebookCatalogEntry entry, bool fa) {
  final tpl = entry.template;
  final tags = <String>[];
  if (entry.family.sharedClients) {
    tags.add(fa ? 'فهرست مشتری‌ها' : 'Clients directory');
  }
  if (tpl.orderAmounts) {
    tags.add(fa ? 'پرداخت و فاکتور' : 'Payments & invoices');
  }
  if (tpl.fields.any((f) => !f.hidden && f.input == NotebookInput.photo)) {
    tags.add(fa ? 'عکس و گالری' : 'Photos & gallery');
  }
  if (tpl.rhythm != null) {
    tags.add(fa ? 'ریتم تکرار' : 'Recurring rhythm');
  } else if (tpl.cycle != null) {
    tags.add(fa ? 'نوبت ترمیم خودکار' : 'Touch-up cycle');
  }
  final dueCount = tpl.fields.where((f) => f.due && !f.hidden).length;
  if (dueCount > 1) {
    tags.add(fa ? 'چند موعد و یادآور' : 'Multi-deadline alerts');
  } else if (dueCount == 1) {
    tags.add(fa ? 'موعد و یادآور' : 'Due & reminders');
  }
  if (tpl.views.isNotEmpty) {
    tags.add(fa ? tpl.views.first.fa : tpl.views.first.en);
  }
  if (entry.familyId == 'personal_journals') {
    tags.add(fa ? 'تقویم حال و مرور' : 'Mood grid & review');
  } else if (entry.familyId == 'my_library') {
    tags.add(fa ? 'پیشرفت و گزیده‌ها' : 'Progress & quotes');
  }
  return tags.take(3).toList();
}

class _TemplateChoiceTile extends StatelessWidget {
  const _TemplateChoiceTile({
    required this.entry,
    required this.accent,
    required this.persian,
    required this.onTap,
  });

  final NotebookCatalogEntry entry;
  final Color accent;
  final bool persian;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tags = _templateCapabilityTags(entry, persian);
    return Padding(
      padding: const EdgeInsets.only(bottom: NexSpacing.xs),
      child: Material(
        color: theme.colorScheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(NexRadius.md),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: ValueKey('pick-template-${entry.familyId}-${entry.templateKey}'),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: NexSpacing.sm,
              vertical: NexSpacing.sm,
            ),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(NexRadius.sm),
                  ),
                  child: Icon(entry.template.icon, color: accent, size: 20),
                ),
                const SizedBox(width: NexSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        entry.label(context),
                        style: theme.textTheme.bodyLarge?.copyWith(
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      if (tags.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Text(
                            tags.join(' · '),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                Icon(
                  Icons.chevron_right,
                  textDirection: Directionality.of(context),
                  size: 20,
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
