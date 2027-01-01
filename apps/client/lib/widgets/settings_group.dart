/// The two shapes every tuning screen in this app is built out of.
///
/// They were private to the assistant's settings, which was fine while it was
/// the only screen of its kind. It is not: the daily brief is tuned the same
/// way, from the same section of Settings, and a page that merely *resembles*
/// the one beside it is a page people notice is different without being able
/// to say why. Sharing the widgets is what makes two screens the same rather
/// than similar.
library;

import 'package:flutter/material.dart';
import 'package:nex_ui/nex_ui.dart';

import 'nex_dialog.dart';

/// One labelled card, the same shape Settings uses for its groups.
class NexSettingsGroup extends StatelessWidget {
  const NexSettingsGroup({
    super.key,
    required this.title,
    required this.children,
    this.showHeading = true,
  });

  final String title;
  final List<Widget> children;
  final bool showHeading;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: NexSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (showHeading)
            Padding(
              padding: const EdgeInsetsDirectional.only(
                start: NexSpacing.sm,
                bottom: NexSpacing.sm,
              ),
              child: Text(
                title,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                  letterSpacing: 0.3,
                ),
              ),
            ),
          NexSurface(
            color: theme.colorScheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(NexRadius.lg),
            clipBehavior: Clip.antiAlias,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < children.length; i++) ...[
                  if (i > 0)
                    Divider(
                      height: 1,
                      indent: NexSpacing.md,
                      endIndent: NexSpacing.md,
                      color: theme.colorScheme.outlineVariant,
                    ),
                  children[i],
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A labelled control inside a card: icon and name on one line, the control
/// itself under them at full width.
///
/// The choice cards need the whole width to stay readable, so this is not a
/// `ListTile` with a trailing widget — the label row is the ListTile's look
/// without its layout.
class NexSettingsField extends StatelessWidget {
  const NexSettingsField({
    super.key,
    required this.icon,
    required this.label,
    required this.child,
    this.note,
  });

  final IconData icon;
  final String label;
  final Widget child;

  /// A line under the control that only appears when it has something to say.
  final String? note;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        NexSpacing.md,
        NexSpacing.md,
        NexSpacing.md,
        NexSpacing.md,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(icon, size: 20, color: theme.colorScheme.onSurfaceVariant),
              const SizedBox(width: NexSpacing.sm),
              Expanded(child: Text(label, style: theme.textTheme.bodyMedium)),
            ],
          ),
          const SizedBox(height: NexSpacing.sm),
          child,
          if (note case final text?) ...[
            const SizedBox(height: NexSpacing.sm),
            Text(
              text,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// A compact option shared by the assistant and Recap settings.
class NexSettingOption<T> {
  const NexSettingOption(this.value, this.label, {this.description, this.icon});

  final T value;
  final String label;
  final String? description;
  final IconData? icon;
}

/// A compact, wrapping choice control that keeps the normal tap target size,
/// including at large text scales and on narrow RTL screens.
class NexSettingsChoices<T> extends StatelessWidget {
  const NexSettingsChoices({
    super.key,
    required this.options,
    required this.selected,
    required this.onSelected,
  });

  final List<NexSettingOption<T>> options;
  final T selected;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Wrap(
      spacing: NexSpacing.xs,
      runSpacing: NexSpacing.xs,
      children: [
        for (final option in options)
          ChoiceChip(
            label: Text(option.label),
            selected: selected == option.value,
            showCheckmark: false,
            selectedColor: scheme.primaryContainer,
            labelStyle: TextStyle(
              color: selected == option.value
                  ? scheme.onPrimaryContainer
                  : scheme.onSurface,
            ),
            shape: const StadiumBorder(),
            materialTapTargetSize: MaterialTapTargetSize.padded,
            onSelected: (on) {
              if (on && selected != option.value) {
                nexTick();
                onSelected(option.value);
              }
            },
          ),
      ],
    );
  }
}

/// One compact row, with the full set of options in an accessible dialog.
/// Descriptions stay available without taking up the whole settings page.
class NexSettingsPicker<T> extends StatelessWidget {
  const NexSettingsPicker({
    super.key,
    required this.icon,
    required this.label,
    required this.options,
    required this.selected,
    required this.onSelected,
  });

  final IconData icon;
  final String label;
  final List<NexSettingOption<T>> options;
  final T selected;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) {
    final choice = options.firstWhere((option) => option.value == selected);
    return ListTile(
      leading: Icon(icon),
      title: Text(label),
      subtitle: Text(
        choice.description == null
            ? choice.label
            : '${choice.label} · ${choice.description}',
      ),
      trailing: const Icon(Icons.chevron_right),
      onTap: () async {
        final result = await nexShowDialog<T>(
          context: context,
          builder: (dialogContext) => NexAlertDialog(
            title: Text(label),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: Text(
                  MaterialLocalizations.of(dialogContext).cancelButtonLabel,
                ),
              ),
            ],
            content: SizedBox(
              width: double.maxFinite,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final option in options)
                      ListTile(
                        leading: option.icon == null ? null : Icon(option.icon),
                        title: Text(option.label),
                        subtitle: option.description == null
                            ? null
                            : Text(option.description!),
                        trailing: option.value == selected
                            ? Icon(
                                Icons.check_circle,
                                color: Theme.of(dialogContext)
                                    .colorScheme
                                    .primary,
                              )
                            : null,
                        selected: option.value == selected,
                        onTap: () => Navigator.pop(dialogContext, option.value),
                      ),
                  ],
                ),
              ),
            ),
          ),
        );
        if (result != null && result != selected && context.mounted) {
          nexTick();
          onSelected(result);
        }
      },
    );
  }
}
