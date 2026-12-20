import 'package:flutter/material.dart';
import 'package:nex_client/modules/module_api.dart';

import 'converter_format.dart';
import 'converter_size_tables.dart';
import 'converter_sizes.dart';
import 'converter_strings.dart';
import 'converter_widgets.dart';

/// The Sizes tab: a chart, the system whose number you have, and the size —
/// with the body measurement that number stands for written beside it, and
/// every other system's number for the same body.
class ConverterSizesView extends StatelessWidget {
  const ConverterSizesView({
    super.key,
    required this.chart,
    required this.system,
    required this.rowIndex,
    required this.onChart,
    required this.onSystem,
    required this.onRow,
  });

  final SizeChart chart;
  final SizeSystem system;
  final int rowIndex;
  final ValueChanged<String> onChart;
  final ValueChanged<String> onSystem;
  final ValueChanged<int> onRow;

  @override
  Widget build(BuildContext context) {
    final strings = converterStrings;
    // A row without a number in this system cannot be chosen, so the field
    // always points at one that can.
    final rows = [
      for (var index = 0; index < chart.rows.length; index++)
        if (chart.rows[index].sizeIn(system.id) != null) index,
    ];
    if (rows.isEmpty) return const SizedBox.shrink();
    final selected = rows.contains(rowIndex) ? rowIndex : rows.first;
    final row = chart.rows[selected];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ConverterGroup(
          child: Column(
            children: [
              ConverterPicker(
                key: const ValueKey('converter-chart'),
                icon: _iconFor(chart.id),
                label: strings(context, 'chartLabel'),
                value: chart.id,
                items: {
                  for (final value in converterSizeCharts)
                    value.id: strings(context, value.titleKey),
                },
                onChanged: onChart,
              ),
              const ConverterDivider(),
              ConverterPicker(
                key: const ValueKey('converter-size-system'),
                icon: Icons.language_rounded,
                label: strings(context, 'sizeSystemLabel'),
                value: system.id,
                items: {
                  for (final value in chart.systems)
                    value.id: strings(context, value.labelKey),
                },
                onChanged: onSystem,
              ),
              const ConverterDivider(),
              ConverterPicker(
                key: const ValueKey('converter-size'),
                icon: Icons.straighten_rounded,
                label: strings(context, 'sizeLabel'),
                value: '$selected',
                items: {
                  for (final index in rows)
                    '$index': _sizeItem(context, chart.rows[index], system),
                },
                onChanged: (value) => onRow(int.parse(value)),
              ),
            ],
          ),
        ),
        const SizedBox(height: NexSpacing.lg),
        NexShelfHeading(
          title: strings(context, 'sizeAllSystems'),
          icon: Icons.straighten,
        ),
        const SizedBox(height: NexSpacing.sm),
        ConverterGroup(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final value in chart.systems)
                  ConverterInfoRow(
                    label: strings(context, value.labelKey),
                    value: converterSizeText(
                      context,
                      row.sizeIn(value.id) ?? '—',
                    ),
                    emphasised: value.id == system.id,
                  ),
                if (row.measures.isNotEmpty)
                  Divider(
                    height: NexSpacing.lg,
                    color: Theme.of(context).colorScheme.outlineVariant,
                  ),
                for (final measure in row.measures)
                  ConverterInfoRow(
                    label: converterMeasureName(context, measure.key),
                    value: converterMeasureText(context, measure),
                  ),
              ],
            ),
          ),
        ),
        ConverterNote(text: strings(context, 'sizeNote')),
      ],
    );
  }

  /// «۳۸ · ۸۸ سانتیمتر» — the size and the measurement it stands for, so no
  /// number appears on its own.
  String _sizeItem(BuildContext context, SizeRow row, SizeSystem system) {
    final size = converterSizeText(context, row.sizeIn(system.id) ?? '—');
    if (row.measures.isEmpty) return size;
    return '$size · ${converterMeasureText(context, row.measures.first)}';
  }

  IconData _iconFor(String chartId) => switch (chartId) {
    'womenShoes' || 'menShoes' || 'childrenShoes' => Icons.directions_walk,
    'rings' => Icons.circle_outlined,
    _ => Icons.checkroom_outlined,
  };
}
