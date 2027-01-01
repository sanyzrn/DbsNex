import 'dart:async';

import 'package:flutter/material.dart';
import 'package:nex_ui/nex_ui.dart';

import '../l10n/app_localizations.dart';
import '../platform/nex_preferences.dart';
import '../widgets/choice_cards.dart';
import '../widgets/settings_group.dart';
import 'smoothness_lab_display.dart';

/// Hidden developer diagnostic for testing note detail transitions.
class SmoothnessLabScreen extends StatefulWidget {
  const SmoothnessLabScreen({
    super.key,
    required this.preferences,
    this.onMeasure,
    this.onMeasureMotion,
  });

  final NexPreferences preferences;
  final VoidCallback? onMeasure;
  final ValueChanged<NexMotionDiagnostic>? onMeasureMotion;

  @override
  State<SmoothnessLabScreen> createState() => _SmoothnessLabScreenState();
}

class _SmoothnessLabScreenState extends State<SmoothnessLabScreen> {
  Widget _card(String title, List<Widget> children) =>
      NexSettingsGroup(title: title, children: children);

  Widget _loadPreview(
    BuildContext context,
    NexDetailLoadMode mode, {
    required bool selected,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final color = selected ? scheme.primary : scheme.onSurfaceVariant;
    return Icon(
      key: ValueKey(
        mode == NexDetailLoadMode.immediate
            ? 'smoothness-load-immediate'
            : 'smoothness-load-deferred',
      ),
      mode == NexDetailLoadMode.immediate
          ? Icons.bolt_rounded
          : Icons.hourglass_bottom_rounded,
      size: 22,
      color: color,
    );
  }

  String _loadDescription(AppLocalizations l10n, NexDetailLoadMode mode) =>
      switch (mode) {
        NexDetailLoadMode.immediate => l10n.smoothnessLabLoadImmediateDesc,
        NexDetailLoadMode.deferredHeavy => l10n.smoothnessLabLoadDeferredDesc,
      };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final prefs = widget.preferences;
    return ListenableBuilder(
      listenable: prefs,
      builder: (context, _) {
        final lab = prefs.smoothnessLab;
        return Scaffold(
          appBar: NexAppBar(title: Text(l10n.smoothnessLabTitle)),
          body: NexScrollFrame(
            child: ListView(
              padding: EdgeInsets.fromLTRB(
                NexSpacing.md,
                NexSpacing.md,
                NexSpacing.md,
                NexSpacing.lg + nexBottomInset(context),
              ),
              children: [
                Padding(
                  padding: const EdgeInsets.only(bottom: NexSpacing.md),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.info_outline_rounded,
                        size: 18,
                        color: scheme.onSurfaceVariant,
                      ),
                      const SizedBox(width: NexSpacing.sm),
                      Expanded(
                        child: Text(
                          l10n.smoothnessLabInfo,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                _card(l10n.smoothnessLabDetailLoading, [
                  Padding(
                    padding: const EdgeInsets.all(NexSpacing.md),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          l10n.smoothnessLabLoadTitle,
                          style: theme.textTheme.bodyLarge,
                        ),
                        const SizedBox(height: NexSpacing.sm),
                        NexChoiceCards<NexDetailLoadMode>(
                          compact: true,
                          selected: lab.loadMode,
                          onSelected: (mode) =>
                              unawaited(prefs.setSmoothnessLoadMode(mode)),
                          choices: [
                            NexChoice(
                              value: NexDetailLoadMode.immediate,
                              label: l10n.smoothnessLabLoadImmediate,
                              preview: _loadPreview(
                                context,
                                NexDetailLoadMode.immediate,
                                selected:
                                    lab.loadMode == NexDetailLoadMode.immediate,
                              ),
                            ),
                            NexChoice(
                              value: NexDetailLoadMode.deferredHeavy,
                              label: l10n.smoothnessLabLoadDeferred,
                              preview: _loadPreview(
                                context,
                                NexDetailLoadMode.deferredHeavy,
                                selected:
                                    lab.loadMode ==
                                    NexDetailLoadMode.deferredHeavy,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: NexSpacing.sm),
                        Text(
                          _loadDescription(l10n, lab.loadMode),
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ]),
                if (widget.onMeasure != null || widget.onMeasureMotion != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: NexSpacing.sm),
                    child: Text(
                      l10n.smoothnessLabMeasurements,
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                if (widget.onMeasure != null) ...[
                  FilledButton.icon(
                    key: const ValueKey('smoothness-measure'),
                    onPressed: widget.onMeasure,
                    icon: const Icon(Icons.speed_rounded),
                    label: Text(l10n.smoothnessLabMeasure),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(top: NexSpacing.xs),
                    child: Text(
                      l10n.smoothnessLabMeasureHint,
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                ],
                if (widget.onMeasureMotion != null) ...[
                  const SizedBox(height: NexSpacing.sm),
                  FilledButton.icon(
                    key: const ValueKey('smoothness-measure-scroll'),
                    onPressed: () =>
                        widget.onMeasureMotion!(NexMotionDiagnostic.scroll),
                    icon: const Icon(Icons.swap_vert_rounded),
                    label: Text(l10n.smoothnessLabScrollTitle),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(top: NexSpacing.xs),
                    child: Text(
                      l10n.smoothnessLabScrollHint,
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                  const SizedBox(height: NexSpacing.sm),
                  FilledButton.icon(
                    key: const ValueKey('smoothness-measure-pages'),
                    onPressed: () =>
                        widget.onMeasureMotion!(NexMotionDiagnostic.pages),
                    icon: const Icon(Icons.swap_horiz_rounded),
                    label: Text(l10n.smoothnessLabPagesTitle),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(top: NexSpacing.xs),
                    child: Text(
                      l10n.smoothnessLabPagesHint,
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                ],
                const SizedBox(height: NexSpacing.lg),
                const NexDisplayRateSection(),
              ],
            ),
          ),
        );
      },
    );
  }
}
