import 'dart:async';

import 'package:flutter/material.dart';
import 'package:nex_ai/cloud.dart';
import 'package:nex_ui/nex_ui.dart';

import '../l10n/app_localizations.dart';
import '../platform/nex_preferences.dart';
import '../widgets/settings_group.dart';
import '../widgets/nex_shelf.dart';
import '../widgets/nex_text_field.dart';
import '../widgets/nex_dialog.dart';
import '../modules/module_registry.dart';

/// What the card at the top of the timeline is for — asked rather than
/// assumed.
///
/// The brief had one shape and it was a good one, but it was the answer to a
/// question that has more than one answer. Somebody who wants to be told what
/// is overdue and nothing else, somebody who wants a suggestion about what to
/// do first, and somebody who wants nothing leaving their phone are three
/// different people, and the app only ever agreed with the first.
///
/// A pushed screen, like the assistant's and the provider's beside it
/// in the same section of Settings. It was a bottom sheet first, and that was
/// the mistake: a sheet among pushed pages closes differently, scrolls
/// differently and sits at a different height, so the one page in that group
/// that behaved unlike the rest was the newest one. It is built out of the
/// same [NexSettingsGroup] and [NexSettingsField] they are, which is what
/// makes it the same rather than similar.
class BriefScreen extends StatefulWidget {
  const BriefScreen({super.key, required this.preferences});

  final NexPreferences preferences;

  @override
  State<BriefScreen> createState() => _BriefScreenState();
}

class _BriefScreenState extends State<BriefScreen> {
  late final TextEditingController _instruction = TextEditingController(
    text: widget.preferences.briefInstruction,
  );

  @override
  void dispose() {
    _instruction.dispose();
    super.dispose();
  }

  void _saveInstruction(String value) =>
      unawaited(widget.preferences.setBriefInstruction(value));

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: NexAppBar(title: Text(l10n.briefTitle)),
      // Rebuilt from the preferences themselves rather than from `setState`
      // after each write, the same way the assistant's settings are: every
      // control here writes through `preferences`, which notifies, and a
      // screen that listens cannot show a stale answer to a choice somebody
      // just made.
      body: NexScrollFrame(
        child: AnimatedBuilder(
          animation: widget.preferences,
          builder: (context, _) => _body(context, l10n),
        ),
      ),
    );
  }

  Widget _body(BuildContext context, AppLocalizations l10n) {
    final prefs = widget.preferences;
    final style = prefs.briefStyle;
    final hasModel = prefs.aiEnabled && aiTextAvailableWith(prefs.aiProvider);

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        NexSpacing.md,
        NexSpacing.md,
        NexSpacing.md,
        NexSpacing.lg,
      ),
      children: [
        // The whole card, on or off, before any of its options: somebody who
        // does not want it should not have to read five styles to find out
        // how to stop it (1.94.0). Off sends nothing to a provider.
        Padding(
          padding: const EdgeInsets.only(bottom: NexSpacing.md),
          child: NexPanel(
            padding: EdgeInsets.zero,
            child: NexSwitchTile(
              key: const ValueKey('brief-enabled'),
              secondary: const Icon(Icons.auto_awesome_outlined),
              title: Text(l10n.briefEnabled),
              subtitle: Text(
                prefs.showDaySummary
                    ? l10n.briefEnabledOn
                    : l10n.briefEnabledOff,
              ),
              value: prefs.showDaySummary,
              onChanged: (on) => unawaited(prefs.setShowDaySummary(on)),
            ),
          ),
        ),
        if (prefs.showDaySummary) ...[
          NexSettingsGroup(
            title: l10n.briefStyleLabel,
            showHeading: false,
            children: [
              NexSettingsPicker<NexBriefStyle>(
                icon: Icons.auto_awesome_outlined,
                label: l10n.briefStyleLabel,
                options: [
                  for (final entry in _styles(l10n))
                    NexSettingOption(
                      entry.value,
                      entry.label,
                      description: entry.about,
                      icon: entry.icon,
                    ),
                ],
                selected: style,
                onSelected: (value) => unawaited(prefs.setBriefStyle(value)),
              ),
              if (!style.usesModel || !hasModel)
                Padding(
                  padding: const EdgeInsets.all(NexSpacing.sm),
                  child: !style.usesModel
                      ? _Note(
                          text: l10n.briefOffline,
                          icon: Icons.wifi_off_outlined,
                        )
                      : _Note(
                          text: l10n.briefNeedsAi,
                          icon: Icons.info_outline,
                          warn: true,
                        ),
                ),
              if (style == NexBriefStyle.custom)
                NexSettingsField(
                  icon: Icons.format_quote_outlined,
                  label: l10n.briefInstructionLabel,
                  child: NexTextField(
                    controller: _instruction,
                    onChanged: _saveInstruction,
                    maxLength: NexPreferences.briefInstructionMaxLength,
                    maxLines: 3,
                    minLines: 1,
                    textInputAction: TextInputAction.newline,
                    decoration: InputDecoration(
                      hintText: l10n.briefInstructionHint,
                    ),
                  ),
                ),
              NexSettingsField(
                icon: Icons.notes_outlined,
                label: l10n.briefLengthLabel,
                note: switch (prefs.briefLength) {
                  NexBriefLength.short => l10n.briefLengthShortAbout,
                  NexBriefLength.medium => l10n.briefLengthMediumAbout,
                  NexBriefLength.long => l10n.briefLengthLongAbout,
                },
                child: NexSettingsChoices<NexBriefLength>(
                  selected: prefs.briefLength,
                  onSelected: (value) => unawaited(prefs.setBriefLength(value)),
                  options: [
                    NexSettingOption(
                      NexBriefLength.short,
                      l10n.assistantLengthBrief,
                    ),
                    NexSettingOption(
                      NexBriefLength.medium,
                      l10n.assistantLengthStandard,
                    ),
                    NexSettingOption(
                      NexBriefLength.long,
                      l10n.assistantLengthFull,
                    ),
                  ],
                ),
              ),
              if (nexModulesOn(prefs).any((module) => module.id == 'habits'))
                NexSwitchTile(
                  key: const ValueKey('brief-use-habits'),
                  secondary: const Icon(Icons.event_repeat_outlined),
                  title: Text(l10n.briefHabitsTitle),
                  subtitle: Text(l10n.briefHabitsSubtitle),
                  value: prefs.briefUseHabits,
                  onChanged: (on) => unawaited(prefs.setBriefUseHabits(on)),
                ),
              // Only where a model writes something: the plain report asks
              // for no tokens at all.
              if (style.usesModel)
                NexSwitchTile(
                  key: const ValueKey('brief-unlimited-tokens'),
                  secondary: const Icon(Icons.all_inclusive),
                  title: Text(l10n.briefUnlimitedTitle),
                  subtitle: Text(l10n.briefUnlimitedSubtitle),
                  value: prefs.aiSummaryUnlimited,
                  onChanged: (on) => unawaited(_setUnlimited(on)),
                ),
              // The language, here rather than in a row of its own three
              // sections up. It is the most visible thing about a brief and
              // that was the last place anybody looked for it — but it is not
              // the brief's own setting, which is what the note says.
              NexSettingsField(
                icon: Icons.g_translate_outlined,
                label: l10n.aiOutputLanguage,
                note: l10n.briefLanguageShared,
                child: NexSettingsChoices<AiOutputLanguage>(
                  selected: prefs.aiOutputLanguage,
                  onSelected: (value) =>
                      unawaited(prefs.setAiOutputLanguage(value)),
                  options: [
                    NexSettingOption(
                      AiOutputLanguage.auto,
                      l10n.aiOutputLanguageAuto,
                    ),
                    NexSettingOption(
                      AiOutputLanguage.english,
                      l10n.aiOutputLanguageEnglish,
                    ),
                    NexSettingOption(
                      AiOutputLanguage.persian,
                      l10n.aiOutputLanguagePersian,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }

  /// Turning the ceiling off costs money on every refresh, so it is asked
  /// for twice: the switch, and a sentence saying what it means. Turning it
  /// back on needs no confirmation.
  Future<void> _setUnlimited(bool on) async {
    final prefs = widget.preferences;
    if (!on) {
      await prefs.setAiSummaryUnlimited(false);
      return;
    }
    final l10n = AppLocalizations.of(context);
    final confirmed = await nexShowDialog<bool>(
      context: context,
      builder: (context) => NexAlertDialog(
        icon: const Icon(Icons.warning_amber_rounded),
        title: Text(l10n.briefUnlimitedDialogTitle),
        content: Text(l10n.briefUnlimitedDialogBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.briefUnlimitedDialogConfirm),
          ),
        ],
      ),
    );
    if (confirmed == true) await prefs.setAiSummaryUnlimited(true);
  }

  List<_StyleEntry> _styles(AppLocalizations l10n) => [
    _StyleEntry(
      value: NexBriefStyle.assistant,
      icon: Icons.smart_toy_outlined,
      label: l10n.briefStyleAssistant,
      about: l10n.briefStyleAssistantAbout,
    ),
    _StyleEntry(
      value: NexBriefStyle.blended,
      icon: Icons.auto_awesome_outlined,
      label: l10n.briefStyleBlended,
      about: l10n.briefStyleBlendedAbout,
    ),
    _StyleEntry(
      value: NexBriefStyle.report,
      icon: Icons.checklist_outlined,
      label: l10n.briefStyleReport,
      about: l10n.briefStyleReportAbout,
    ),
    _StyleEntry(
      value: NexBriefStyle.planner,
      icon: Icons.flag_outlined,
      label: l10n.briefStylePlanner,
      about: l10n.briefStylePlannerAbout,
    ),
    _StyleEntry(
      value: NexBriefStyle.custom,
      icon: Icons.tune,
      label: l10n.briefStyleCustom,
      about: l10n.briefStyleCustomAbout,
    ),
  ];
}

class _StyleEntry {
  const _StyleEntry({
    required this.value,
    required this.icon,
    required this.label,
    required this.about,
  });

  final NexBriefStyle value;
  final IconData icon;
  final String label;
  final String about;
}

class _Note extends StatelessWidget {
  const _Note({required this.text, required this.icon, this.warn = false});

  final String text;
  final IconData icon;
  final bool warn;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colour = warn
        ? theme.colorScheme.error
        : theme.colorScheme.onSurfaceVariant;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: NexSpacing.sm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 16, color: colour),
          const SizedBox(width: NexSpacing.sm),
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
