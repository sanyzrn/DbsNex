import 'package:flutter/material.dart';
import 'package:nex_client/modules/module_api.dart';

import 'converter_format.dart';
import 'converter_strings.dart';
import 'converter_result.dart';
import 'converter_units.dart';
import 'converter_widgets.dart';

/// The Units tab: pick a category, say which unit you have and which you
/// want, and type. The answer follows every keystroke — there is no Convert
/// button, because there is nothing to confirm.
class ConverterUnitsView extends StatelessWidget {
  const ConverterUnitsView({
    super.key,
    required this.category,
    required this.fromId,
    required this.toId,
    required this.controller,
    required this.errorText,
    required this.onCategory,
    required this.onFrom,
    required this.onTo,
    required this.onSwap,
    required this.onChanged,
  });

  final UnitCategory category;
  final String fromId;
  final String toId;
  final TextEditingController controller;
  final String? errorText;
  final ValueChanged<UnitCategory> onCategory;
  final ValueChanged<String> onFrom;
  final ValueChanged<String> onTo;
  final VoidCallback onSwap;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final strings = converterStrings;
    final units = converterUnitsIn(category);
    final items = {
      for (final unit in units) unit.id: converterUnitLabel(context, unit),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          key: const ValueKey('converter-value'),
          controller: controller,
          onChanged: onChanged,
          style: Theme.of(context).textTheme.titleLarge,
          keyboardType: const TextInputType.numberWithOptions(
            decimal: true,
            signed: true,
          ),
          textDirection: TextDirection.ltr,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => FocusScope.of(context).unfocus(),
          decoration: converterInput(
            context,
            strings(context, 'valueLabel'),
            error: errorText,
          ),
        ),
        const SizedBox(height: 12),
        ConverterGroup(
          child: Row(
            children: [
              Expanded(
                child: Column(
                  children: [
                    ConverterPicker(
                      key: const ValueKey('converter-from'),
                      label: strings(context, 'fromLabel'),
                      value: fromId,
                      items: items,
                      onChanged: onFrom,
                    ),
                    const ConverterDivider(),
                    ConverterPicker(
                      key: const ValueKey('converter-to'),
                      label: strings(context, 'toLabel'),
                      value: toId,
                      items: items,
                      onChanged: onTo,
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsetsDirectional.only(end: 12),
                child: IconButton.filledTonal(
                  key: const ValueKey('converter-swap'),
                  tooltip: strings(context, 'swapLabel'),
                  style: IconButton.styleFrom(
                    foregroundColor: converterInk(context),
                    backgroundColor: converterInk(context)
                        .withValues(alpha: .12),
                    minimumSize: const Size.square(48),
                  ),
                  icon: const Icon(Icons.swap_vert_rounded),
                  onPressed: onSwap,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: NexSpacing.md),
        LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            final scale = MediaQuery.textScalerOf(context).scale(12) / 12;
            final columns = (width / (100 * scale)).floor().clamp(1, 3);
            return Wrap(
              runSpacing: 4,
              children: [
                for (final value in UnitCategory.values)
                  SizedBox(
                    width: width / columns,
                    child: ConverterChoice(
                      key: ValueKey('converter-category-${value.name}'),
                      label: strings(context, _categoryKey(value)),
                      icon: _iconFor(value),
                      selected: value == category,
                      onTap: () => onCategory(value),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }

  IconData _iconFor(UnitCategory category) => switch (category) {
    UnitCategory.length => Icons.straighten,
    UnitCategory.mass => Icons.scale_outlined,
    UnitCategory.volume => Icons.water_drop_outlined,
    UnitCategory.temperature => Icons.thermostat,
    UnitCategory.area => Icons.square_foot,
    UnitCategory.speed => Icons.speed,
  };
}

String _categoryKey(UnitCategory category) => switch (category) {
  UnitCategory.length => 'catLength',
  UnitCategory.mass => 'catMass',
  UnitCategory.volume => 'catVolume',
  UnitCategory.temperature => 'catTemperature',
  UnitCategory.area => 'catArea',
  UnitCategory.speed => 'catSpeed',
};
