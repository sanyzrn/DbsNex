import 'dart:async';

import 'package:flutter/material.dart';
import 'package:nex_core/nex_core.dart' show nexDigits;
import 'package:nex_ui/nex_ui.dart';

import '../l10n/app_localizations.dart';
import '../modules/module_registry.dart';
import '../modules/nex_module_store.dart';
import '../platform/nex_preferences.dart';
import '../platform/nex_services.dart';
import '../widgets/nex_shelf.dart';
import 'tools/pinned_module_summary.dart';

/// Mounted only while the person is looking at My details.
class ModuleShelfDetail extends StatefulWidget {
  const ModuleShelfDetail({
    super.key,
    required this.module,
    required this.services,
    required this.preferences,
    required this.onTap,
  });

  final NexModule module;
  final NexServices services;
  final NexPreferences preferences;
  final VoidCallback onTap;

  @override
  State<ModuleShelfDetail> createState() => _ModuleShelfDetailState();
}

class _ModuleShelfDetailState extends State<ModuleShelfDetail> {
  late Future<NexPinnedSummary?> _summary;
  late final StreamSubscription<void> _changes;

  @override
  void initState() {
    super.initState();
    final id = widget.module.id;
    final changes = id == 'cycle'
        ? widget.services.cycleChanges
        : widget.services.moduleChanges.where((m) => m == id).map<void>((_) {});
    _changes = changes.listen((_) => _refresh());
    widget.preferences.addListener(_refresh);
  }

  void _refresh() {
    if (mounted) setState(() => _summary = _read());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _summary = _read();
  }

  @override
  void dispose() {
    widget.preferences.removeListener(_refresh);
    unawaited(_changes.cancel());
    super.dispose();
  }

  Future<NexPinnedSummary?> _read() async {
    final l = AppLocalizations.of(context);
    final id = widget.module.id;
    // Their Home summaries can include a place, item, date title or amount.
    // Count only this module's primary records instead.
    const kinds = {
      'parking': 'session',
      'maintenance': 'asset',
      'occasions': 'occasion',
      'warranty': 'warranty',
      'expenses': 'tx',
    };
    if (kinds[id] case final kind?) {
      final rows = await NexModuleStore(widget.services, id).list(kind);
      return NexPinnedSummary(
        nexDigits('${rows.length}', persian: l.localeName == 'fa'),
        l.modulesRecordLabel(id),
      );
    }
    // Only reviewed tile projections may contribute text. Glance drill-down
    // rows can contain user-entered names, notes or locations.
    const safe = {
      'assets',
      'cheques',
      'converter',
      'family_fund',
      'gold',
      'habits',
      'installments',
      'lent_borrowed',
      'medicine',
      'notebooks',
      'pause',
      'price_lens',
      'prompt_studio',
      'security_tools',
      'words',
      'smoke_free',
    };
    if (id == 'cycle') {
      final periods = await widget.services.cyclePeriods();
      return NexPinnedSummary(
        nexDigits('${periods.length}', persian: l.localeName == 'fa'),
        l.modulesRecordLabel(id),
      );
    }
    if (!safe.contains(id)) return null;
    final summary = await nexPinnedModuleSummary(
      id: id,
      services: widget.services,
      preferences: widget.preferences,
      l10n: l,
    );
    // Quit Habits' second line can be a custom habit name.
    return id == 'smoke_free' && summary != null
        ? NexPinnedSummary(summary.primary)
        : summary;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l = AppLocalizations.of(context);
    final module = widget.module;
    final accent = module.hue.of(theme.brightness);
    return NexViewportCard(
      radius: NexRadius.lg,
      child: NexSurface(
        color: theme.colorScheme.surfaceContainerLow,
        border: BorderSide(color: theme.colorScheme.outlineVariant),
        child: InkWell(
          onTap: widget.onTap,
          child: Padding(
            padding: const EdgeInsets.all(NexSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    NexIconTile(module.icon, color: accent),
                    const SizedBox(width: NexSpacing.sm),
                    Expanded(
                      child: Text(
                        module.title(l),
                        style: theme.textTheme.titleSmall,
                      ),
                    ),
                    const Icon(Icons.arrow_forward, size: 16),
                  ],
                ),
                const SizedBox(height: NexSpacing.md),
                FutureBuilder<NexPinnedSummary?>(
                  future: _summary,
                  builder: (context, result) {
                    final summary = result.data;
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          summary?.primary ??
                              (result.connectionState == ConnectionState.waiting
                                  ? '…'
                                  : l.pinModuleUnavailable),
                          style: theme.textTheme.titleMedium,
                        ),
                        if (summary?.progress case final progress?)
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              vertical: NexSpacing.sm,
                            ),
                            child: LinearProgressIndicator(
                              value: progress,
                              color: accent,
                            ),
                          ),
                        if (summary?.secondary case final detail?)
                          Text(detail, style: theme.textTheme.bodySmall),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
