import 'dart:async';

import 'package:flutter/material.dart';
import 'package:nex_client/modules/module_api.dart';

import 'irr_unit.dart';
import 'provider_picker.dart';
import 'settings.dart';
import 'strings.dart';
import 'widgets.dart';

/// The module's Settings: how a new entry says its money, and the providers
/// quick entry offers. One sheet from one place on the dashboard — a
/// module's preferences are not a page of their own.
Future<void> showInstalmentSettingsSheet(
  BuildContext context, {
  required NexModuleStore store,
}) => nexShowSheet<void>(
  context: context,
  builder: (_) => InstalmentSettingsSheet(store: store),
);

class InstalmentSettingsSheet extends StatefulWidget {
  const InstalmentSettingsSheet({super.key, required this.store});

  final NexModuleStore store;

  @override
  State<InstalmentSettingsSheet> createState() =>
      _InstalmentSettingsSheetState();
}

class _InstalmentSettingsSheetState extends State<InstalmentSettingsSheet> {
  InstalmentSettings _settings = const InstalmentSettings();
  final Set<String> _usedProviderIds = {};
  final _newProvider = TextEditingController();
  bool _loading = true;
  String? _addError;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  @override
  void dispose() {
    _newProvider.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final settings = await readInstalmentSettings(widget.store);
    final used = <String>{};
    if (!mounted) return;
    for (final kind in const ['purchase', 'statement']) {
      for (final record in await widget.store.list(kind)) {
        final id = record.body['providerId'];
        if (id is String && id.isNotEmpty) used.add(id);
      }
    }
    if (!mounted) return;
    setState(() {
      _settings = settings;
      _usedProviderIds
        ..clear()
        ..addAll(used);
      _loading = false;
    });
  }

  Future<void> _save(InstalmentSettings next) async {
    await saveInstalmentSettings(widget.store, next);
    if (mounted) setState(() => _settings = next);
  }

  Future<void> _setUnit(String key) async {
    await _save(_settings.withUnit(IrrUnit.fromKey(key)));
  }

  Future<void> _addProvider() async {
    final name = _newProvider.text.trim();
    if (name.isEmpty || name.length > 40) {
      setState(
        () => _addError = installmentsStrings(context, 'providerNameNeeded'),
      );
      return;
    }
    final next = [
      ..._settings.providers,
      InstalmentCustomProvider(id: widget.store.newId(), name: name),
    ];
    await _save(_settings.withProviders(next));
    if (!mounted) return;
    _newProvider.clear();
    setState(() => _addError = null);
  }

  Future<void> _renameProvider(InstalmentCustomProvider provider) async {
    final s = installmentsStrings;
    final controller = TextEditingController(text: provider.name);
    final name = await nexShowDialog<String>(
      context: context,
      builder: (dialogContext) => NexAlertDialog(
        title: Text(s(context, 'providerRenameTitle')),
        content: NexDialogBody(
          child: NexTextField(
            key: const ValueKey('installments-provider-rename'),
            controller: controller,
            maxLength: 40,
            autofocus: true,
            decoration: InputDecoration(
              labelText: s(context, 'providerNameLabel'),
              counterText: '',
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(s(context, 'close')),
          ),
          TextButton(
            key: const ValueKey('installments-provider-rename-ok'),
            onPressed: () => Navigator.pop(dialogContext, controller.text),
            child: Text(s(context, 'save')),
          ),
        ],
      ),
    );
    controller.dispose();
    final trimmed = name?.trim() ?? '';
    if (trimmed.isEmpty || trimmed.length > 40) return;
    // Renaming the entry changes what quick entry offers from now on; the
    // records already saved keep the name they were saved with.
    await _save(
      _settings.withProviders([
        for (final entry in _settings.providers)
          entry.id == provider.id
              ? InstalmentCustomProvider(id: entry.id, name: trimmed)
              : entry,
      ]),
    );
  }

  Future<void> _removeProvider(InstalmentCustomProvider provider) async {
    // A provider its records still point at is disabled, not removed: what
    // a saved record says about itself never changes.
    if (_usedProviderIds.contains(provider.id)) return;
    await _save(
      _settings.withProviders([
        for (final entry in _settings.providers)
          if (entry.id != provider.id) entry,
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = installmentsStrings;
    final theme = Theme.of(context);
    if (_loading) {
      return const SafeArea(
        child: Padding(
          padding: EdgeInsets.all(NexSpacing.xl),
          child: Center(child: CircularProgressIndicator()),
        ),
      );
    }
    return SafeArea(
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.all(NexSpacing.md),
        children: [
          Text(s(context, 'settings'), style: theme.textTheme.titleLarge),
          const SizedBox(height: NexSpacing.xs),
          Text(s(context, 'settingsUnit'), style: theme.textTheme.titleSmall),
          const SizedBox(height: NexSpacing.xs),
          InstallmentChoices(
            values: const ['toman', 'rial'],
            value: _settings.irrUnit.key,
            onChanged: _setUnit,
          ),
          const SizedBox(height: NexSpacing.xs),
          Text(
            s(context, 'settingsUnitHint'),
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: NexSpacing.md),
          Text(
            s(context, 'settingsProviders'),
            style: theme.textTheme.titleSmall,
          ),
          const SizedBox(height: NexSpacing.xs),
          Text(
            s(context, 'settingsProvidersHint'),
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: NexSpacing.sm),
          for (final id in const ['snappay', 'digipay', 'torobpay'])
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              leading: InstalmentProviderLogo(
                id: id,
                name: instalmentProviderName(context, id),
              ),
              title: Text(instalmentProviderName(context, id)),
              subtitle: Text(s(context, 'providerBuiltIn')),
              onTap: null,
            ),
          for (final provider in _settings.providers)
            ListTile(
              key: ValueKey('installments-managed-${provider.id}'),
              dense: true,
              contentPadding: EdgeInsets.zero,
              leading: InstalmentProviderLogo(
                id: provider.id,
                name: provider.name,
              ),
              title: Text(provider.name),
              subtitle: _usedProviderIds.contains(provider.id)
                  ? Text(s(context, 'providerInUse'))
                  : null,
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    key: ValueKey('installments-managed-rename-${provider.id}'),
                    tooltip: s(context, 'providerRenameTitle'),
                    onPressed: () => _renameProvider(provider),
                    icon: const Icon(Icons.edit_outlined),
                  ),
                  IconButton(
                    key: ValueKey('installments-managed-remove-${provider.id}'),
                    tooltip: s(context, 'providerRemove'),
                    // A provider with history stays: its records keep
                    // pointing at it, and removing it would only make the
                    // picker forget a name still in use.
                    onPressed: _usedProviderIds.contains(provider.id)
                        ? null
                        : () => _removeProvider(provider),
                    icon: const Icon(Icons.delete_outline),
                  ),
                ],
              ),
            ),
          const SizedBox(height: NexSpacing.xs),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: NexTextField(
                  key: const ValueKey('installments-provider-new'),
                  controller: _newProvider,
                  maxLength: 40,
                  decoration: InputDecoration(
                    labelText: s(context, 'providerNameLabel'),
                    hintText: s(context, 'providerNameHint'),
                    counterText: '',
                    errorText: _addError,
                  ),
                ),
              ),
              const SizedBox(width: NexSpacing.sm),
              Padding(
                padding: const EdgeInsets.only(top: NexSpacing.sm),
                child: FilledButton.tonalIcon(
                  key: const ValueKey('installments-provider-add'),
                  onPressed: _addProvider,
                  icon: const Icon(Icons.add),
                  label: Text(s(context, 'addProvider')),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
