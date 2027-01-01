import 'dart:async';
import 'dart:ui' show BoxWidthStyle;

import 'package:flutter/material.dart';
import 'package:nex_ui/nex_ui.dart';

import '../l10n/app_localizations.dart';

import 'package:nex_ai/cloud.dart';

import '../platform/nex_preferences.dart';
import '../screens/memory_screen.dart';
import 'settings_group.dart';
import 'nex_capsule_slider.dart';
import 'nex_text_field.dart';

/// Shared by the dedicated page and the assistant's in-chat settings.
class AssistantSettingsBody extends StatefulWidget {
  const AssistantSettingsBody({
    super.key,
    required this.preferences,
    this.controller,
    this.padding = const EdgeInsets.fromLTRB(
      NexSpacing.md,
      NexSpacing.md,
      NexSpacing.md,
      NexSpacing.lg,
    ),
    this.shrinkWrap = false,
    this.extraAccessRows = const [],
  });

  final NexPreferences preferences;

  /// The enclosing sheet's scrollable, when there is one — a sheet only
  /// resizes to a drag if the list inside it is the one it handed down.
  final ScrollController? controller;

  final EdgeInsets padding;
  final bool shrinkWrap;
  final List<Widget> extraAccessRows;

  @override
  State<AssistantSettingsBody> createState() => _AssistantSettingsBodyState();
}

class _AssistantSettingsBodyState extends State<AssistantSettingsBody> {
  late final TextEditingController _name = TextEditingController(
    text: widget.preferences.aiUserName,
  );
  late final TextEditingController _instruction = TextEditingController(
    text: widget.preferences.aiInstruction,
  );

  @override
  void dispose() {
    _name.dispose();
    _instruction.dispose();
    super.dispose();
  }

  void _saveInstruction(String value) =>
      unawaited(widget.preferences.setAiInstruction(value));

  void _saveName(String value) =>
      unawaited(widget.preferences.setAiUserName(value));

  @override
  Widget build(BuildContext context) {
    final preferences = widget.preferences;
    final l10n = AppLocalizations.of(context);
    return AnimatedBuilder(
      animation: preferences,
      builder: (context, _) => ListView(
        controller: widget.controller,
        shrinkWrap: widget.shrinkWrap,
        padding: widget.padding,
        children: [
          NexSettingsGroup(
            title: l10n.assistantAboutYouGroup,
            children: [
              NexSettingsField(
                icon: Icons.badge_outlined,
                label: l10n.assistantCallMe,
                note: l10n.assistantAboutYouNote,
                child: NexAutoDirection(
                  controller: _name,
                  builder: (context, direction) => TextField(
                    controller: _name,
                    selectionWidthStyle: BoxWidthStyle.tight,
                    contextMenuBuilder: nexReadingMenu,
                    onChanged: _saveName,
                    maxLength: NexPreferences.aiUserNameMaxLength,
                    textDirection: direction,
                    textCapitalization: TextCapitalization.words,
                    decoration: InputDecoration(
                      hintText: l10n.assistantCallMeHint,
                      isDense: true,
                      counterText: '',
                    ),
                  ),
                ),
              ),
              ListTile(
                key: const ValueKey('assistant-memory-row'),
                leading: const Icon(Icons.psychology_outlined),
                title: Text(l10n.assistantMemoryShortcut),
                trailing: const Icon(Icons.chevron_right),
                enabled: preferences.aiEnabled,
                onTap: !preferences.aiEnabled
                    ? null
                    : () => unawaited(
                        Navigator.of(context).push<void>(
                          NexPageRoute<void>(
                            builder: (_) =>
                                MemoryScreen(preferences: preferences),
                          ),
                        ),
                      ),
              ),
              NexSettingsPicker<AiResponseStyle>(
                icon: Icons.record_voice_over_outlined,
                label: l10n.assistantResponseStyle,
                selected: preferences.aiResponseStyle,
                onSelected: (value) =>
                    unawaited(preferences.setAiResponseStyle(value)),
                options: [
                  NexSettingOption(
                    AiResponseStyle.natural,
                    l10n.assistantStyleNatural,
                  ),
                  NexSettingOption(
                    AiResponseStyle.friendly,
                    l10n.assistantStyleFriendly,
                  ),
                  NexSettingOption(
                    AiResponseStyle.formal,
                    l10n.assistantStyleFormal,
                  ),
                  NexSettingOption(
                    AiResponseStyle.serious,
                    l10n.assistantStyleSerious,
                  ),
                  NexSettingOption(
                    AiResponseStyle.romantic,
                    l10n.assistantStyleRomantic,
                  ),
                  NexSettingOption(
                    AiResponseStyle.custom,
                    l10n.assistantStyleCustom,
                  ),
                ],
              ),
              if (preferences.aiResponseStyle == AiResponseStyle.custom)
                NexSettingsField(
                  icon: Icons.format_quote_outlined,
                  label: l10n.assistantInstructionSubtitle,
                  child: NexTextField(
                    controller: _instruction,
                    onChanged: _saveInstruction,
                    maxLength: NexPreferences.aiInstructionMaxLength,
                    maxLines: 3,
                    minLines: 1,
                    textInputAction: TextInputAction.newline,
                    decoration: InputDecoration(
                      hintText: l10n.assistantInstructionHint,
                    ),
                  ),
                ),
              NexSettingsField(
                icon: Icons.notes_outlined,
                label: l10n.assistantLength,
                child: NexSettingsChoices<AiAnswerLength>(
                  selected: preferences.aiAnswerLength,
                  onSelected: (value) =>
                      unawaited(preferences.setAiAnswerLength(value)),
                  options: [
                    NexSettingOption(
                      AiAnswerLength.brief,
                      l10n.assistantLengthBrief,
                    ),
                    NexSettingOption(
                      AiAnswerLength.standard,
                      l10n.assistantLengthStandard,
                    ),
                    NexSettingOption(
                      AiAnswerLength.full,
                      l10n.assistantLengthFull,
                    ),
                  ],
                ),
              ),
              _CreativitySlider(preferences: preferences),
            ],
          ),
          NexSettingsGroup(
            title: l10n.assistantReachGroup,
            children: [
              NexSettingsField(
                icon: Icons.layers_outlined,
                label: l10n.assistantContext,
                note:
                    NexPreferences.aiNotesContextIsSlow(
                      preferences.aiNotesContextCount,
                    )
                    ? l10n.assistantContextSlow
                    : preferences.aiNotesContextCount == 0
                    ? l10n.assistantContextNoneNote
                    : null,
                child: NexSettingsChoices<int>(
                  selected: preferences.aiNotesContextCount,
                  onSelected: (value) =>
                      unawaited(preferences.setAiNotesContextCount(value)),
                  options: [
                    for (final count in NexPreferences.aiNotesContextChoices)
                      NexSettingOption(
                        count,
                        count == 0
                            ? l10n.assistantContextNone
                            : l10n.assistantContextCount(count),
                      ),
                  ],
                ),
              ),
              NexSwitchTile(
                secondary: const Icon(Icons.fence_outlined),
                value: preferences.aiNotesOnly,
                onChanged: (value) =>
                    unawaited(preferences.setAiNotesOnly(value)),
                title: Text(l10n.assistantScope),
                subtitle: Text(l10n.assistantScopeSubtitle),
              ),
              NexSwitchTile(
                key: const ValueKey('assistant-use-tools'),
                secondary: const Icon(Icons.widgets_outlined),
                value: preferences.aiUseTools,
                onChanged: (value) =>
                    unawaited(preferences.setAiUseTools(value)),
                title: Text(l10n.assistantUseTools),
                subtitle: Text(l10n.assistantUseToolsSubtitle),
              ),
              if (preferences.aiProvider.supportsTranscription)
                NexSwitchTile(
                  secondary: const Icon(Icons.record_voice_over_outlined),
                  value: preferences.aiVoiceReview,
                  onChanged: (value) =>
                      unawaited(preferences.setAiVoiceReview(value)),
                  title: Text(l10n.assistantVoiceReview),
                  subtitle: Text(l10n.assistantVoiceReviewSubtitle),
                ),
              ...widget.extraAccessRows,
            ],
          ),
        ],
      ),
    );
  }
}

/// The three existing creativity levels, using the native slider's keyboard,
/// drag and accessibility behavior rather than adding a new AI parameter.
class _CreativitySlider extends StatelessWidget {
  const _CreativitySlider({required this.preferences});

  final NexPreferences preferences;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    const values = AiCreativity.values;
    final labels = [
      l10n.assistantCreativityPrecise,
      l10n.assistantCreativityBalanced,
      l10n.assistantCreativityInventive,
    ];
    final current = preferences.aiCreativity.index;
    return Padding(
      padding: const EdgeInsets.all(NexSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(l10n.assistantCreativity, style: theme.textTheme.bodyMedium),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: scheme.primaryContainer,
                      borderRadius: BorderRadius.circular(NexRadius.sm),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: NexSpacing.md,
                        vertical: NexSpacing.xs,
                      ),
                      child: Text(
                        labels[current],
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: scheme.onPrimaryContainer,
                        ),
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: l10n.cropReset,
                    onPressed: current == AiCreativity.balanced.index
                        ? null
                        : () => unawaited(
                            preferences.setAiCreativity(AiCreativity.balanced),
                          ),
                    icon: const Icon(Icons.restart_alt_rounded),
                  ),
                ],
              ),
            ],
          ),
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              trackHeight: NexSpacing.sm,
              trackShape: const NexCapsuleTrack(ramp: true),
              activeTrackColor: scheme.primary,
              inactiveTrackColor: Color.alphaBlend(
                scheme.primary.withValues(alpha: .12),
                scheme.surfaceContainerHighest,
              ),
              thumbColor: Colors.white,
              thumbShape: NexCapsuleThumb(
                outline: Color.lerp(Colors.white, scheme.outline, .36)!,
                grip: nexReadableOn(
                  scheme.onSurfaceVariant,
                  Colors.white,
                  ratio: 3,
                ),
                shadow: scheme.shadow.withValues(alpha: .14),
              ),
              overlayShape: const RoundSliderOverlayShape(
                overlayRadius: NexSpacing.md,
              ),
              overlayColor: scheme.primary.withValues(alpha: .12),
              tickMarkShape: SliderTickMarkShape.noTickMark,
              showValueIndicator: ShowValueIndicator.never,
            ),
            child: Slider(
              key: const ValueKey('assistant-creativity-slider'),
              value: current.toDouble(),
              max: (values.length - 1).toDouble(),
              divisions: values.length - 1,
              label: labels[current],
              semanticFormatterCallback: (value) => labels[value.round()],
              onChanged: (value) {
                if (values[value.round()] != preferences.aiCreativity) {
                  unawaited(preferences.setAiCreativity(values[value.round()]));
                }
              },
            ),
          ),
          Row(
            children: [
              Expanded(
                child: Text(labels.first, style: theme.textTheme.bodySmall),
              ),
              Expanded(
                child: Text(
                  labels.last,
                  textAlign: TextAlign.end,
                  style: theme.textTheme.bodySmall,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
