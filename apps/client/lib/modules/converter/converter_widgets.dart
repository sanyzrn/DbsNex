import 'dart:async';

import 'package:flutter/material.dart';
import 'package:nex_client/modules/module_api.dart';

import 'converter_format.dart';
import 'converter_result.dart';

class ConverterDivider extends StatelessWidget {
  const ConverterDivider({super.key});
  @override
  Widget build(BuildContext context) => Divider(
    height: 1,
    thickness: 1,
    indent: 16,
    endIndent: 16,
    color: Theme.of(context).colorScheme.onSurface.withValues(alpha: .09),
  );
}

class ConverterGroup extends StatelessWidget {
  const ConverterGroup({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => Material(
    color: Theme.of(context).colorScheme.surfaceContainerHighest
        .withValues(alpha: .68),
    borderRadius: BorderRadius.circular(NexRadius.xl),
    clipBehavior: Clip.antiAlias,
    child: child,
  );
}

InputDecoration converterInput(
  BuildContext context,
  String label, {
  String? hint,
  String? error,
  Widget? suffix,
}) {
  final scheme = Theme.of(context).colorScheme;
  final border = UnderlineInputBorder(
    borderRadius: BorderRadius.circular(NexRadius.lg),
    borderSide: BorderSide.none,
  );
  return InputDecoration(
    labelText: label,
    hintText: hint,
    errorText: error,
    errorMaxLines: 5,
    floatingLabelBehavior: FloatingLabelBehavior.always,
    filled: true,
    fillColor: error == null
        ? scheme.surfaceContainerHighest.withValues(alpha: .68)
        : scheme.errorContainer.withValues(alpha: .32),
    floatingLabelStyle: TextStyle(
      color: error == null ? converterInk(context) : scheme.error,
    ),
    contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
    border: border,
    enabledBorder: border,
    focusedBorder: border.copyWith(
      borderSide: BorderSide(color: converterInk(context), width: 1.5),
    ),
    errorBorder: border.copyWith(borderSide: BorderSide(color: scheme.error)),
    focusedErrorBorder: border.copyWith(
      borderSide: BorderSide(color: scheme.error, width: 1.5),
    ),
    suffixIcon: suffix,
  );
}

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
    return TextField(
      key: fieldKey,
      controller: controller,
      onChanged: onChanged,
      style: Theme.of(context).textTheme.titleLarge,
      keyboardType: TextInputType.datetime,
      textDirection: TextDirection.ltr,
      textInputAction: TextInputAction.done,
      onSubmitted: (_) => FocusScope.of(context).unfocus(),
      decoration: converterInput(
        context,
        label ?? converterText(context, 'dateFieldLabel'),
        hint: converterText(context, 'dateFieldHint'),
        error: errorText,
        suffix: IconButton(
          tooltip: converterText(context, 'pickDay'),
          color: converterInk(context),
          icon: const Icon(Icons.calendar_month_outlined),
          onPressed: () => unawaited(onPick()),
        ),
      ),
    );
  }
}

class ConverterPicker extends StatelessWidget {
  const ConverterPicker({
    super.key,
    required this.label,
    required this.value,
    required this.items,
    required this.onChanged,
    this.icon,
  });
  final String label;
  final String value;
  final Map<String, String> items;
  final ValueChanged<String> onChanged;
  final IconData? icon;

  Future<void> _open(BuildContext context) async {
    FocusScope.of(context).unfocus();
    final choice = await nexShowSheet<String>(
      context: context,
      builder: (ctx) {
        final theme = Theme.of(ctx);
        return ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(ctx).height * .71,
          ),
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.all(NexSpacing.md),
            children: [
              Semantics(
                header: true,
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: Text(label, style: theme.textTheme.titleLarge),
                ),
              ),
              for (final item in items.entries)
                ListTile(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(NexRadius.lg),
                  ),
                  title: Text(item.value),
                  selected: item.key == value,
                  selectedColor: converterInk(ctx),
                  selectedTileColor: converterInk(ctx).withValues(alpha: .10),
                  trailing: item.key == value
                      ? const Icon(Icons.check_rounded)
                      : null,
                  onTap: () => Navigator.of(ctx).pop(item.key),
                ),
            ],
          ),
        );
      },
    );
    if (context.mounted && choice != null) onChanged(choice);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      button: true,
      child: InkWell(
        onTap: () => unawaited(_open(context)),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              if (icon != null) ...[
                Icon(icon, color: converterInk(context), size: 22),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      items[value] ?? '—',
                      style: theme.textTheme.titleMedium,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Icon(
                Icons.unfold_more_rounded,
                size: 20,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class ConverterChoice extends StatelessWidget {
  const ConverterChoice({
    super.key,
    required this.selected,
    required this.label,
    required this.onTap,
    this.icon,
  });
  final bool selected;
  final String label;
  final VoidCallback onTap;
  final IconData? icon;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ink = converterInk(context);
    final color = selected ? ink : theme.colorScheme.onSurfaceVariant;
    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        color: selected ? ink.withValues(alpha: .14) : Colors.transparent,
        animationDuration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 180),
        borderRadius: BorderRadius.circular(NexRadius.lg),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 48),
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 3),
            alignment: Alignment.center,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon != null) ...[
                  Icon(icon, color: color, size: 21),
                  const SizedBox(height: 4),
                ],
                Text(
                  label,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: color,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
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
    final accent = converterInk(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(NexRadius.xl),
        color: accent.withValues(alpha: .055),
      ),
      child: Padding(
        padding: const EdgeInsets.all(NexSpacing.md),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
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
      padding: const EdgeInsets.symmetric(vertical: NexSpacing.sm),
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
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: emphasised
                  ? theme.textTheme.titleMedium?.copyWith(
                      color: converterInk(context),
                    )
                  : theme.textTheme.bodyLarge,
            ),
          ),
        ],
      ),
    );
  }
}
