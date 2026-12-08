part of 'home.dart';

/// The inside of the Filters sheet. It writes straight back through
/// [onChanged], so the chips behind the sheet update as each choice is made.
class _FilterSheet extends StatefulWidget {
  const _FilterSheet({
    required this.provider,
    required this.namedProviders,
    required this.status,
    required this.month,
    required this.months,
    required this.current,
    required this.onChanged,
  });

  final String provider, status;
  final Map<String, String> namedProviders;
  final NexModuleMonth? month;
  final List<NexModuleMonth> months;
  final NexModuleMonth current;
  final void Function(String provider, String status, NexModuleMonth? month)
  onChanged;

  @override
  State<_FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends State<_FilterSheet> {
  late String _provider = widget.provider;
  late String _status = widget.status;
  late NexModuleMonth? _month = widget.month;

  void _apply() => widget.onChanged(_provider, _status, _month);

  @override
  Widget build(BuildContext context) {
    final s = installmentsStrings;
    final theme = Theme.of(context);
    Widget monthRow(NexModuleMonth? month, String label, String key) =>
        ListTile(
          key: ValueKey(key),
          dense: true,
          contentPadding: EdgeInsets.zero,
          leading: Icon(
            month == _month
                ? Icons.radio_button_checked
                : Icons.radio_button_off,
          ),
          title: Text(label),
          onTap: () {
            setState(() => _month = month);
            _apply();
          },
        );
    return SafeArea(
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.all(NexSpacing.md),
        children: [
          Text(s(context, 'filters'), style: theme.textTheme.titleLarge),
          const SizedBox(height: NexSpacing.sm),
          Text(s(context, 'filterProvider'), style: theme.textTheme.titleSmall),
          const SizedBox(height: NexSpacing.xs),
          InstallmentChoices(
            values: const ['any', 'snappay', 'digipay', 'torobpay', 'other'],
            value: _provider,
            prefix: 'provider',
            onChanged: (v) {
              setState(() => _provider = v);
              _apply();
            },
          ),
          if (widget.namedProviders.isNotEmpty)
            Wrap(
              spacing: NexSpacing.sm,
              children: [
                for (final entry in widget.namedProviders.entries)
                  ChoiceChip(
                    key: ValueKey('installments-filter-provider-${entry.key}'),
                    label: Text(entry.value),
                    selected: _provider == entry.key,
                    onSelected: (_) {
                      setState(() => _provider = entry.key);
                      _apply();
                    },
                  ),
              ],
            ),
          const SizedBox(height: NexSpacing.sm),
          Text(s(context, 'filterStatus'), style: theme.textTheme.titleSmall),
          const SizedBox(height: NexSpacing.xs),
          InstallmentChoices(
            values: const ['all', 'open', 'overdueFilter', 'paidFilter'],
            value: _status,
            onChanged: (v) {
              setState(() => _status = v);
              _apply();
            },
          ),
          const SizedBox(height: NexSpacing.sm),
          Text(s(context, 'filterMonth'), style: theme.textTheme.titleSmall),
          const SizedBox(height: NexSpacing.xs),
          monthRow(null, s(context, 'monthAll'), 'installments-month-all'),
          monthRow(
            widget.current,
            s(context, 'monthThis'),
            'installments-month-this',
          ),
          for (final month in widget.months)
            if (month != widget.current)
              monthRow(
                month,
                month.title(context),
                'installments-month-${month.year}-${month.month}',
              ),
          const SizedBox(height: NexSpacing.sm),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton(
              key: const ValueKey('installments-filters-reset'),
              onPressed: () {
                setState(() {
                  _provider = 'any';
                  _status = 'all';
                  _month = null;
                });
                _apply();
              },
              child: Text(s(context, 'filtersReset')),
            ),
          ),
        ],
      ),
    );
  }
}
