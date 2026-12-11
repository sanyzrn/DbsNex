import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' show BoxWidthStyle;

import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:nex_core/nex_core.dart'
    show
        nexDigits,
        nexPersianDate,
        nexPersianMonthNames,
        nexPersianMonthNamesLatin;
import 'package:nex_ui/nex_ui.dart';

import '../app_version.dart';
import '../l10n/app_localizations.dart';
import '../widgets/ai_capability_status.dart';
import '../widgets/capture_flick.dart';
import '../widgets/choice_cards.dart';
import '../widgets/nex_dialog.dart';
import '../widgets/nex_banner.dart';
import '../widgets/attachment_picker.dart';
import '../widgets/nex_time_picker.dart';
import '../widgets/swipe_actions.dart';
import '../widgets/tag_color_picker.dart';

import 'package:nex_ai/cloud.dart';

import '../platform/daily_nudge.dart';
import '../platform/install_source.dart';
import '../platform/nex_preferences.dart';
import '../platform/notification_settings.dart';
import '../platform/nex_services.dart';
import '../platform/text_sync_pairing.dart';
import '../platform/profile_photo.dart';
import '../platform/reminders.dart';
import '../platform/timeline_shelves.dart';
import '../platform/update_service.dart';
import '../platform/os_capture_bridge.dart' show QuickCaptureNotification;
import 'about_screen.dart';
import '../widgets/feature_label.dart';
import '../widgets/keyboard_dismisser.dart';
import '../widgets/nex_shelf.dart';
import '../platform/app_icon.dart';
import '../platform/hold_menu.dart';
import '../platform/theme_presets.dart';
import 'backup_screen.dart';
import 'text_sync_screen.dart';
import 'guide_screen.dart';
import 'assistant_screen.dart';
import 'brief_screen.dart';
import 'memory_screen.dart';
import 'disclosures_screen.dart';
import 'metrics_screen.dart';
import 'modules_screen.dart';
import 'intelligence_screen.dart';
import 'profile_screen.dart';
import 'profile/profile_header.dart';
import 'security_screen.dart';
import 'widget_settings_screen.dart';
import 'update_sheet.dart';
import '../widgets/timeline_view_choice.dart';

part 'settings/settings_search.dart';
part 'settings/settings_rows.dart';
part 'settings/settings_profile.dart';
part 'settings/settings_gestures.dart';
part 'settings/settings_appearance.dart';
part 'settings/settings_palettes.dart';
part 'settings/settings_language.dart';
part 'settings/settings_intelligence.dart';
part 'settings/settings_matching.dart';

/// Settings: profile and AI first, then grouped links to existing settings.
class SettingsSheet extends StatelessWidget {
  const SettingsSheet({
    super.key,
    required this.services,
    required this.preferences,
    this.updates,
  });

  final NexServices services;
  final NexPreferences preferences;

  /// Null in tests that do not care about updates.
  final UpdateService? updates;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    // A page, like Tools, Recurring and the library: Settings is somewhere
    // a person goes and stays a while — into a category and back out of it —
    // and a sheet that a stray pull at its top could close was the wrong
    // container for that.
    return Scaffold(
      appBar: NexAppBar(title: Text(l10n.settings)),
      body: _SettingsSearch(
        builder: (context, query, field) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              // Every picker writes through `preferences`, which notifies —
              // without this the row that opened one would still show the old
              // value when the picker closed, since this page is stateless
              // and nothing else rebuilds it.
              child: ListenableBuilder(
                listenable: Listenable.merge([preferences, ?updates]),
                builder: (context, _) => ListView(
                  key: ValueKey(
                    query.isEmpty ? 'settings-home' : 'settings-results',
                  ),
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: EdgeInsets.fromLTRB(
                    NexSpacing.md,
                    NexSpacing.sm,
                    NexSpacing.md,
                    NexSpacing.sm,
                  ),
                  children: query.isEmpty
                      ? _home(context, l10n)
                      : _matching(context, l10n, query),
                ),
              ),
            ),
            SafeArea(
              top: false,
              minimum: EdgeInsets.only(
                // A pinned control must also clear the route's gesture shield.
                bottom: math.max(
                  0.0,
                  nexBottomGestureStrip(context) -
                      MediaQuery.viewInsetsOf(context).bottom,
                ),
              ),
              child: field,
            ),
          ],
        ),
      ),
    );
  }

  /// Opens a category. One that holds a single screen opens that screen
  /// directly: a page whose only content is a link to another page is a
  /// tap that shows nothing.
  void _open(BuildContext context, _Section section) {
    if (section.children case [_Row(:final onTap?)]) {
      onTap();
      return;
    }
    unawaited(
      Navigator.push(
        context,
        NexPageRoute<void>(
          builder: (_) => _SettingsCategoryScreen(sheet: this, id: section.id),
        ),
      ),
    );
  }

  /// Turns the daily notification on or off.
  ///
  /// The permission request comes with the switch rather than at launch: this
  /// is the first thing in Nex that asks to notify without being told to by a
  /// specific note, so it is the first honest place to ask. Turning it off
  /// asks nothing and cancels what was scheduled.
  ///
  /// Both refusals are answered rather than ignored. A switch left sitting on
  /// after the phone said no is the app claiming something it has no way to
  /// do — and a daily notification that never arrives has nothing else to
  /// give the reader a clue, unlike a note reminder, which at least still
  /// shows its time on the card.
  Future<void> _setNudge(BuildContext context, bool value) async {
    // Only where there is a notification backend to refuse. On a desktop
    // build `requestPermission` answers false because there is nothing to
    // ask, and reading that as "the user said no" would make the switch
    // impossible to turn on for a reason that has nothing to do with them.
    if (value && NexReminders.supported) {
      final allowed = await services.reminders.requestPermission();
      if (!context.mounted) return;
      if (!allowed) {
        final failure = services.reminders.lastError;
        nexShowBanner(
          context,
          message: failure == null
              ? AppLocalizations.of(context).remindDenied
              : '${AppLocalizations.of(context).nudgeNotScheduled} ($failure)',
          kind: NexBannerKind.failed,
        );
        return;
      }
    }
    await preferences.setDailyNudge(value);
    if (!context.mounted) return;
    final failure = await DailyNudge.apply(services: services);
    if (!context.mounted || failure == null || !value) return;
    nexShowBanner(
      context,
      message: AppLocalizations.of(context).nudgeNotScheduled,
      kind: NexBannerKind.failed,
    );
  }

  Future<void> _pickNudgeTime(BuildContext context) async {
    final minutes = preferences.dailyNudgeMinutes;
    final picked = await nexPickTime(
      context,
      initial: TimeOfDay(hour: minutes ~/ 60, minute: minutes % 60),
    );
    if (picked == null) return;
    await preferences.setDailyNudgeMinutes(picked.hour * 60 + picked.minute);
    if (!context.mounted) return;
    await DailyNudge.apply(services: services);
  }

  List<_Section> _groups(BuildContext context, AppLocalizations l10n) => [
    // Recurring items used to have a section here, because Settings was the
    // only place they could be reached from. They have a button in the bar
    // along the bottom of the timeline now, which is where they belong: a
    // list of somebody's bills and medication is their data, not a
    // preference about how the app behaves.
    _Section(
      id: 'appearance',
      icon: Icons.palette_outlined,
      title: l10n.appearance,
      summary: nexThemePresetLabel(context, preferences.effectiveThemePreset),
      children: [
        _Row(
          icon: Icons.palette_outlined,
          title: l10n.theme,
          keywords:
              '${nexLiquidGlassAvailable ? '${l10n.liquidGlass} ${l10n.liquidGlassSubtitle} ' : ''}dark light mode accent colour color palette text size font card size density compact app icon تم تیره روشن رنگ تأکیدی پالت اندازه متن اندازه کارت فشرده آیکون',
          value: nexThemePresetLabel(context, preferences.effectiveThemePreset),
          onTap: () => Navigator.push(
            context,
            NexPageRoute<void>(
              builder: (_) => _ThemeScreen(preferences: preferences),
            ),
          ),
        ),
      ],
    ),
    _Section(
      id: 'language',
      icon: Icons.translate,
      title: l10n.settingsLanguageAndCalendar,
      summary:
          '${switch (preferences.locale?.languageCode) {
            'en' => 'English',
            'fa' => 'فارسی',
            _ => l10n.languageSystem,
          }} · ${preferences.solarCalendar ? l10n.calendarPersian : l10n.calendarGregorian}',
      children: [
        _Searchable(
          text: '${l10n.language} ${l10n.languageSystem} English فارسی',
          child: _InlineChoice<String>(
            icon: Icons.translate,
            title: l10n.language,
            selected: preferences.locale?.languageCode ?? 'system',
            onSelected: preferences.setLocale,
            choices: [
              NexChoice(
                value: 'system',
                label: l10n.languageSystem,
                preview: const _ScriptBadge(icon: Icons.phone_iphone_outlined),
              ),
              // Each language in its own script, with the way it reads:
              // recognising your own alphabet does not require reading the
              // language the app is currently in.
              const NexChoice(
                value: 'en',
                label: 'English',
                preview: _ScriptBadge(sample: 'Aa', rtl: false),
              ),
              const NexChoice(
                value: 'fa',
                label: 'فارسی',
                preview: _ScriptBadge(sample: 'فا', rtl: true),
              ),
            ],
          ),
        ),
        _Searchable(
          text:
              '${l10n.calendar} ${l10n.calendarGregorian} ${l10n.calendarPersian}',
          child: _InlineChoice<bool>(
            icon: Icons.calendar_month_outlined,
            title: l10n.calendar,
            selected: preferences.solarCalendar,
            onSelected: preferences.setSolarCalendar,
            choices: [
              NexChoice(
                value: false,
                label: l10n.calendarGregorian,
                preview: const _CalendarLeaf(solar: false),
              ),
              NexChoice(
                value: true,
                label: l10n.calendarPersian,
                preview: const _CalendarLeaf(solar: true),
              ),
            ],
          ),
        ),
        _Searchable(
          text: '${l10n.languagePreviewTitle} preview پیش‌نمایش',
          child: _LanguagePreview(solar: preferences.solarCalendar),
        ),
        // The language the assistant, the smart summary and transcriptions
        // answer in. It also sits in the Smart summary's own page; here is
        // where somebody looking for "language" actually looks.
        _Searchable(
          text:
              '${l10n.aiOutputLanguage} AI answer language زبان پاسخ هوش مصنوعی',
          child: _InlineChoice<AiOutputLanguage>(
            icon: Icons.g_translate_outlined,
            title: l10n.aiOutputLanguage,
            selected: preferences.aiOutputLanguage,
            onSelected: (value) =>
                unawaited(preferences.setAiOutputLanguage(value)),
            choices: [
              NexChoice(
                value: AiOutputLanguage.auto,
                label: l10n.aiOutputLanguageAuto,
                preview: const _ScriptBadge(icon: Icons.auto_awesome),
              ),
              NexChoice(
                value: AiOutputLanguage.english,
                label: l10n.aiOutputLanguageEnglish,
                preview: const _ScriptBadge(sample: 'Aa'),
              ),
              NexChoice(
                value: AiOutputLanguage.persian,
                label: l10n.aiOutputLanguagePersian,
                preview: const _ScriptBadge(sample: 'فا'),
              ),
            ],
          ),
        ),
      ],
    ),
    _Section(
      id: 'capture',
      icon: Icons.edit_note_outlined,
      title: l10n.capture,
      children: [
        _SwitchRow(
          icon: Icons.keyboard_return,
          title: l10n.enterSubmitsCapture,
          subtitle: l10n.enterSubmitsCaptureSubtitle,
          value: preferences.enterSubmitsCapture,
          onChanged: preferences.setEnterSubmitsCapture,
        ),
        _SwitchRow(
          icon: Icons.photo_size_select_large_outlined,
          title: l10n.editPhotoBeforeCapture,
          subtitle: l10n.editPhotoBeforeCaptureSubtitle,
          value: preferences.editPhotoBeforeCapture,
          onChanged: preferences.setEditPhotoBeforeCapture,
        ),
        _SwitchRow(
          icon: Icons.vibration,
          title: l10n.haptics,
          value: preferences.haptics,
          onChanged: preferences.setHaptics,
        ),
        _SwitchRow(
          icon: Icons.timeline_outlined,
          title: l10n.threadSuggestions,
          subtitle: l10n.threadSuggestionsSubtitle,
          value: preferences.threadSuggestions,
          onChanged: preferences.setThreadSuggestions,
        ),
        // The Quick Settings tile needs no switch — it is added from the
        // shade's own edit screen — but a notification that stays in the
        // shade is something to opt into.
        if (defaultTargetPlatform == TargetPlatform.android)
          _SwitchRow(
            icon: Icons.notifications_none_outlined,
            title: nexLabel(
              context,
              'Capture from notifications',
              'ثبت از کشوی اعلان‌ها',
            ),
            subtitle: nexLabel(
              context,
              'A silent row with Note, Voice and Photo. The Quick Settings '
                  'tile "Nex capture" can be added from the shade.',
              'یک ردیف بی‌صدا با یادداشت، صدا و عکس. کاشی «ثبت در Nex» را '
                  'هم می‌توانید در تنظیمات سریع اضافه کنید.',
            ),
            value: preferences.quickCaptureNotification,
            onChanged: (value) => unawaited(() async {
              if (value) await services.reminders.requestPermission();
              await preferences.setQuickCaptureNotification(value);
              await QuickCaptureNotification.setEnabled(value);
            }()),
          ),
      ],
    ),
    _Section(
      id: 'gestures',
      icon: Icons.swipe_outlined,
      title: l10n.settingsGesturesAndMenus,
      summary:
          '${nexSwipeActionLabel(l10n, preferences.leadingAction)} · '
          '${nexSwipeActionLabel(l10n, preferences.trailingAction)}',
      children: [
        _Searchable(
          text:
              '${l10n.swipeActions} ${l10n.swipeLeading} ${l10n.swipeTrailing} '
              'swipe gesture edge کشیدن لبه',
          child: _SwipeMapping(preferences: preferences),
        ),
        _Searchable(
          text:
              '${l10n.captureFlickTitle} ${l10n.captureFlickLeft} '
              '${l10n.captureFlickRight} flick plus button shortcut '
              'میان‌بر دکمه کشیدن',
          child: _CaptureFlickChoices(preferences: preferences),
        ),
        _Searchable(
          text:
              '${nexLabel(context, 'Hold menu', 'منوی نگه‌داشتن')} '
              'long press hold menu actions نگه داشتن منو',
          child: _HoldMenuChoices(preferences: preferences),
        ),
      ],
    ),
    _Section(
      id: 'notifications',
      icon: Icons.notifications_outlined,
      title: l10n.settingsRemindersAndNotifications,
      summary: preferences.dailyNudge
          ? '${l10n.nudgeTitle} · ${TimeOfDay(hour: preferences.dailyNudgeMinutes ~/ 60, minute: preferences.dailyNudgeMinutes % 60).format(context)}'
          : null,
      children: [
        _SwitchRow(
          icon: Icons.notifications_active_outlined,
          title: l10n.nudgeTitle,
          subtitle: l10n.nudgeSubtitle,
          value: preferences.dailyNudge,
          onChanged: (next) => unawaited(_setNudge(context, next)),
        ),
        // Only once it is on. A time picker for a notification that is not
        // being sent is a control with nothing behind it, and the row it
        // would sit under already says what turning it on gets you.
        if (preferences.dailyNudge)
          _Row(
            icon: Icons.schedule_outlined,
            title: l10n.nudgeTime,
            value: TimeOfDay(
              hour: preferences.dailyNudgeMinutes ~/ 60,
              minute: preferences.dailyNudgeMinutes % 60,
            ).format(context),
            onTap: () => unawaited(_pickNudgeTime(context)),
          ),
        if (preferences.dailyNudge)
          _SwitchRow(
            icon: Icons.history_outlined,
            title: l10n.nudgeMemoriesTitle,
            subtitle: l10n.nudgeMemoriesSubtitle,
            value: preferences.dailyNudgeMemories,
            onChanged: (next) =>
                unawaited(preferences.setDailyNudgeMemories(next)),
          ),
        // Sound, vibration and importance live on the OS side of the line —
        // see [NexNotificationSettings] for why an in-app picker would only
        // pretend to work — so these two rows are doors to the right screen
        // rather than controls of their own.
        if (NexNotificationSettings.supported) ...[
          _Row(
            icon: Icons.music_note_outlined,
            title: l10n.notificationSoundReminders,
            value: l10n.notificationSoundSubtitle,
            onTap: () =>
                unawaited(_openChannel(context, NexReminders.remindersChannel)),
          ),
          if (preferences.dailyNudge)
            _Row(
              icon: Icons.music_note_outlined,
              title: l10n.notificationSoundDaily,
              value: l10n.notificationSoundSubtitle,
              onTap: () =>
                  unawaited(_openChannel(context, NexReminders.dailyChannel)),
            ),
        ],
      ],
    ),
    _Section(
      id: 'widgets',
      icon: Icons.widgets_outlined,
      title: l10n.widgetSettingsTitle,
      summary: _widgetFilterSummary(l10n, preferences),
      children: [
        _Row(
          icon: Icons.widgets_outlined,
          title: l10n.widgetSettingsTitle,
          keywords: 'home screen widget ویجت صفحه اصلی',
          value: _widgetFilterSummary(l10n, preferences),
          onTap: () => Navigator.push(
            context,
            NexPageRoute<void>(
              builder: (_) => WidgetSettingsScreen(
                preferences: preferences,
                services: services,
              ),
            ),
          ),
        ),
      ],
    ),
    _Section(
      id: 'intelligence',
      icon: Icons.auto_awesome_outlined,
      title: l10n.intelligence,
      summary: preferences.aiEnabled
          ? nexProviderName(l10n, preferences.aiProvider.provider)
          : l10n.intelligenceOff,
      header: _IntelligenceGlance(preferences: preferences),
      children: [
        _Row(
          icon: Icons.auto_awesome_outlined,
          title: l10n.intelligenceOpen,
          keywords: 'AI provider API key model offline transcription OCR هوش مصنوعی ارائه‌دهنده کلید مدل آفلاین رونویسی',
          value: preferences.aiEnabled
              ? nexProviderName(l10n, preferences.aiProvider.provider)
              : l10n.intelligenceOff,
          onTap: () => Navigator.push(
            context,
            NexPageRoute<void>(
              builder: (_) => IntelligenceScreen(
                services: services,
                preferences: preferences,
              ),
            ),
          ),
        ),
        // The AI language used to have a row of its own here. It is in the
        // Smart summary screen instead — it is the most visible thing
        // about a brief and this was the last place anyone looked for it.
        // Still one setting: the assistant answers in it and transcriptions
        // come back in it, which the line under the picker says.
        _Row(
          icon: Icons.chat_bubble_outline,
          title: l10n.assistant,
          enabled: preferences.aiEnabled,
          keywords: 'chat tone answer length stay in my notes دستیار گفتگو لحن',
          value: l10n.assistantSubtitle,
          onTap: () => Navigator.push(
            context,
            NexPageRoute<void>(
              builder: (_) => AssistantScreen(preferences: preferences),
            ),
          ),
        ),
        // Configure the provider and assistant before customizing the summary.
        _Row(
          icon: Icons.article_outlined,
          title: l10n.briefTitle,
          enabled: preferences.aiEnabled,
          keywords: 'smart summary brief tokens greeting خلاصه هوشمند توکن',
          value: !preferences.showDaySummary
              ? l10n.intelligenceOff
              : switch (preferences.briefStyle) {
                  NexBriefStyle.assistant => l10n.briefStyleAssistant,
                  NexBriefStyle.blended => l10n.briefStyleBlended,
                  NexBriefStyle.report => l10n.briefStyleReport,
                  NexBriefStyle.planner => l10n.briefStylePlanner,
                  NexBriefStyle.custom => l10n.briefStyleCustom,
                },
          onTap: () => Navigator.push(
            context,
            NexPageRoute<void>(
              builder: (_) => BriefScreen(preferences: preferences),
            ),
          ),
        ),
        _Row(
          key: const ValueKey('intelligence-memory-row'),
          icon: Icons.psychology_outlined,
          title: l10n.memoryTitle,
          keywords: 'memory introduction about me حافظه معرفی کوتاه',
          value: l10n.memorySubtitle,
          enabled: preferences.aiEnabled,
          onTap: () => Navigator.push(
            context,
            NexPageRoute<void>(
              builder: (_) => MemoryScreen(preferences: preferences),
            ),
          ),
        ),
      ],
    ),
    _Section(
      id: 'security',
      icon: Icons.shield_outlined,
      title: l10n.settingsSecurityAndPrivacy,
      summary: preferences.appLockEnabled
          ? preferences.appLockBiometricOnly
                ? l10n.securityBiometric
                : l10n.securityDevicePasscode
          : l10n.securityOff,
      children: [
        _Row(
          icon: Icons.shield_outlined,
          title: l10n.securityAppLock,
          keywords:
              'lock app lock fingerprint biometric screen lock قفل اثر انگشت',
          value: preferences.appLockEnabled
              ? preferences.appLockBiometricOnly
                    ? l10n.securityBiometric
                    : l10n.securityDevicePasscode
              : l10n.securityOff,
          onTap: () => Navigator.push(
            context,
            NexPageRoute<void>(
              builder: (_) => SecurityScreen(preferences: preferences),
            ),
          ),
        ),
        _Row(
          icon: Icons.cloud_upload_outlined,
          title: l10n.disclosuresTitle,
          keywords: 'privacy sent provider log disclosure data left device حریم خصوصی ارسال فرستاده خارج شد',
          value: l10n.disclosuresRow,
          onTap: () => Navigator.push(
            context,
            NexPageRoute<void>(
              builder: (_) => DisclosuresScreen(services: services),
            ),
          ),
        ),
        _Row(
          icon: Icons.speed_outlined,
          title: l10n.metricsTitle,
          keywords: 'speed performance metrics measure startup reliability crash سرعت کارایی اندازه‌گیری پایداری',
          value: preferences.metricsEnabled
              ? l10n.metricsRowOn
              : l10n.metricsRowOff,
          onTap: () => Navigator.push(
            context,
            NexPageRoute<void>(
              builder: (_) => MetricsScreen(preferences: preferences),
            ),
          ),
        ),
      ],
    ),
    _Section(
      id: 'data',
      icon: Icons.import_export,
      title: l10n.dataAndBackup,
      children: [
        _Searchable(
          text:
              '${l10n.exportTitle} backup restore export complete recovery '
              'پشتیبان بازیابی خروجی',
          child: _BackupCountRow(services: services, preferences: preferences),
        ),
        _Searchable(
          text: 'import Google Keep Takeout archive درون‌ریزی',
          child: _ImportRow(services: services, preferences: preferences),
        ),
        if (nexTextSyncBetaAvailable)
          _Searchable(
            text:
                '${textSyncTitle(context)} pair text sync offline '
                'همگام‌سازی جفت‌سازی',
            child: _TextSyncRow(services: services, preferences: preferences),
          ),
      ],
    ),
    _Section(
      id: 'about',
      icon: Icons.info_outline,
      title: l10n.about,
      summary: l10n.installedVersion(nexAppVersion),
      badge: updates?.hasUpdate ?? false,
      children: [
        _Searchable(
          text: '${l10n.checkForUpdate} update version به‌روزرسانی نسخه',
          child: _UpdateRow(updates: updates, preferences: preferences),
        ),
        // Not for a copy a store keeps up to date: there is nothing to check.
        if (!NexInstallSource.updatesFromStore)
          _SwitchRow(
            icon: Icons.update_outlined,
            title: l10n.autoUpdateCheck,
            subtitle: l10n.autoUpdateCheckHint,
            value: preferences.autoUpdateCheck,
            onChanged: preferences.setAutoUpdateCheck,
          ),
        // The guide lives with the rest of "what is this app", rather than
        // as a category of its own holding one row.
        _Row(
          icon: Icons.menu_book_outlined,
          title: l10n.guideTitle,
          keywords: 'help guide how راهنما',
          value: l10n.guideSubtitle,
          onTap: () => unawaited(GuideScreen.show(context)),
        ),
        _Row(
          icon: Icons.auto_stories_outlined,
          title: l10n.about,
          onTap: () => Navigator.push(
            context,
            NexPageRoute<void>(
              builder: (_) =>
                  AboutScreen(services: services, preferences: preferences),
            ),
          ),
        ),
      ],
    ),
  ];
}

/// The backup row's count, asked for once per visit.
///
/// The sheet rebuilds on every preference write — the whole `_groups` tree
/// is built again — and a `FutureBuilder` inline in that build started a
/// fresh `listBackups()` directory read each time. The future lives in the
/// state here, so the count is read when the sheet opens and survives every
/// rebuild under it.
class _BackupCountRow extends StatefulWidget {
  const _BackupCountRow({required this.services, required this.preferences});

  final NexServices services;
  final NexPreferences preferences;

  @override
  State<_BackupCountRow> createState() => _BackupCountRowState();
}

class _BackupCountRowState extends State<_BackupCountRow> {
  late final Future<List<File>> _backups = widget.services.listBackups();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return FutureBuilder<List<File>>(
      future: _backups,
      builder: (context, snapshot) => _Row(
        icon: Icons.import_export,
        title: l10n.exportTitle,
        value: l10n.backupCount(snapshot.data?.length ?? 0),
        onTap: () => Navigator.push(
          context,
          NexPageRoute<void>(
            builder: (_) => BackupScreen(
              services: widget.services,
              preferences: widget.preferences,
            ),
          ),
        ),
      ),
    );
  }
}

class _TextSyncRow extends StatelessWidget {
  const _TextSyncRow({required this.services, required this.preferences});

  final NexServices services;
  final NexPreferences preferences;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([preferences, services.textSyncStatus]),
      builder: (context, _) {
        final status = services.textSyncStatus.value;
        final label = !services.textSyncConnected
            ? nexLabel(context, 'Off', 'خاموش')
            : switch (status.phase) {
                TextSyncPhase.syncing => nexLabel(
                  context,
                  'Syncing',
                  'در حال همگام‌سازی',
                ),
                TextSyncPhase.offline => nexLabel(context, 'Offline', 'آفلاین'),
                TextSyncPhase.pairingRequired => nexLabel(
                  context,
                  'Reconnect needed',
                  'نیازمند اتصال دوباره',
                ),
                TextSyncPhase.failed => nexLabel(
                  context,
                  'Needs attention',
                  'نیازمند بررسی',
                ),
                TextSyncPhase.idle =>
                  status.pending
                      ? nexLabel(
                          context,
                          'Changes waiting',
                          'تغییرات در انتظار',
                        )
                      : nexLabel(context, 'Connected', 'متصل'),
              };
        return _Row(
          icon: Icons.sync,
          title: textSyncTitle(context),
          value: label,
          onTap: () => Navigator.push(
            context,
            NexPageRoute<void>(
              builder: (_) =>
                  TextSyncScreen(services: services, preferences: preferences),
            ),
          ),
        );
      },
    );
  }
}
