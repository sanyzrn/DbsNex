import 'dart:async';

import 'package:flutter/material.dart';
import 'package:nex_client/modules/module_api.dart';

import 'converter_format.dart';

/// The small pieces all three tabs share: a typed date with the app's own
/// calendar picker beside it, a dropdown that is drawn like every other field
/// in Nex, and the quiet notes under a result.

/// A date typed as `year/month/day`, with the calendar picker's button on the
/// same row — the same arrangement the rest of the app uses for a date.
class ConverterDateField extends StatelessWidget {
  const ConverterDateField({
    super.key,
    required this.controller,
    required this.onChanged,
    required this.onPick,
    this.errorText,
    this.fieldKey,
    this.label,
  });

  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final Future<void> Function() onPick;
  final String? errorText;
  final Key? fieldKey;

  /// The field's own name — «از تاریخ» for the first of two — in place of
  /// the generic one when the sheet it is in needs to say which is which.
  final String? label;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: TextField(
            key: fieldKey,
            controller: controller,
            onChanged: onChanged,
            keyboardType: TextInputType.datetime,
            // A date is a number: it reads left to right even in a Persian
            // screen, and the digits themselves are whatever was typed.
            textDirection: TextDirection.ltr,
            textInputAction: TextInputAction.done,
            // Done puts the keyboard away: the answer it was hiding is
            // already on the screen.
            onSubmitted: (_) => FocusScope.of(context).unfocus(),
            decoration: InputDecoration(
              labelText: label ?? converterText(context, 'dateFieldLabel'),
              hintText: converterText(context, 'dateFieldHint'),
              errorText: errorText,
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsetsDirectional.only(
            start: NexSpacing.xs,
            top: 4,
          ),
          child: IconButton(
            tooltip: converterText(context, 'pickDay'),
            icon: const Icon(Icons.calendar_month_outlined),
            onPressed: () => unawaited(onPick()),
          ),
        ),
      ],
    );
  }
}

/// A field that chooses one value. Drawn with the theme's own input
/// decoration — so it has the resting, focus and error outline every other
/// field has — and with the shared dropdown corners and surface.
class ConverterDropdown extends StatelessWidget {
  const ConverterDropdown({
    super.key,
    required this.label,
    required this.value,
    required this.items,
    required this.onChanged,
  });

  final String label;
  final String value;
  final List<DropdownMenuItem<String>> items;
  final ValueChanged<String?>? onChanged;

  @override
  Widget build(BuildContext context) {
    return InputDecorator(
      decoration: InputDecoration(labelText: label),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: value,
          isExpanded: true,
          isDense: true,
          borderRadius: nexDropdownRadius,
          dropdownColor: nexDropdownColor(context),
          items: items,
          onChanged: onChanged,
        ),
      ),
    );
  }
}

/// The calm space a tab keeps for its answer while there is nothing to show
/// yet — a cleared date or number. It keeps the page from jumping and says
/// plainly that no result is waiting to be copied.
class ConverterWaiting extends StatelessWidget {
  const ConverterWaiting({
    super.key,
    required this.icon,
    required this.message,
  });

  final IconData icon;
  final String message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final accent = nexModuleAccent(context, 'converter');
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(NexRadius.xl),
        color: scheme.surfaceContainerHighest,
      ),
      child: Padding(
        padding: const EdgeInsets.all(NexSpacing.md),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: accent.withValues(alpha: 0.16),
              ),
              child: Icon(icon, size: 20, color: accent),
            ),
            const SizedBox(width: NexSpacing.sm + 4),
            Expanded(
              child: Text(
                message,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A quiet line under a result: what the number is based on, what a chart
/// does differently, that a lunar date is calculated.
class ConverterNote extends StatelessWidget {
  const ConverterNote({super.key, required this.text, this.icon});

  final String text;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colour = theme.colorScheme.onSurfaceVariant;
    return Padding(
      padding: const EdgeInsetsDirectional.only(
        top: NexSpacing.sm,
        start: NexSpacing.xs,
        end: NexSpacing.xs,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon ?? Icons.info_outline, size: 16, color: colour),
          const SizedBox(width: NexSpacing.xs + 2),
          Expanded(
            child: Text(
              text,
              style: theme.textTheme.bodySmall?.copyWith(color: colour),
            ),
          ),
        ],
      ),
    );
  }
}

/// One line of a list that pairs a name with a value — a calendar and its
/// date, a size system and its size.
class ConverterInfoRow extends StatelessWidget {
  const ConverterInfoRow({
    super.key,
    required this.label,
    required this.value,
    this.emphasised = false,
  });

  final String label;
  final String value;
  final bool emphasised;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: NexSpacing.xs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(
              label,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          const SizedBox(width: NexSpacing.sm),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: emphasised
                  ? theme.textTheme.titleMedium?.copyWith(
                      color: nexModuleAccent(context, 'converter'),
                    )
                  : theme.textTheme.bodyLarge,
            ),
          ),
        ],
      ),
    );
  }
}
