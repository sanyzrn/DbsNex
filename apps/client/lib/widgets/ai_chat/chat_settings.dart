part of '../ai_chat_sheet.dart';

/// Applying validated preference updates (with Undo capture) and rendering
/// setting names and values in the reader's language.
extension _ChatSettings on _AiChatSheetState {
  Future<void> _applySetting(
    AssistantAction action,
    List<Future<bool> Function()> undoSteps,
    AppLocalizations l10n,
  ) async {
    final p = widget.preferences;
    final value = action.settingValue;
    var applied = false;
    void recordUndo<T>({
      required T prior,
      required T expected,
      required T Function() read,
      required Future<void> Function() revert,
    }) {
      if (prior == expected) return;
      undoSteps.add(() async {
        if (read() != expected) return false;
        await revert();
        return true;
      });
    }

    switch (action.settingKey) {
      case 'theme':
        final prior = p.appearanceMode;
        final mode = switch (value) {
          'light' => NexAppearanceMode.light,
          'dark' => NexAppearanceMode.dark,
          'night' => NexAppearanceMode.night,
          'system' => NexAppearanceMode.system,
          _ => null,
        };
        if (mode != null) {
          await p.setAppearanceMode(mode);
          recordUndo(
            prior: prior,
            expected: mode,
            read: () => p.appearanceMode,
            revert: () => p.setAppearanceMode(prior),
          );
          applied = true;
        }
      case 'language':
        if (value == 'en' || value == 'fa' || value == 'system') {
          final prior = p.locale?.languageCode ?? 'system';
          await p.setLocale(value!);
          recordUndo(
            prior: prior,
            expected: value,
            read: () => p.locale?.languageCode ?? 'system',
            revert: () => p.setLocale(prior),
          );
          applied = true;
        }
      case 'ai_language':
        final prior = p.aiOutputLanguage;
        final language = switch (value) {
          'en' => AiOutputLanguage.english,
          'fa' => AiOutputLanguage.persian,
          'auto' => AiOutputLanguage.auto,
          _ => null,
        };
        if (language != null) {
          await p.setAiOutputLanguage(language);
          recordUndo(
            prior: prior,
            expected: language,
            read: () => p.aiOutputLanguage,
            revert: () => p.setAiOutputLanguage(prior),
          );
          applied = true;
        }
      case 'text_size':
        final prior = p.uiScale;
        final scale = switch (value) {
          'small' => 0.9,
          'default' || 'normal' || 'medium' => 1.0,
          'large' => 1.15,
          'larger' || 'largest' => 1.3,
          _ => null,
        };
        if (scale != null) {
          await p.setUiScale(scale);
          recordUndo(
            prior: prior,
            expected: scale,
            read: () => p.uiScale,
            revert: () => p.setUiScale(prior),
          );
          applied = true;
        }
      case 'palette':
        if (nexThemePresetsAvailable &&
            nexThemePresets.any((preset) => preset.id == value)) {
          final prior = p.themePreset;
          await p.setThemePreset(value!);
          recordUndo(
            prior: prior,
            expected: value,
            read: () => p.themePreset,
            revert: () => p.setThemePreset(prior),
          );
          applied = true;
        }
      case 'accent':
        final prior = p.accentSeed;
        if (value == 'default') {
          await p.setAccentSeed(null);
          recordUndo(
            prior: prior,
            expected: null,
            read: () => p.accentSeed,
            revert: () => p.setAccentSeed(prior),
          );
          applied = true;
        } else if (value != null &&
            _AiChatSheetState._hexSeed.hasMatch(value)) {
          final next = value.toUpperCase();
          await p.setAccentSeed(next);
          recordUndo(
            prior: prior,
            expected: next,
            read: () => p.accentSeed,
            revert: () => p.setAccentSeed(prior),
          );
          applied = true;
        }
      case 'haptics':
        if (_AiChatSheetState._onOff(value) case final on?) {
          final prior = p.haptics;
          await p.setHaptics(on);
          recordUndo(
            prior: prior,
            expected: on,
            read: () => p.haptics,
            revert: () => p.setHaptics(prior),
          );
          applied = true;
        }
      case 'solar_calendar':
        if (_AiChatSheetState._onOff(value) case final on?) {
          final prior = p.solarCalendar;
          await p.setSolarCalendar(on);
          recordUndo(
            prior: prior,
            expected: on,
            read: () => p.solarCalendar,
            revert: () => p.setSolarCalendar(prior),
          );
          applied = true;
        }
      case 'secondary_calendar':
        if (_AiChatSheetState._onOff(value) case final on?) {
          final prior = p.showSecondaryCalendar;
          await p.setSecondaryCalendar(on);
          recordUndo(
            prior: prior,
            expected: on,
            read: () => p.showSecondaryCalendar,
            revert: () => p.setSecondaryCalendar(prior),
          );
          applied = true;
        }
      case 'show_greeting':
        if (_AiChatSheetState._onOff(value) case final on?) {
          final prior = p.showGreeting;
          await p.setShowGreeting(on);
          recordUndo(
            prior: prior,
            expected: on,
            read: () => p.showGreeting,
            revert: () => p.setShowGreeting(prior),
          );
          applied = true;
        }
      case 'show_digest':
        if (_AiChatSheetState._onOff(value) case final on?) {
          final prior = p.showDaySummary;
          await p.setShowDaySummary(on);
          recordUndo(
            prior: prior,
            expected: on,
            read: () => p.showDaySummary,
            revert: () => p.setShowDaySummary(prior),
          );
          applied = true;
        }
      case 'show_search':
        if (_AiChatSheetState._onOff(value) case final on?) {
          final prior = p.showSearchField;
          await p.setShowSearchField(on);
          recordUndo(
            prior: prior,
            expected: on,
            read: () => p.showSearchField,
            revert: () => p.setShowSearchField(prior),
          );
          applied = true;
        }
      case 'show_tags':
        if (_AiChatSheetState._onOff(value) case final on?) {
          final prior = p.showTagRow;
          await p.setShowTagRow(on);
          recordUndo(
            prior: prior,
            expected: on,
            read: () => p.showTagRow,
            revert: () => p.setShowTagRow(prior),
          );
          applied = true;
        }
      case 'show_tool_dates':
        if (_AiChatSheetState._onOff(value) case final on?) {
          final prior = p.showToolDates;
          await p.setShowToolDates(on);
          recordUndo(
            prior: prior,
            expected: on,
            read: () => p.showToolDates,
            revert: () => p.setShowToolDates(prior),
          );
          applied = true;
        }
      case 'show_tips':
        if (_AiChatSheetState._onOff(value) case final on?) {
          final prior = p.showTips;
          await p.setShowTips(on);
          recordUndo(
            prior: prior,
            expected: on,
            read: () => p.showTips,
            revert: () => p.setShowTips(prior),
          );
          applied = true;
        }
      case 'timeline_grid':
        if (_AiChatSheetState._onOff(value) case final on?) {
          final prior = p.timelineGrid;
          await p.setTimelineGrid(on);
          recordUndo(
            prior: prior,
            expected: on,
            read: () => p.timelineGrid,
            revert: () => p.setTimelineGrid(prior),
          );
          applied = true;
        }
      case 'timeline_arrange':
        final arrange = switch (value) {
          'time' => NexTimelineArrangement.time,
          'type' => NexTimelineArrangement.type,
          'tag' => NexTimelineArrangement.tag,
          _ => null,
        };
        if (arrange != null) {
          final prior = p.timelineArrangement;
          await p.setTimelineArrangement(arrange);
          recordUndo(
            prior: prior,
            expected: arrange,
            read: () => p.timelineArrangement,
            revert: () => p.setTimelineArrangement(prior),
          );
          applied = true;
        }
      case 'card_density':
        final density = switch (value) {
          'compact' => NexCardDensity.compact,
          'standard' => NexCardDensity.standard,
          'readable' => NexCardDensity.readable,
          _ => null,
        };
        if (density != null) {
          final prior = p.cardDensity;
          await p.setCardDensity(density);
          recordUndo(
            prior: prior,
            expected: density,
            read: () => p.cardDensity,
            revert: () => p.setCardDensity(prior),
          );
          applied = true;
        }
      case 'daily_nudge':
        if (_AiChatSheetState._onOff(value) case final on?) {
          final prior = p.dailyNudge;
          await p.setDailyNudge(on);
          recordUndo(
            prior: prior,
            expected: on,
            read: () => p.dailyNudge,
            revert: () => p.setDailyNudge(prior),
          );
          applied = true;
        }
      case 'daily_nudge_time':
        if (_AiChatSheetState._minutesOfDay(value) case final minutes?) {
          final prior = p.dailyNudgeMinutes;
          await p.setDailyNudgeMinutes(minutes);
          recordUndo(
            prior: prior,
            expected: minutes,
            read: () => p.dailyNudgeMinutes,
            revert: () => p.setDailyNudgeMinutes(prior),
          );
          applied = true;
        }
      case 'daily_nudge_memories':
        if (_AiChatSheetState._onOff(value) case final on?) {
          final prior = p.dailyNudgeMemories;
          await p.setDailyNudgeMemories(on);
          recordUndo(
            prior: prior,
            expected: on,
            read: () => p.dailyNudgeMemories,
            revert: () => p.setDailyNudgeMemories(prior),
          );
          applied = true;
        }
      case 'enter_submits_capture':
        if (_AiChatSheetState._onOff(value) case final on?) {
          final prior = p.enterSubmitsCapture;
          await p.setEnterSubmitsCapture(on);
          recordUndo(
            prior: prior,
            expected: on,
            read: () => p.enterSubmitsCapture,
            revert: () => p.setEnterSubmitsCapture(prior),
          );
          applied = true;
        }
      case 'edit_photo_before_capture':
        if (_AiChatSheetState._onOff(value) case final on?) {
          final prior = p.editPhotoBeforeCapture;
          await p.setEditPhotoBeforeCapture(on);
          recordUndo(
            prior: prior,
            expected: on,
            read: () => p.editPhotoBeforeCapture,
            revert: () => p.setEditPhotoBeforeCapture(prior),
          );
          applied = true;
        }
      case 'thread_suggestions':
        if (_AiChatSheetState._onOff(value) case final on?) {
          final prior = p.threadSuggestions;
          await p.setThreadSuggestions(on);
          recordUndo(
            prior: prior,
            expected: on,
            read: () => p.threadSuggestions,
            revert: () => p.setThreadSuggestions(prior),
          );
          applied = true;
        }
      case 'brief_style':
        final style = switch (value) {
          'assistant' => NexBriefStyle.assistant,
          'blended' => NexBriefStyle.blended,
          'report' => NexBriefStyle.report,
          'planner' => NexBriefStyle.planner,
          _ => null,
        };
        if (style != null) {
          final prior = p.briefStyle;
          await p.setBriefStyle(style);
          recordUndo(
            prior: prior,
            expected: style,
            read: () => p.briefStyle,
            revert: () => p.setBriefStyle(prior),
          );
          applied = true;
        }
      case 'brief_length':
        final length = switch (value) {
          'short' => NexBriefLength.short,
          'medium' => NexBriefLength.medium,
          'long' => NexBriefLength.long,
          _ => null,
        };
        if (length != null) {
          final prior = p.briefLength;
          await p.setBriefLength(length);
          recordUndo(
            prior: prior,
            expected: length,
            read: () => p.briefLength,
            revert: () => p.setBriefLength(prior),
          );
          applied = true;
        }
      case 'response_style':
        final style = switch (value) {
          'natural' => AiResponseStyle.natural,
          'friendly' => AiResponseStyle.friendly,
          'formal' => AiResponseStyle.formal,
          'serious' => AiResponseStyle.serious,
          'romantic' => AiResponseStyle.romantic,
          _ => null,
        };
        if (style != null) {
          final prior = p.aiResponseStyle;
          await p.setAiResponseStyle(style);
          recordUndo(
            prior: prior,
            expected: style,
            read: () => p.aiResponseStyle,
            revert: () => p.setAiResponseStyle(prior),
          );
          applied = true;
        }
      case 'answer_length':
        final length = switch (value) {
          'brief' => AiAnswerLength.brief,
          'standard' => AiAnswerLength.standard,
          'full' => AiAnswerLength.full,
          _ => null,
        };
        if (length != null) {
          final prior = p.aiAnswerLength;
          await p.setAiAnswerLength(length);
          recordUndo(
            prior: prior,
            expected: length,
            read: () => p.aiAnswerLength,
            revert: () => p.setAiAnswerLength(prior),
          );
          applied = true;
        }
      case 'creativity':
        final creativity = switch (value) {
          'precise' => AiCreativity.precise,
          'balanced' => AiCreativity.balanced,
          'inventive' => AiCreativity.inventive,
          _ => null,
        };
        if (creativity != null) {
          final prior = p.aiCreativity;
          await p.setAiCreativity(creativity);
          recordUndo(
            prior: prior,
            expected: creativity,
            read: () => p.aiCreativity,
            revert: () => p.setAiCreativity(prior),
          );
          applied = true;
        }
      case 'notes_only':
        if (_AiChatSheetState._onOff(value) case final on?) {
          final prior = p.aiNotesOnly;
          await p.setAiNotesOnly(on);
          recordUndo(
            prior: prior,
            expected: on,
            read: () => p.aiNotesOnly,
            revert: () => p.setAiNotesOnly(prior),
          );
          applied = true;
        }
    }
    if (!applied) throw _Refused(l10n.assistantSettingValueRefused);
  }
}

String _assistantSettingName(AppLocalizations l10n, String? key) =>
    switch (key) {
      'theme' => l10n.theme,
      'language' => l10n.language,
      'ai_language' => l10n.aiOutputLanguage,
      'text_size' => l10n.uiScale,
      'palette' => l10n.assistantSettingPalette,
      'accent' => l10n.accentColorSetting,
      'haptics' => l10n.haptics,
      'solar_calendar' => l10n.assistantSettingSolarCalendar,
      'secondary_calendar' => l10n.assistantSettingSecondaryCalendar,
      'show_greeting' => l10n.layoutGreeting,
      'show_digest' => l10n.layoutDaySummary,
      'show_search' => l10n.layoutSearchField,
      'show_tags' => l10n.layoutTagRow,
      'show_tool_dates' => l10n.assistantSettingShowToolDates,
      'show_tips' => l10n.assistantSettingShowTips,
      'timeline_grid' => l10n.assistantSettingTimelineGrid,
      'timeline_arrange' => l10n.assistantSettingTimelineArrange,
      'card_density' => l10n.assistantSettingCardDensity,
      'daily_nudge' => l10n.nudgeTitle,
      'daily_nudge_time' => l10n.nudgeTime,
      'daily_nudge_memories' => l10n.assistantSettingDailyNudgeMemories,
      'enter_submits_capture' => l10n.assistantSettingEnterSubmitsCapture,
      'edit_photo_before_capture' =>
        l10n.assistantSettingEditPhotoBeforeCapture,
      'thread_suggestions' => l10n.assistantSettingThreadSuggestions,
      'brief_style' => l10n.assistantSettingBriefStyle,
      'brief_length' => l10n.assistantSettingBriefLength,
      'response_style' => l10n.assistantSettingResponseStyle,
      'answer_length' => l10n.assistantSettingAnswerLength,
      'creativity' => l10n.assistantSettingCreativity,
      'notes_only' => l10n.assistantSettingNotesOnly,
      _ => key ?? '',
    };

String _assistantSettingValue(
  AppLocalizations l10n,
  String? key,
  String? value, {
  required bool persian,
}) {
  final v = value ?? '';
  switch (v) {
    case 'on' || 'true' || 'yes':
      return l10n.assistantValueOn;
    case 'off' || 'false' || 'no':
      return l10n.assistantValueOff;
  }
  return switch ((key, v)) {
    ('theme', 'light') => l10n.themeLight,
    ('theme', 'dark') => l10n.themeDark,
    ('theme', 'night') => l10n.themeNight,
    ('theme', 'system') => l10n.themeSystem,
    ('language' || 'ai_language', 'en') => l10n.aiOutputLanguageEnglish,
    ('language' || 'ai_language', 'fa') => l10n.aiOutputLanguagePersian,
    ('language', 'system') => l10n.languageSystem,
    ('ai_language', 'auto') => l10n.aiOutputLanguageAuto,
    ('text_size', 'small') => l10n.uiScaleSmall,
    ('text_size', 'default' || 'normal' || 'medium') => l10n.uiScaleDefault,
    ('text_size', 'large') => l10n.uiScaleLarge,
    ('text_size', 'larger' || 'largest') => l10n.uiScaleLarger,
    ('timeline_arrange', 'time') => l10n.assistantSettingArrangeTime,
    ('timeline_arrange', 'type') => l10n.assistantSettingArrangeType,
    ('timeline_arrange', 'tag') => l10n.assistantSettingArrangeTag,
    ('card_density', 'compact') => l10n.assistantSettingDensityCompact,
    ('card_density', 'standard') => l10n.assistantSettingDensityStandard,
    ('card_density', 'readable') => l10n.assistantSettingDensityReadable,
    ('brief_style', 'assistant') => l10n.assistantSettingBriefAssistant,
    ('brief_style', 'blended') => l10n.assistantSettingBriefBlended,
    ('brief_style', 'report') => l10n.assistantSettingBriefReport,
    ('brief_style', 'planner') => l10n.assistantSettingBriefPlanner,
    ('brief_length', 'short') => l10n.assistantSettingBriefShort,
    ('brief_length', 'medium') => l10n.assistantSettingBriefMedium,
    ('brief_length', 'long') => l10n.assistantSettingBriefLong,
    ('response_style', 'natural') => l10n.assistantStyleNatural,
    ('response_style', 'friendly') => l10n.assistantStyleFriendly,
    ('response_style', 'formal') => l10n.assistantStyleFormal,
    ('response_style', 'serious') => l10n.assistantStyleSerious,
    ('response_style', 'romantic') => l10n.assistantStyleRomantic,
    ('answer_length', 'brief') => l10n.assistantLengthBrief,
    ('answer_length', 'standard') => l10n.assistantLengthStandard,
    ('answer_length', 'full') => l10n.assistantLengthFull,
    ('creativity', 'precise') => l10n.assistantCreativityPrecise,
    ('creativity', 'balanced') => l10n.assistantCreativityBalanced,
    ('creativity', 'inventive') => l10n.assistantCreativityInventive,
    ('accent', 'default') => l10n.defaultColor,
    ('palette', _) =>
      [
            for (final preset in nexThemePresets)
              if (preset.id == v) persian ? preset.fa : preset.en,
          ].firstOrNull ??
          v,
    ('daily_nudge_time', _) => nexDigits(v, persian: persian),
    _ => v,
  };
}
