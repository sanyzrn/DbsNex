import 'package:flutter/material.dart';
import 'package:nex_client/modules/module_api.dart';

import 'model.dart';
import 'settings.dart';
import 'strings.dart';

/// What a provider choice means for the record: the provider [id] (always
/// one of the module's own), the person-given [name] when the provider is
/// "other", and the managed entry's [customId] when it came from Settings.
class InstalmentProviderChoice {
  const InstalmentProviderChoice({
    required this.id,
    this.name = '',
    this.customId = '',
  });

  final String id, name, customId;

  bool matches(InstalmentRecord record) =>
      record.provider == id &&
      record.providerName.trim() == name.trim() &&
      record.providerId.trim() == customId.trim();
}

/// A small, local mark for a provider — the first letter of its name on a
/// soft tile of its own stable colour. Never a remote image: nothing is
/// fetched, and the mark works offline and in both themes. A name that
/// starts with a Persian letter draws that letter, not a Latin one.
class InstalmentProviderLogo extends StatelessWidget {
  const InstalmentProviderLogo({
    super.key,
    required this.id,
    required this.name,
    this.size = 36,
  });

  /// A stable id — a built-in provider or a managed entry's id — so the
  /// same provider keeps the same colour.
  final String id;
  final String name;
  final double size;

  static const _builtinHues = <String, double>{
    'snappay': 168,
    'digipay': 258,
    'torobpay': 28,
  };

  Color _color(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    var hue = _builtinHues[id];
    if (hue == null) {
      // A managed provider's colour comes from its stable id, not its
      // name: renaming it must not repaint its history.
      var hash = 0;
      for (final unit in id.codeUnits) {
        hash = (hash * 31 + unit) % 1000003;
      }
      hue = (hash % 360).toDouble();
    }
    return HSLColor.fromAHSL(
      1,
      hue,
      dark ? 0.45 : 0.55,
      dark ? 0.72 : 0.86,
    ).toColor();
  }

  @override
  Widget build(BuildContext context) {
    final letter = name.trim().isEmpty
        ? '?'
        : name.trim().characters.first.toUpperCase();
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: _color(context),
          borderRadius: BorderRadius.circular(NexRadius.sm),
        ),
        alignment: Alignment.center,
        child: Text(
          letter,
          style: Theme.of(context).textTheme.titleSmall
              ?.copyWith(color: Theme.of(context).colorScheme.onSurface),
        ),
      ),
    );
  }
}

String _builtinName(BuildContext context, String id) =>
    installmentsStrings(context, switch (id) {
      'snappay' => 'providerSnappay',
      'digipay' => 'providerDigipay',
      'torobpay' => 'providerTorobpay',
      _ => 'providerOther',
    });

/// The compact provider row: a local mark, the provider's name, and a
/// chevron saying it opens. Replaces the full-width segmented bar, which on
/// a small phone pushed the amount below the fold.
class InstalmentProviderField extends StatelessWidget {
  const InstalmentProviderField({
    super.key,
    required this.fieldKey,
    required this.label,
    required this.value,
    this.providers = const [],
    required this.onChanged,
  });

  final Key? fieldKey;
  final String label;
  final InstalmentProviderChoice value;
  final List<InstalmentCustomProvider> providers;
  final ValueChanged<InstalmentProviderChoice> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = installmentsStrings;
    final shown = value.id == 'other'
        ? (value.name.trim().isEmpty
              ? s(context, 'providerOther')
              : value.name.trim())
        : _builtinName(context, value.id);
    return Semantics(
      button: true,
      label: '$label: $shown',
      child: InkWell(
        key: fieldKey,
        onTap: () async {
          final picked = await showInstalmentProviderSheet(
            context,
            title: label,
            value: value,
            providers: providers,
          );
          if (picked != null && context.mounted) onChanged(picked);
        },
        borderRadius: BorderRadius.circular(NexRadius.lg),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: NexSpacing.sm),
          child: Row(
            children: [
              InstalmentProviderLogo(
                id: value.customId.isEmpty ? value.id : value.customId,
                name: shown,
              ),
              const SizedBox(width: NexSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    Text(
                      shown,
                      style: theme.textTheme.titleSmall,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One provider row inside the sheet: its mark, its name and — when it is
/// the current choice — its selection mark.
class _ProviderOption extends StatelessWidget {
  const _ProviderOption({
    required this.logo,
    required this.name,
    required this.selected,
    required this.onSelected,
  });

  final String logo, name;
  final bool selected;
  final VoidCallback onSelected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListTile(
      leading: InstalmentProviderLogo(id: logo, name: name),
      title: Text(name),
      trailing: selected
          ? Icon(Icons.check, color: theme.colorScheme.primary)
          : null,
      onTap: onSelected,
    );
  }
}

Future<InstalmentProviderChoice?> showInstalmentProviderSheet(
  BuildContext context, {
  required String title,
  required InstalmentProviderChoice value,
  List<InstalmentCustomProvider> providers = const [],
}) => nexShowSheet<InstalmentProviderChoice>(
  context: context,
  builder: (sheetContext) =>
      _ProviderSheet(title: title, value: value, providers: providers),
);

class _ProviderSheet extends StatefulWidget {
  const _ProviderSheet({
    required this.title,
    required this.value,
    required this.providers,
  });

  final String title;
  final InstalmentProviderChoice value;
  final List<InstalmentCustomProvider> providers;

  @override
  State<_ProviderSheet> createState() => _ProviderSheetState();
}

class _ProviderSheetState extends State<_ProviderSheet> {
  /// The choice this sheet is holding. A built-in or managed provider is
  /// returned the moment it is tapped; "Other provider" is held here so the
  /// name field can be revealed and filled first.
  late InstalmentProviderChoice _choice = widget.value;
  late final _otherName = TextEditingController(
    text: widget.value.id == 'other' ? widget.value.name : '',
  );

  bool get _other => _choice.id == 'other';

  @override
  void dispose() {
    _otherName.dispose();
    super.dispose();
  }

  void _pop(InstalmentProviderChoice choice) => Navigator.pop(context, choice);

  @override
  Widget build(BuildContext context) {
    final s = installmentsStrings;
    final theme = Theme.of(context);
    return SafeArea(
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.all(NexSpacing.md),
        children: [
          Text(widget.title, style: theme.textTheme.titleLarge),
          const SizedBox(height: NexSpacing.xs),
          for (final id in const ['snappay', 'digipay', 'torobpay'])
            _ProviderOption(
              logo: id,
              name: _builtinName(context, id),
              selected: _choice.id == id,
              onSelected: () => _pop(InstalmentProviderChoice(id: id)),
            ),
          for (final provider in widget.providers)
            _ProviderOption(
              logo: provider.id,
              name: provider.name,
              selected: _other && _choice.customId == provider.id,
              onSelected: () => _pop(
                InstalmentProviderChoice(
                  id: 'other',
                  name: provider.name,
                  customId: provider.id,
                ),
              ),
            ),
          _ProviderOption(
            logo: 'other',
            name: s(context, 'providerOther'),
            selected: _other && _choice.customId.isEmpty,
            onSelected: () => setState(
              () => _choice = const InstalmentProviderChoice(id: 'other'),
            ),
          ),
          if (_other) ...[
            Padding(
              padding: const EdgeInsetsDirectional.only(
                start: NexSpacing.md,
                end: NexSpacing.md,
                bottom: NexSpacing.xs,
              ),
              child: NexTextField(
                key: const ValueKey('installments-provider-name'),
                controller: _otherName,
                maxLength: 40,
                decoration: InputDecoration(
                  labelText: s(context, 'providerNameLabel'),
                  hintText: s(context, 'providerNameHint'),
                  counterText: '',
                ),
              ),
            ),
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: TextButton(
                key: const ValueKey('installments-provider-ok'),
                onPressed: () => _pop(
                  InstalmentProviderChoice(id: 'other', name: _otherName.text),
                ),
                child: Text(s(context, 'done')),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
