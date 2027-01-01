// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get homeFoldersLabel => 'Folders';

  @override
  String get homeContentType => 'Content type';

  @override
  String get homeFolderRemove => 'Remove from folder';

  @override
  String get homeFolderCreate => 'Create new folder';

  @override
  String get homeFolderName => 'Folder name';

  @override
  String get homeFolderFailed =>
      'Could not update the folder. Check the selection and try again.';

  @override
  String get homeFolderExisting => 'Add to existing folder';

  @override
  String get homeFolderAdd => 'Add to folder';

  @override
  String get homeFolderMove => 'Move to folder';

  @override
  String get homeFolderFind => 'Find a folder';

  @override
  String get homeFolderNoMatch => 'No matching folders';

  @override
  String get homeFolderDeleted => 'Folder deleted';

  @override
  String homeFolderChanged(String count) {
    return 'Could not restore $count changed items.';
  }

  @override
  String get homeFolderTime => 'Sort by time';

  @override
  String get homeFolderType => 'Sort by type';

  @override
  String get homeFolderEmpty => 'This folder is empty';

  @override
  String homeFolderMultiple(String count) {
    return '$count folders';
  }

  @override
  String homeFolderTrashSummary(
    String count,
    String archived,
    String scheduled,
  ) {
    return '$count to Trash · $archived archived · $scheduled scheduled';
  }

  @override
  String get homeFolderKeep => 'Keep folder contents';

  @override
  String get homeFolderDeleteOnly => 'Delete folder only';

  @override
  String get homeFolderDeleteOnlyMany => 'Delete folders only';

  @override
  String get homeFolderKeepPins => 'Keep all items and their pins.';

  @override
  String homeFolderKeepLoose(String count) {
    return 'Delete the selected folders and move separate notes ($count) to Trash.';
  }

  @override
  String get homeFolderDeleteAll => 'Delete folder and items';

  @override
  String get homeFolderDeleteAllMany => 'Delete folders and items';

  @override
  String homeFolderConfirmLoose(String count) {
    return 'Delete the selected folders and move separate notes ($count) to Trash? Keep folder contents.';
  }

  @override
  String get homeFolderLabel => 'Folder';

  @override
  String homeFolderMoved(String count, String name) {
    return 'Moved $count to “$name”.';
  }

  @override
  String homeFolderRemoved(String count, String name) {
    return 'Removed $count from “$name”.';
  }

  @override
  String homeFolderSkipped(String count) {
    return 'Could not restore $count items.';
  }

  @override
  String get homeFolderItem => '1 item';

  @override
  String homeFolderItems(String count) {
    return '$count items';
  }

  @override
  String homeFolderSelected(String picked, String total) {
    return '$picked of $total';
  }

  @override
  String get planAlarmUpdateFailed =>
      'Saved, but the notification could not be updated.';

  @override
  String get planUndoExpired => 'The original delivery time has passed.';

  @override
  String planUndoSkipped(String count) {
    return 'Could not undo $count items due to changes or errors.';
  }

  @override
  String get homeReadBrief => 'Read full recap';

  @override
  String get settingsLandscape => 'Landscape';

  @override
  String get landscapeEnable => 'Show on Home';

  @override
  String get landscapePreview => 'Interactive preview';

  @override
  String get homeDamavand => 'Damavand';

  @override
  String get homeTools => 'My tools';

  @override
  String homeDueCount(String count) {
    return '$count due';
  }

  @override
  String get homeHi => 'Hello';

  @override
  String get homeMorning => 'Morning';

  @override
  String get homeEvening => 'Evening';

  @override
  String get homeNight => 'Good night';

  @override
  String get homeHey => 'Hi';

  @override
  String get homeRefreshBrief => 'Refresh recap';

  @override
  String get planOccasionsTitle => 'Birthdays & occasions';

  @override
  String get planOccasionsAbout =>
      'Birthdays, anniversaries and your own occasions, with Persian and Gregorian dates, age and anniversary counts, advance reminders and gift notes.';

  @override
  String get reminderDailyShort => 'Daily';

  @override
  String get libraryTagsHint => 'Colour and name what you file';

  @override
  String get libraryTrashHint => 'Kept for 30 days';

  @override
  String libraryTagCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString tags',
      one: '1 tag',
      zero: 'No tags yet',
    );
    return '$_temp0';
  }

  @override
  String libraryThreadCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString threads',
      one: '1 thread',
      zero: 'No threads yet',
    );
    return '$_temp0';
  }

  @override
  String libraryTrashCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString notes · kept 30 days',
      one: '1 note · kept 30 days',
      zero: 'Empty',
    );
    return '$_temp0';
  }

  @override
  String get toolsSectionPrivate => 'Private';

  @override
  String intelligenceStateOn(String provider) {
    return 'On · $provider';
  }

  @override
  String intelligenceAbilitiesOn(String count, String total) {
    return '$count of $total abilities working';
  }

  @override
  String get intelligenceStateOffShort => 'Nothing leaves this phone';

  @override
  String get languagePreviewTitle => 'How it will look';

  @override
  String get languagePreviewNote =>
      'Call the landlord about the heating before Friday';

  @override
  String get calendar => 'Calendar';

  @override
  String get calendarPersian => 'Solar Hijri';

  @override
  String get calendarGregorian => 'Gregorian';

  @override
  String get openSettings => 'Open settings';

  @override
  String get chatNetworkError =>
      'Could not reach the service. Check your connection and try again.';

  @override
  String get chatTimeout =>
      'The service took too long to respond. Your message is kept; try again.';

  @override
  String get chatAuthError =>
      'The service rejected access. Check your API key and account permissions.';

  @override
  String get chatRateLimited =>
      'The service limit was reached. Wait a little and try again.';

  @override
  String get chatServiceError =>
      'The service is temporarily unavailable. Try again later.';

  @override
  String get appTitle => 'Nex';

  @override
  String get capture => 'Capture';

  @override
  String get captureHint => 'What\'s on your mind?';

  @override
  String get homeMenuLayout => 'Control Center';

  @override
  String get layoutTitle => 'Control Center';

  @override
  String get controlCenterDisplay => 'Display and card size';

  @override
  String get controlCenterSections => 'Home sections';

  @override
  String get controlCenterCustomizeHint =>
      'Drag to reorder controls or hide the ones you do not use.';

  @override
  String get controlCenterReset => 'Reset to default';

  @override
  String get controlCenterEmpty =>
      'No controls shown. Customize Control Center in Appearance settings.';

  @override
  String get layoutSubtitle => 'What sits above your notes.';

  @override
  String get layoutGreeting => 'Greeting';

  @override
  String get layoutDaySummary => 'Recap';

  @override
  String get layoutSearchField => 'Search box';

  @override
  String get layoutTagRow => 'Tag row';

  @override
  String get layoutConsoleSections => 'Sections';

  @override
  String get layoutRandomTheme => 'Random theme';

  @override
  String get layoutShowSection => 'On the home screen';

  @override
  String get layoutLookSection => 'Look';

  @override
  String chatAboutGroup(String label, int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'About $label · $countString notes';
  }

  @override
  String get groupActions => 'Group actions';

  @override
  String get groupAsk => 'Ask about these';

  @override
  String get groupDelete => 'Delete this group';

  @override
  String groupDeleteBody(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString notes move to Trash. You can put them back from Library → Trash.';
  }

  @override
  String groupDeleted(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString notes deleted';
  }

  @override
  String get assistantVoiceGroup => 'How it talks';

  @override
  String get assistantReachGroup => 'Access';

  @override
  String get assistantAboutYouNote =>
      'This name is sent with assistant requests. Your separate profile name stays on this device.';

  @override
  String get assistantAboutYouGroup => 'Personalization';

  @override
  String get assistantProfileIntro =>
      'Choose how the assistant addresses you and how it responds. A short introduction is available separately in Memory.';

  @override
  String get assistantCallMe => 'What should it call you?';

  @override
  String get assistantCallMeHint => 'Your preferred name';

  @override
  String get assistantAboutMe => 'A short introduction';

  @override
  String get assistantAboutMeHint =>
      'What should the assistant know about you?';

  @override
  String get assistantResponseStyle => 'Response style';

  @override
  String get assistantStyleNatural => 'Natural';

  @override
  String get assistantStyleFriendly => 'Friendly';

  @override
  String get assistantStyleFormal => 'Formal';

  @override
  String get assistantStyleSerious => 'Serious';

  @override
  String get assistantStyleRomantic => 'Romantic';

  @override
  String get assistantStyleCustom => 'Custom';

  @override
  String get portraitTitle => 'Your writing portrait';

  @override
  String get portraitSubtitle => 'Read from how and what you write.';

  @override
  String portraitLocked(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString more notes to unlock your portrait',
      one: '1 more note to unlock your portrait',
    );
    return '$_temp0';
  }

  @override
  String portraitLockedDays(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '…and notes on $countString more days.',
      one: '…and notes on 1 more day.',
    );
    return '$_temp0';
  }

  @override
  String get portraitRhythm => 'When you write';

  @override
  String get portraitMorning => 'Morning';

  @override
  String get portraitAfternoon => 'Afternoon';

  @override
  String get portraitEvening => 'Evening';

  @override
  String get portraitNight => 'Night';

  @override
  String get portraitPeakMorning =>
      'An early writer: most of your notes come before noon.';

  @override
  String get portraitPeakAfternoon =>
      'Most of your notes are written in the afternoon.';

  @override
  String get portraitPeakEvening =>
      'An evening writer: most of your notes come after five.';

  @override
  String get portraitPeakNight =>
      'A night owl: most of your notes come after ten.';

  @override
  String get portraitNotes => 'Notes';

  @override
  String get portraitActiveDays => 'Days active, last 30';

  @override
  String get portraitTicked => 'Checklist items done';

  @override
  String get portraitTopics => 'Tags';

  @override
  String get portraitKinds => 'What you keep';

  @override
  String get portraitWrite => 'Write my portrait';

  @override
  String get portraitRewrite => 'Write again';

  @override
  String portraitPrivacy(String count) {
    return 'Writing it sends a sample of up to $count of your notes to your AI provider, once.';
  }

  @override
  String get portraitNeedsAi =>
      'Choose an AI provider in Settings › Intelligence for a written portrait.';

  @override
  String get portraitWriting => 'Reading your notes…';

  @override
  String get portraitFailed =>
      'The portrait couldn\'t be written. Try again in a while.';

  @override
  String get portraitStrengths => 'Strengths';

  @override
  String get portraitInvitation => 'One thing to try';

  @override
  String portraitWritten(String date, String count) {
    return 'Written $date from $count notes';
  }

  @override
  String get portraitDisclaimer =>
      'A reflection of your notes, not a test or a diagnosis.';

  @override
  String get portraitStreak => 'Day streak';

  @override
  String get portraitLast30 => 'The last 30 days';

  @override
  String get portraitShape => 'Your shape';

  @override
  String portraitBestStreak(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Your longest run: $countString days',
      one: 'Your longest run: 1 day',
    );
    return '$_temp0';
  }

  @override
  String get disclosurePortrait => 'Writing portrait';

  @override
  String get settingsPersonalization => 'Personalization';

  @override
  String get settingsUsingNex => 'Using Nex';

  @override
  String get settingsPrivacyAndData => 'Privacy and data';

  @override
  String get timelineScrollToTop => 'Scroll to top';

  @override
  String get homeProfileMenu => 'Profile menu';

  @override
  String get planRecurringItem => 'Recurring item';

  @override
  String get planRecurringItems => 'Recurring items';

  @override
  String get planScheduledNote => 'Scheduled note';

  @override
  String get planScheduledNotes => 'Scheduled notes';

  @override
  String get planNoteReminder => 'Note reminder';

  @override
  String get planReminders => 'Reminders';

  @override
  String get planArchiveReturn => 'Archive return';

  @override
  String get planMoveOrSnooze => 'Move or snooze';

  @override
  String get planAdvanceAlert => 'Advance alert';

  @override
  String get planOptional => 'Optional';

  @override
  String get planReminderDone => 'Done';

  @override
  String planActualDue(String when) {
    return 'Actual due: $when';
  }

  @override
  String planMovedFrom(String when) {
    return 'Moved from $when';
  }

  @override
  String planAdvanceFrom(String when) {
    return 'Advance alert from $when';
  }

  @override
  String planTimelineArrival(String when) {
    return 'Appears in timeline at $when';
  }

  @override
  String get planArchiveReturnDetail => 'Returns to timeline from Archive';

  @override
  String get planNudgeWithMemories =>
      'Only if something is waiting or a memory matches';

  @override
  String get planNudgeWithoutMemories =>
      'Only if something is waiting — quiet days stay silent';

  @override
  String get planNudgeExplanation =>
      'Optional daily check-in. It only notifies when something is waiting or a memory matches — quiet days stay silent.';

  @override
  String get planPreviousPeriod => 'Previous';

  @override
  String get planNextPeriod => 'Next';

  @override
  String get planLoanDue => 'Loan due';

  @override
  String get planLoanDues => 'Lent & borrowed';

  @override
  String get planLoanDuesRetry => 'Retry loading loan due dates';

  @override
  String get planDateOnly => 'Date only';

  @override
  String get planLoanReceivable => 'Receivable due';

  @override
  String get planLoanPayable => 'Payment due';

  @override
  String get planWeek => 'Week';

  @override
  String get planMonthCurrent => 'This month';

  @override
  String get planMonthOpenDay => 'Go to day plan';

  @override
  String get planMonthDayEmpty => 'No events this day';

  @override
  String get planMonthEvents => 'Month events';

  @override
  String get planMonthExpand => 'Show month events';

  @override
  String get planMonthCollapse => 'Collapse month events';

  @override
  String get planMonthEmpty => 'No events this month';

  @override
  String get planMonthIncomplete => 'Some events could not be loaded.';

  @override
  String get planMonthAllDay => 'All day';

  @override
  String get planMonthPast => 'Past';

  @override
  String get planMonthLoading => 'Loading events…';

  @override
  String get planMonth => 'Month';

  @override
  String planAgendaCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString items',
      one: '1 item',
    );
    return '$_temp0';
  }

  @override
  String get planNothingScheduled => 'Nothing scheduled for this day.';

  @override
  String get planNoEntriesOfType => 'Nothing of this type on this day.';

  @override
  String get planShowAllTypes => 'Show all types';

  @override
  String get planNotesRetry => 'Retry loading notes';

  @override
  String get planTitle => 'Plan';

  @override
  String get profileTitle => 'Profile';

  @override
  String get profileOpenHint => 'Photo, name, birthday, and bio';

  @override
  String get profileChangePhoto => 'Change profile photo';

  @override
  String get profileRemovePhoto => 'Remove photo';

  @override
  String get profilePhotoFailed => 'The profile photo could not be saved.';

  @override
  String get profileBirthday => 'Birthday';

  @override
  String get profileBirthdayEmpty => 'Not set';

  @override
  String get profileBio => 'Bio';

  @override
  String get profileBioHint => 'A few words about you';

  @override
  String get profilePhotoTitle => 'Profile photo';

  @override
  String get profilePhotoGallery => 'Choose from gallery';

  @override
  String get profilePhotoCamera => 'Take a photo';

  @override
  String profileAge(String age) {
    return '$age years old';
  }

  @override
  String get profileBirthdayToday => 'Happy birthday!';

  @override
  String get profileBirthdayTomorrow => 'Birthday tomorrow';

  @override
  String profileBirthdayIn(String days) {
    return 'Birthday in $days days';
  }

  @override
  String get securityTitle => 'Security';

  @override
  String get securityAppLock => 'App lock';

  @override
  String get securityOff => 'Off';

  @override
  String get securityDevicePasscode => 'Device passcode';

  @override
  String get securityDevicePasscodeSubtitle =>
      'Unlock Nex with your phone or computer passcode, PIN, or pattern.';

  @override
  String get securityBiometric => 'Fingerprint or biometrics';

  @override
  String get securityBiometricSubtitle =>
      'Require an enrolled fingerprint, face, or Windows Hello instead of passcode fallback.';

  @override
  String get securityLocalOnly =>
      'Authentication is handled by your device. Nex never receives or stores your passcode or biometric data.';

  @override
  String get securityScreenshotBlocked =>
      'While the lock is on, the recent-apps screen shows Nex blank, and nothing can be captured while it is locked. Open and in front of you, it is your own screen to capture.';

  @override
  String get sponsorLabel => 'SPONSORED';

  @override
  String get sponsorDismiss => 'Hide this';

  @override
  String get notificationSoundReminders => 'Reminder sound';

  @override
  String get notificationSoundDaily => 'Daily nudge sound';

  @override
  String get notificationSoundSubtitle =>
      'Sound, vibration and importance, in Android settings';

  @override
  String get notificationSoundUnavailable =>
      'This phone has no screen for that.';

  @override
  String get widgetSettingsTitle => 'Home screen widgets';

  @override
  String get widgetSettingsCapturePair => 'Second shortcut in compact Capture';

  @override
  String get widgetSettingsPlanTitles => 'Show titles in Today in Plan';

  @override
  String get widgetSettingsPlanTitlesHint =>
      'Times and item types stay visible when your agenda is shown.';

  @override
  String get widgetSettingsIntro =>
      'Choose which notes the Timeline widget shows.';

  @override
  String get widgetSettingsKinds => 'Kinds of note';

  @override
  String get widgetSettingsEverything => 'Everything';

  @override
  String get widgetSettingsTag => 'Tag';

  @override
  String get widgetSettingsAnyTag => 'Any tag';

  @override
  String get widgetSettingsNoTags => 'No tags yet.';

  @override
  String get widgetSettingsScanNote =>
      'With a filter on, the widget shows matches from your most recent notes rather than searching the whole library.';

  @override
  String get widgetSettingsPinnedFirst => 'Pinned notes first';

  @override
  String get widgetSettingsPinnedFirstHint =>
      'On, pinned notes sit at the top the way they do in Nex. Off, they stay wherever their own date puts them, as though they were not pinned.';

  @override
  String get widgetSettingsWhenLocked =>
      'Show widget content while Nex is locked';

  @override
  String get widgetSettingsWhenLockedHint =>
      'Notes, recaps, and your Plan agenda stay visible on the home screen when this is on.';

  @override
  String get securityLockNow => 'Lock now';

  @override
  String get securityLockWhen => 'Lock when';

  @override
  String get securityLockImmediately => 'As soon as I leave';

  @override
  String get securityLockImmediatelyHint =>
      'Every time Nex goes to the background';

  @override
  String get securityLockAfterTitle => 'After a while';

  @override
  String securityLockAfter(String delay) {
    return 'After $delay';
  }

  @override
  String get securityLockAfterHint =>
      'A quick trip to another app will not ask again';

  @override
  String get securityLockManual => 'Only when I ask';

  @override
  String get securityLockManualHint => 'Nex stays open until you tap the lock';

  @override
  String get securityStateOn => 'Nex asks before it opens';

  @override
  String get securityStateOff => 'Nex opens without asking';

  @override
  String securityLockSeconds(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString seconds';
  }

  @override
  String securityLockMinutes(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString minutes';
  }

  @override
  String securityLockHours(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString hour';
  }

  @override
  String get securityPasscodeUnavailable =>
      'Set up a device passcode, PIN, or pattern first.';

  @override
  String get securityBiometricUnavailable =>
      'No enrolled fingerprint or other biometric was found.';

  @override
  String get securityLockedOut =>
      'Too many tries. Wait a moment, then try again.';

  @override
  String get securityLockedOutHard =>
      'Too many tries. Unlock your phone with its PIN, pattern or password, then try again.';

  @override
  String get securityConfirmWeaker => 'Confirm it is you to lock less often';

  @override
  String get securityAuthenticateReason => 'Unlock Nex to protect your notes';

  @override
  String get securityLockedTitle => 'Nex is locked';

  @override
  String get securityLockedSubtitle =>
      'Authenticate with your device to open your notes.';

  @override
  String get securityUnlock => 'Unlock';

  @override
  String get pinLimitReached => 'You can pin up to 5 notes';

  @override
  String get notePinned => 'Pinned';

  @override
  String get showPinned => 'Show pinned';

  @override
  String get storageModels => 'Offline model';

  @override
  String get storageImages => 'Photos';

  @override
  String get storageAudio => 'Recordings';

  @override
  String get storageBackups => 'Backups';

  @override
  String get storageNotes => 'Notes and index';

  @override
  String get storageOther => 'Other files';

  @override
  String get storageEmpty => 'Nothing stored yet.';

  @override
  String get remindRepeat => 'Repeat';

  @override
  String get remindRepeatOnce => 'Once';

  @override
  String get remindRepeatDaily => 'Every day';

  @override
  String get remindRepeatWeekly => 'Every week';

  @override
  String remindRepeatingAt(String when, String repeat) {
    return '$when · $repeat';
  }

  @override
  String get nudgeNotScheduled =>
      'The daily nudge was turned on, but this phone would not take the alarm.';

  @override
  String get search => 'Search';

  @override
  String get searchHint => 'Search notes…';

  @override
  String get searchStart => 'Start typing to find a note.';

  @override
  String get settings => 'Settings';

  @override
  String get voice => 'Voice';

  @override
  String get camera => 'Camera';

  @override
  String get gallery => 'Gallery';

  @override
  String get photo => 'Photo';

  @override
  String get file => 'File';

  @override
  String get text => 'Text';

  @override
  String get filters => 'Filters';

  @override
  String get date => 'Date';

  @override
  String get clear => 'Clear';

  @override
  String resultCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString results',
      one: '1 result',
      zero: 'No results',
    );
    return '$_temp0';
  }

  @override
  String nothingMatches(String query) {
    return 'Nothing matches “$query”.';
  }

  @override
  String get closestThing => 'The closest thing you wrote:';

  @override
  String get nothingClose => 'Nothing close either.';

  @override
  String get emptyPromise => 'Anything you put here is kept.';

  @override
  String get emptySupport => 'Nothing else is asked.';

  @override
  String get emptyType => 'type';

  @override
  String get emptySpeak => 'speak';

  @override
  String get emptyPhotograph => 'photograph';

  @override
  String get emptyNoSave => 'There is no Save button.';

  @override
  String get emptyAi =>
      'It can also read what you capture — voice becomes text, photos give up their words, tags get suggested. A provider in Settings adds summaries and search.';

  @override
  String get delete => 'Delete';

  @override
  String get addTag => 'Add tag';

  @override
  String get noteDeleted => 'Note deleted';

  @override
  String get undo => 'Undo';

  @override
  String get undoLastEdit => 'Undo last edit';

  @override
  String get redoEdit => 'Redo edit';

  @override
  String get cancel => 'Cancel';

  @override
  String get restore => 'Restore';

  @override
  String get rename => 'Rename';

  @override
  String get merge => 'Merge';

  @override
  String get mergeTagTitle => 'Merge tags?';

  @override
  String mergeTagBody(int count, String source, String target) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString notes carrying $source move to $target.',
      one: '1 note carrying $source moves to $target.',
    );
    return '$_temp0';
  }

  @override
  String mergeTagDone(String target) {
    return 'Merged into $target';
  }

  @override
  String tagRemoved(String tag) {
    return 'Removed tag $tag';
  }

  @override
  String get timelineGroupPinned => 'Pinned';

  @override
  String get timelineGroupToday => 'Today';

  @override
  String get timelineGroupYesterday => 'Yesterday';

  @override
  String get timelineGroupRecentDays => 'Last 7 days';

  @override
  String get timelineGroupWeek => 'Last week';

  @override
  String get timelineGroupMonth => 'Last month';

  @override
  String get timelineGroupOlder => 'Older';

  @override
  String timelineGroupCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString notes',
      one: '1 note',
    );
    return '$_temp0';
  }

  @override
  String get tags => 'Tags';

  @override
  String get tagActions => 'Tag actions';

  @override
  String noteCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString notes',
      one: '1 note',
      zero: 'No notes',
    );
    return '$_temp0';
  }

  @override
  String get renameTag => 'Rename tag';

  @override
  String get deleteTag => 'Delete tag?';

  @override
  String get deleteTagBody =>
      'This removes the tag from notes. It never deletes the notes themselves.';

  @override
  String get recentlyDeletedEmpty => 'Nothing recently deleted.';

  @override
  String get appearance => 'Appearance';

  @override
  String get language => 'Language';

  @override
  String get haptics => 'Haptic feedback';

  @override
  String get intelligence => 'Intelligence';

  @override
  String get about => 'About Nex';

  @override
  String get localFirstTitle => 'Stored locally';

  @override
  String localFirstBody(String path) {
    return 'Your notes are stored on this device at $path';
  }

  @override
  String get copyPath => 'Copy data path';

  @override
  String get silenceTitle => 'Silence is a feature';

  @override
  String get silenceBody =>
      'Nex sends only the reminders and download notices you request. No engagement prompts or streaks.';

  @override
  String get privacy => 'Privacy';

  @override
  String get privacyPolicy => 'Privacy policy';

  @override
  String get privacyBody =>
      'Core capture and search do not collect or transmit your notes.';

  @override
  String get shareDiagnostics => 'Share diagnostics';

  @override
  String get shareDiagnosticsBody =>
      'A local log of the last few crashes, in case something breaks. Nothing is sent anywhere unless you choose to share it here.';

  @override
  String get noDiagnosticsYet => 'Nothing to share yet';

  @override
  String get openSourceLicenses => 'Open-source licences';

  @override
  String get theme => 'Theme';

  @override
  String get appearanceModeSetting => 'Appearance mode';

  @override
  String get themeViewAll => 'View all';

  @override
  String get themeLight => 'Light';

  @override
  String get themeDark => 'Dark';

  @override
  String get themeNight => 'Night';

  @override
  String get themePreviewAppearance => 'Preview appearance';

  @override
  String get themePresetsPaused =>
      'Temporarily unavailable. Your saved themes are kept.';

  @override
  String get themeSystem => 'System';

  @override
  String get comfortMode => 'Comfort Mode';

  @override
  String get accentColorSetting => 'Accent color';

  @override
  String get accentColorSettingSubtitle =>
      'Recolors the caret, focus rings, and active states everywhere';

  @override
  String get accentColorPickerTitle => 'Accent color';

  @override
  String get uiScale => 'Text & UI size';

  @override
  String get uiScaleSmall => 'Small';

  @override
  String get uiScaleDefault => 'Default';

  @override
  String get uiScaleWideNote =>
      'In a wide window the interface is drawn at 90% of the chosen size.';

  @override
  String get uiScaleLarge => 'Large';

  @override
  String get uiScaleLarger => 'Larger';

  @override
  String get enterSubmitsCapture => 'Enter saves the note';

  @override
  String get enterSubmitsCaptureSubtitle =>
      'Off starts a new line instead. Shift+Enter always starts a new line either way.';

  @override
  String get languageSystem => 'System';

  @override
  String get storage => 'Storage';

  @override
  String get stopRecording => 'Stop recording';

  @override
  String recordingElapsed(String elapsed) {
    return 'Recording, $elapsed';
  }

  @override
  String get discard => 'Discard';

  @override
  String get captureFailed =>
      'Capture could not be stored. Your existing notes were not changed.';

  @override
  String get noteNotFound => 'Note not found';

  @override
  String get mediaUnavailable => 'This media file is unavailable.';

  @override
  String get copy => 'Copy';

  @override
  String get saveToDevice => 'Save to device';

  @override
  String get savedToDevice => 'Saved';

  @override
  String get saveToDeviceFailed => 'Couldn\'t save the file';

  @override
  String get renameFileTitle => 'Rename file';

  @override
  String get fileNameEmpty => 'Enter a name';

  @override
  String get fileNameForbidden => 'A name can\'t contain \\ / : * ? \" < > |';

  @override
  String get fileNameTooLong => 'That name is too long';

  @override
  String get share => 'Share';

  @override
  String get swipeActions => 'Swipe actions';

  @override
  String get swipeListViewHint =>
      'Swipe a card sideways in List view to reveal its shortcut.';

  @override
  String get transcription => 'Transcription';

  @override
  String get ocr => 'Image description & text';

  @override
  String get tagSuggestions => 'Tag suggestions';

  @override
  String get semanticSearch => 'Semantic search';

  @override
  String get summarization => 'Summarization';

  @override
  String get relatedNotes => 'Related notes';

  @override
  String get sync => 'Sync';

  @override
  String get syncNow => 'Sync now';

  @override
  String get export => 'Export';

  @override
  String exportedTo(String path) {
    return 'Exported to $path';
  }

  @override
  String get restoreBackup => 'Restore backup';

  @override
  String get restoreBody =>
      'Replace this library with the selected backup? A safety copy of the current library will be kept on this device before restoration.';

  @override
  String get deleteBackup => 'Delete backup';

  @override
  String get deleteBackupBody =>
      'This local backup file will be deleted. It cannot be undone.';

  @override
  String backupCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString backups',
      one: '1 backup',
      zero: 'No backups',
    );
    return '$_temp0';
  }

  @override
  String get syncFailed => 'Sync failed. Nothing on this device was changed.';

  @override
  String get backupFailed =>
      'The backup could not be written. Your notes were not changed.';

  @override
  String get exportFailed =>
      'The export could not be written. Your notes were not changed.';

  @override
  String get restoredStaysLocal =>
      'Restored notes stay on this device — sync will not upload them.';

  @override
  String get recapRefreshFailed => 'Couldn’t refresh the recap.';

  @override
  String get recapRefreshing => 'Refreshing the recap…';

  @override
  String get whatsNewAbout => 'Every change, release by release';

  @override
  String get whatsNewBadge => 'New';

  @override
  String get whatsNewEarlier => 'Earlier releases';

  @override
  String get whatsNewSearchHint => 'Search every change';

  @override
  String get whatsNewNoMatch => 'No change mentions that';

  @override
  String whatsNewChanges(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString changes',
      one: '1 change',
    );
    return '$_temp0';
  }

  @override
  String get whatsNewTitle => 'What’s new';

  @override
  String whatsNewSubtitle(String version) {
    return 'Nex $version is here. This is what changed.';
  }

  @override
  String get shareSaved => 'Saved to Nex.';

  @override
  String shareTooLarge(Object name, Object size, Object limit) {
    return 'Nex keeps notes, not large files. “$name” is $size, and attachments are limited to $limit.';
  }

  @override
  String get operationFailed =>
      'The operation failed. Your existing notes were not changed.';

  @override
  String noteType(String type) {
    String _temp0 = intl.Intl.selectLogic(type, {
      'text': 'Text',
      'voice': 'Voice',
      'photo': 'Photo',
      'video': 'Video',
      'media': 'Media',
      'file': 'File',
      'checklist': 'Checklist',
      'link': 'Link',
      'other': 'Note',
    });
    return '$_temp0';
  }

  @override
  String get addAction => 'Add';

  @override
  String get all => 'All';

  @override
  String get filterHasReminder => 'Has a reminder';

  @override
  String get swipeLeading => 'Swipe a note right';

  @override
  String get swipeTrailing => 'Swipe a note left';

  @override
  String get noTagsYet => 'No tags yet';

  @override
  String get madeBy => 'Made by';

  @override
  String get website => 'Website';

  @override
  String get edit => 'Edit';

  @override
  String get save => 'Save';

  @override
  String get editNote => 'Edit note';

  @override
  String get editorFullScreen => 'Full screen';

  @override
  String get editorSmaller => 'Smaller';

  @override
  String get aiEditTools => 'Edit with AI';

  @override
  String get aiEditAutoStyle => 'Auto style';

  @override
  String get aiEditFix => 'Fix writing';

  @override
  String get aiEditFormal => 'Formal';

  @override
  String get aiEditFriendly => 'Friendly';

  @override
  String get aiEditConcise => 'Shorter';

  @override
  String get aiEditSimple => 'Plain';

  @override
  String get aiEditApplied => 'Edited by AI';

  @override
  String get aiEditUndo => 'Undo';

  @override
  String get aiEditFailed =>
      'That edit did not come back. Your text is unchanged.';

  @override
  String get aiEditUnchanged => 'Nothing to change — it already reads well.';

  @override
  String get caption => 'Caption';

  @override
  String get addCaption => 'Add caption';

  @override
  String get editCaption => 'Edit caption';

  @override
  String get attachmentsTitle => 'Attachments';

  @override
  String attachmentsSummary(int count, String size) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '($countString files · $size)',
      one: '(1 file · $size)',
    );
    return '$_temp0';
  }

  @override
  String get attach => 'Attach';

  @override
  String get attachAdd => 'Attach a photo or file';

  @override
  String mediaSkippedOne(String name) {
    return '“$name” is not a photo or video, so it was not added. Use File for it.';
  }

  @override
  String mediaSkippedMany(String count) {
    return '$count picked files were not photos or videos, so they were not added. Use File for them.';
  }

  @override
  String get attachTakePhoto => 'Camera';

  @override
  String get attachRecordVoice => 'Record a voice clip';

  @override
  String get attachChooseMedia => 'Choose photos and videos';

  @override
  String get attachChooseFile => 'Choose a file';

  @override
  String get attachRemove => 'Remove from this note';

  @override
  String get attachMakeMain => 'Make it the note\'s photo';

  @override
  String get attachMadeMain => 'It is now the note\'s photo';

  @override
  String get attachDetach => 'Make it a note of its own';

  @override
  String get attachDetached => 'Now a note of its own';

  @override
  String get attachVoice => 'Voice clip';

  @override
  String get attachMoveEarlier => 'Move earlier';

  @override
  String get attachMoveLater => 'Move later';

  @override
  String get attachRemoved => 'Attachment removed';

  @override
  String get attachOpen => 'Open';

  @override
  String get attachFailed => 'Could not attach that file';

  @override
  String attachedMore(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString more files',
      one: '1 more file',
    );
    return '$_temp0';
  }

  @override
  String get noCaption => 'No caption';

  @override
  String get captureClipboardUnreadable => 'Could not read the clipboard.';

  @override
  String get captureClipboardEmpty => 'There is no text to paste.';

  @override
  String get tagRenameNameRequired => 'Enter a tag name.';

  @override
  String get tagRenameNameTaken => 'A tag with this name already exists.';

  @override
  String get tagName => 'Tag name';

  @override
  String get tag => 'Tag';

  @override
  String get pin => 'Pin';

  @override
  String get unpin => 'Unpin';

  @override
  String get summary => 'Summary';

  @override
  String get summarize => 'Summarize';

  @override
  String get dismiss => 'Dismiss';

  @override
  String get transcript => 'Transcript';

  @override
  String get voiceSearchHint =>
      'To make this recording searchable, choose Transcribe audio in Nex AI.';

  @override
  String get tapToExpand => 'Tap the image to view it full screen';

  @override
  String get copied => 'Copied';

  @override
  String get nothingToCopy => 'This note has no text to copy';

  @override
  String get details => 'Details';

  @override
  String detailsAgo(String span) {
    return '$span ago';
  }

  @override
  String get detailsNotEdited => 'Not changed since';

  @override
  String get detailsEdited => 'Last changed';

  @override
  String detailsWords(String words, String chars) {
    return '$words words · $chars characters';
  }

  @override
  String detailsReading(String minutes) {
    return 'About $minutes min to read';
  }

  @override
  String get detailsLength => 'Length';

  @override
  String detailsChecklist(String done, String total) {
    return '$done of $total ticked';
  }

  @override
  String get detailsProgress => 'Progress';

  @override
  String get detailsDuration => 'Duration';

  @override
  String get detailsFile => 'File';

  @override
  String get detailsAddress => 'Address';

  @override
  String get detailsOnPhone => 'On this phone';

  @override
  String detailsWithAttached(String size, String count) {
    return '$size, with $count attached';
  }

  @override
  String get detailsPinned => 'Pinned';

  @override
  String get detailsReminder => 'Reminder';

  @override
  String get created => 'Created';

  @override
  String get updated => 'Updated';

  @override
  String get size => 'Size';

  @override
  String get createTag => 'New tag';

  @override
  String get libraryTitle => 'Library';

  @override
  String get dataAndBackup => 'Data & backup';

  @override
  String get libraryOpenFailed =>
      'Nex could not open your local library. Your files were not changed.';

  @override
  String get libraryNewerVersion =>
      'This library was saved by a newer version of Nex. Install the latest version to open it; your notes are safe and were not changed.';

  @override
  String get tryAgain => 'Try again';

  @override
  String libraryOpenDetail(String error) {
    return 'What went wrong: $error';
  }

  @override
  String get restoreBackupHint =>
      'If you have a backup file, restoring it here may recover your library.';

  @override
  String restoreFailed(String error) {
    return 'Restore failed: $error';
  }

  @override
  String get updateAvailableBadge => 'Update available';

  @override
  String get closeLabel => 'Close';

  @override
  String get timelineLoadFailed => 'Your timeline could not be loaded.';

  @override
  String deletedWhen(String when) {
    return 'Deleted $when';
  }

  @override
  String get filteredEmpty => 'Notes are hiding behind your filters.';

  @override
  String get clearFilters => 'Clear filters';

  @override
  String get searchFilters => 'Filters';

  @override
  String searchFiltersClear(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'Clear all ($countString)';
  }

  @override
  String get searchFilterTags => 'Tags';

  @override
  String get searchFilterMissingTag => 'Unavailable tag';

  @override
  String get searchFilterTypes => 'Types';

  @override
  String get searchFilterDates => 'Added';

  @override
  String get searchFilterAnyTime => 'Any time';

  @override
  String get searchFilterToday => 'Today';

  @override
  String get searchFilterLast7Days => 'Last 7 days';

  @override
  String get searchFilterLast30Days => 'Last 30 days';

  @override
  String get searchFiltersHint => 'Tap to combine. Filters apply as you go.';

  @override
  String searchFiltersActive(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString active';
  }

  @override
  String get showFilters => 'Show filters';

  @override
  String get opening => 'Nex is opening';

  @override
  String get revealInFolder => 'Copy file path';

  @override
  String get trash => 'Trash';

  @override
  String get trashRetention =>
      'Notes here are removed permanently after 30 days.';

  @override
  String get deleteForever => 'Delete permanently';

  @override
  String get emptyTrash => 'Empty trash';

  @override
  String get open => 'Open';

  @override
  String get cannotOpen => 'No app on this device can open this file.';

  @override
  String get sendFeedback => 'Send feedback';

  @override
  String get sendFeedbackSubtitle => 'Tell us what\'s working, or what isn\'t';

  @override
  String get feedbackHint => 'What\'s on your mind?';

  @override
  String get feedbackSend => 'Send';

  @override
  String get feedbackSent => 'Feedback sent — thank you';

  @override
  String get feedbackQueuedOffline =>
      'No connection — this will send once you\'re back online';

  @override
  String get feedbackFailed => 'Couldn\'t send that';

  @override
  String get feedbackUnavailable =>
      'Feedback isn\'t available in this build yet';

  @override
  String get capabilities => 'What Nex does';

  @override
  String get capabilityCapture =>
      'Text, voice, photo and file capture with no save button';

  @override
  String get capabilitySearch =>
      'Full-text, tag, date and type search that runs on this device';

  @override
  String get capabilityOffline =>
      'Every core flow works with no network at all';

  @override
  String get capabilityExport =>
      'Export everything as JSON, Markdown and the original media';

  @override
  String get version => 'Version';

  @override
  String emptyTrashBody(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString notes will be gone for good. It cannot be undone.',
      one: '1 note will be gone for good. It cannot be undone.',
    );
    return '$_temp0';
  }

  @override
  String get checkForUpdate => 'Check for update';

  @override
  String get updatesFromBazaar =>
      'Nex was installed from Cafe Bazaar, so its updates come from Cafe Bazaar too.';

  @override
  String get updatesFromStore =>
      'This copy of Nex is updated by the store you installed it from.';

  @override
  String get updatesFromMyket =>
      'Nex was installed from Myket, so its updates come from Myket too.';

  @override
  String get checkingForUpdate => 'Looking for a newer release…';

  @override
  String get upToDate => 'You have the latest version.';

  @override
  String get downloadAndInstall => 'Download and install';

  @override
  String get downloading => 'Downloading…';

  @override
  String get readyToInstall => 'Downloaded. Ready to install.';

  @override
  String get install => 'Install';

  @override
  String get updateInstallNotice =>
      'Android will ask you to confirm the install. Your notes are not touched.';

  @override
  String get updateNoSpace =>
      'There is not enough free space to download the update.';

  @override
  String get updateCheckFailed =>
      'Could not reach the update server. Check your connection and try again.';

  @override
  String get installBlocked =>
      'The installer did not open. Allow Nex to install unknown apps in your device settings, then try again.';

  @override
  String installedVersion(String version) {
    return 'Installed version $version';
  }

  @override
  String updateAvailable(String version) {
    return 'Version $version is available';
  }

  @override
  String get changelogEmpty => 'Changelog unavailable.';

  @override
  String get autoUpdateCheck => 'Check automatically';

  @override
  String get autoUpdateCheckHint =>
      'Once a day, quietly. A new release shows up as a dot here — never a notification.';

  @override
  String get updateReady => 'Downloaded and ready to install';

  @override
  String get yourName => 'Your name';

  @override
  String get yourNamePlaceholder => 'Leave empty for no greeting';

  @override
  String greetingMorning(String name) {
    return 'Morning, $name, hope today starts well';
  }

  @override
  String greetingAfternoon(String name) {
    return 'Hey $name, hope your afternoon’s going well';
  }

  @override
  String greetingEvening(String name) {
    return 'Evening, $name, hope you can unwind';
  }

  @override
  String greetingNight(String name) {
    return 'Hey $name, still up?';
  }

  @override
  String get updateDownloadedToast => 'Update downloaded — ready to install';

  @override
  String greetingMorningB(String name) {
    return 'Hey $name, ready for a fresh start?';
  }

  @override
  String greetingMorningC(String name) {
    return 'Glad you\'re here, $name, for a fresh start';
  }

  @override
  String greetingAfternoonB(String name) {
    return 'Hey $name, how\'s your day going?';
  }

  @override
  String greetingAfternoonC(String name) {
    return 'Hey $name, time for a midday breather?';
  }

  @override
  String greetingEveningB(String name) {
    return 'Hey $name, how was your day?';
  }

  @override
  String greetingEveningC(String name) {
    return 'Hey $name, ready to slow down?';
  }

  @override
  String greetingNightB(String name) {
    return 'Hey $name, hope the night’s treating you well';
  }

  @override
  String greetingNightC(String name) {
    return 'Hey $name, get some rest when you can';
  }

  @override
  String get backupStatusNone => 'No backup yet';

  @override
  String backupStatusLast(String when) {
    return 'Last backup $when';
  }

  @override
  String get backupAutoGroup => 'Automatic';

  @override
  String get backupOnPhone => 'On this phone';

  @override
  String backupOnPhoneSub(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'Every 12 hours while you use Nex · the last $countString are kept';
  }

  @override
  String get backupFolderOff => 'Off · a copy that survives losing the phone';

  @override
  String get backupFolderChange => 'Change folder';

  @override
  String get backupPointsGroup => 'Restore points on this phone';

  @override
  String get backupBeforeRestore => 'Saved just before a restore';

  @override
  String backupShowAll(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'Show all ($countString)';
  }

  @override
  String get backupManualGroup => 'Keep a copy or move to a new phone';

  @override
  String get fullBackupSub =>
      'One file for a new phone: everything encrypted with a recovery code';

  @override
  String get exportNotes => 'Export notes';

  @override
  String get exportSub =>
      'Notes as Markdown and JSON in a ZIP, readable without Nex. Cycle and module data are only in backups.';

  @override
  String get restoreFromFile => 'Restore or import from a file';

  @override
  String get restoreFromFileSub =>
      'A complete backup, a backup, or a Nex export (.zip)';

  @override
  String get fullBackupAndroidSub =>
      'Save an encrypted copy on this phone or in Google Drive';

  @override
  String get fullBackupAndroidHint =>
      'This encrypts your library, app settings, assistant history and service keys. Keep the recovery code separately to restore this file. In Android’s file picker, choose a folder on your phone or select Drive if it appears there.';

  @override
  String get backupChooseLocation => 'Choose where to save';

  @override
  String get backupSavedEncrypted =>
      'Encrypted backup saved. Keep your recovery code somewhere safe.';

  @override
  String get backupWrongRecoveryCode =>
      'Wrong recovery code, or this backup file is damaged. Check the code and try again.';

  @override
  String get backupRecoveryKeyHint =>
      'Enter the recovery code saved when this backup was created.';

  @override
  String get backupShowCode => 'Show code';

  @override
  String get backupHideCode => 'Hide code';

  @override
  String get backupDisconnectSyncTitle => 'Disconnect device sync first';

  @override
  String get backupDisconnectSyncBody =>
      'Restoring replaces the library on this phone. Disconnect device sync first so libraries don’t mix.';

  @override
  String get backupOpenDeviceSync => 'Open device sync';

  @override
  String get restoreAndroidSub =>
      'Choose a Nex backup or export from this phone or Google Drive';

  @override
  String get restoreFullBody =>
      'Replace the current library and settings with this backup? Nex keeps a safety copy of the current library on this device. If the file includes a private vault, Nex asks you to unlock the vault before replacing it.';

  @override
  String get backupReadFailed =>
      'Couldn’t read the selected file. Check your connection if the file is in Google Drive and try again.';

  @override
  String get backupReadStorage =>
      'Free up space on this phone to open the backup, then try again.';

  @override
  String get exportTitle => 'Backup & restore';

  @override
  String importDone(int added, int skipped) {
    final intl.NumberFormat addedNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String addedString = addedNumberFormat.format(added);
    final intl.NumberFormat skippedNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String skippedString = skippedNumberFormat.format(skipped);

    String _temp0 = intl.Intl.pluralLogic(
      added,
      locale: localeName,
      other: '$addedString notes added',
      one: '1 note added',
      zero: 'Nothing new to add',
    );
    String _temp1 = intl.Intl.pluralLogic(
      skipped,
      locale: localeName,
      other: '$skippedString already here',
      one: '1 already here',
      zero: '',
    );
    return '$_temp0 · $_temp1';
  }

  @override
  String get importFailed =>
      'That file could not be read as a Nex export. Your notes were not changed.';

  @override
  String get backupNow => 'Back up now';

  @override
  String get backupDone => 'Backed up';

  @override
  String get aiSection => 'Nex AI';

  @override
  String get aiNoTagSuggestions =>
      'No new tags to suggest for this note right now.';

  @override
  String get hide => 'Hide';

  @override
  String get catchUpTitle => 'Complete the search index';

  @override
  String get catchUpBody =>
      'Builds missing or outdated search vectors from text already saved in your notes, up to 25 notes per pass. Enable semantic search or related notes first. Audio transcription, image reading, summaries and tag suggestions are not run.';

  @override
  String get catchUpAction => 'Index existing notes';

  @override
  String catchUpDone(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString notes indexed',
      one: '1 note indexed',
      zero: 'No notes indexed in this pass',
    );
    return '$_temp0';
  }

  @override
  String noteOfType(String type) {
    return '$type note';
  }

  @override
  String tagListLabel(String tags) {
    return 'Tags: $tags';
  }

  @override
  String get accentColorLabel => 'Accent color';

  @override
  String get timeNow => 'now';

  @override
  String timeMinutesAgo(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '${countString}m';
  }

  @override
  String timeHoursAgo(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '${countString}h';
  }

  @override
  String timeDaysAgo(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '${countString}d';
  }

  @override
  String timeWeeksAgo(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '${countString}w';
  }

  @override
  String timeMonthsAgo(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '${countString}mo';
  }

  @override
  String timeYearsAgo(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '${countString}y';
  }

  @override
  String get captureFailedPermission =>
      'Nex was not allowed to use the camera or your photos. You can grant it in your device settings.';

  @override
  String get captureFailedStorage =>
      'There is no room left on this device for the file. Your existing notes were not changed.';

  @override
  String get captureFailedUnreadable =>
      'That file could not be read. If it lives in a cloud folder, open it once so the device has a copy.';

  @override
  String get photoEditFailed =>
      'The photo could not be edited. Nothing was changed — please try again.';

  @override
  String get retry => 'Try again';

  @override
  String get cropPhotoTitle => 'Crop photo';

  @override
  String get cropConfirm => 'Use photo';

  @override
  String get cropRotate => 'Rotate';

  @override
  String get cropFlip => 'Flip';

  @override
  String get annotateSize => 'Size';

  @override
  String get annotateRedo => 'Redo';

  @override
  String get annotateEditTextHint => 'Hold a label to change or remove it';

  @override
  String get annotateDelete => 'Remove';

  @override
  String get cropFree => 'Free';

  @override
  String get cropReset => 'Reset';

  @override
  String get moreActions => 'More actions';

  @override
  String get editPhotoFailed => 'The photo could not be opened or saved.';

  @override
  String get cropAnnotate => 'Draw or add text';

  @override
  String get cropCancel => 'Discard photo';

  @override
  String get annotateTitle => 'Draw or add text';

  @override
  String get annotateDraw => 'Draw';

  @override
  String get annotateText => 'Text';

  @override
  String get annotateTextHint => 'Type something…';

  @override
  String get annotateUndo => 'Undo';

  @override
  String get annotateClear => 'Clear all';

  @override
  String get annotateClearConfirm =>
      'Clear all drawings and text from this photo? This cannot be undone.';

  @override
  String get annotateDone => 'Done';

  @override
  String get annotateTapToPlaceText =>
      'Tap anywhere on the photo to place text';

  @override
  String get tagColor => 'Tag color';

  @override
  String get customColor => 'Custom';

  @override
  String get brightness => 'Brightness';

  @override
  String get noColor => 'No color';

  @override
  String get defaultColor => 'Default';

  @override
  String get recentColors => 'Recently used';

  @override
  String get color => 'Color';

  @override
  String get aiProvider => 'AI provider';

  @override
  String get aiProviderIntro =>
      'Choose where AI requests go. Test connection saves the exact settings you tested and finds out what the model can do. On-device features depend on the models downloaded to this phone.';

  @override
  String get apiKey => 'API key';

  @override
  String get baseUrl => 'Base URL';

  @override
  String get model => 'Model';

  @override
  String get modelChoiceHint =>
      'How good the assistant, the summary and everything else are depends entirely on the model you choose. Larger models are more accurate; small or free ones are cheaper and faster, but weaker — they summarise poorly and follow instructions loosely.';

  @override
  String get testConnection => 'Test connection';

  @override
  String get aiProviderNoneSubtitleLocal =>
      'Answers on this phone, from the model you downloaded.';

  @override
  String get aiProviderLocalNote =>
      'The model on your phone writes and reads text, so it covers the assistant, the daily recap and translation. It cannot hear a recording or read a photo — those still need a provider.';

  @override
  String get aiProviderNoneSubtitle => 'Runs on this device. No key needed.';

  @override
  String get aiProviderSaved => 'Provider saved.';

  @override
  String get aiKeyStorage =>
      'The key is kept in this device\'s own secure storage, not in the app\'s ordinary settings, and it is never sent anywhere except to the provider you chose.';

  @override
  String connectionOk(String model) {
    return 'Connected. Model $model answered.';
  }

  @override
  String get swipeNone => 'Nothing';

  @override
  String get intelligenceOff => 'Off';

  @override
  String get intelligenceMasterSubtitle =>
      'Let a provider read your notes to transcribe, summarise and suggest tags.';

  @override
  String get intelligenceOffBody =>
      'Everything stays on this device. No note is sent to any AI service, and no note leaves the app.';

  @override
  String get intelligenceConsentTitle => 'Turn on intelligence?';

  @override
  String get intelligenceConsentBody =>
      'Nex works fully offline. Turning this on is the one exception: the notes covered by the capabilities you enable are sent to the provider you choose, so it can answer.\n\nNothing is sent until you also choose a provider and enter its key. You can turn this off again at any time, and nothing already saved is affected.';

  @override
  String get intelligenceConsentAccept => 'Turn on';

  @override
  String get intelligenceQuietNote =>
      'Results are worked out quietly in the background and kept with the note. Nothing interrupts you — a summary or a suggested tag appears only when you open the note and ask for it.';

  @override
  String get chat => 'Chat';

  @override
  String get chatUnavailable =>
      'Local chat isn\'t available on this build yet.';

  @override
  String get transcriptionSubtitle =>
      'Turn audio into searchable text when you ask';

  @override
  String get ocrSubtitle =>
      'Describe a picture and read useful text when you ask';

  @override
  String get summarizationSubtitle => 'Condense a long note into one line';

  @override
  String get tagSuggestionsSubtitle =>
      'Propose tags — never applies them for you';

  @override
  String get semanticSearchSubtitle => 'Find notes by meaning, not just words';

  @override
  String get relatedNotesSubtitle =>
      'Show other notes that touch on the same thing';

  @override
  String get intelligenceOpen => 'Transcription, summaries, tags';

  @override
  String get aiDaySummaryTitle => 'Recap';

  @override
  String get aiDaySummaryByModel => 'Written by AI from your notes';

  @override
  String get aiDaySummarySemanticLabel => 'Today\'s summary';

  @override
  String get aiDaySummaryEmpty => 'Nothing to sum up yet.';

  @override
  String get aiDaySummaryPrevious => 'Previous recap';

  @override
  String get aiDaySummaryPreparing => 'Preparing your recap…';

  @override
  String get aiDaySummaryCollapse => 'Hide the summary';

  @override
  String get aiDaySummaryExpand => 'Show the summary';

  @override
  String get aiHeadlineRefresh => 'Hold for a new greeting';

  @override
  String get aiOutputLanguage => 'AI output language';

  @override
  String get aiOutputLanguageAuto => 'Match my notes';

  @override
  String get aiOutputLanguageEnglish => 'English';

  @override
  String get aiOutputLanguagePersian => 'Persian';

  @override
  String get onboardingNext => 'Next';

  @override
  String get onboardingSkip => 'Skip';

  @override
  String get onboardingBack => 'Back';

  @override
  String get onboardingStart => 'Start using Nex';

  @override
  String get onboardingWelcomeTitle => 'Welcome to Nex';

  @override
  String get onboardingWelcomeBody =>
      'One calm place for everything on your mind — written, spoken, photographed or shared from any app. No account, and nothing to set up first.';

  @override
  String get onboardingCaptureTitle => 'There is no Save button';

  @override
  String get onboardingCaptureBody =>
      'Type it, say it, photograph it or share it from another app. A note exists the moment it has something in it and lands on your timeline — as a list or a grid, by time, type or tag. Give it a reminder and it comes back when it matters.';

  @override
  String get onboardingSetupTitle => 'A few quick choices';

  @override
  String get onboardingSetupBody =>
      'All of these live in Settings afterwards, and none of them are permanent.';

  @override
  String get checklist => 'Checklist';

  @override
  String get link => 'Link';

  @override
  String get checklistHint => 'An item, one per line';

  @override
  String get linkHint => 'Paste a link — a line about it is welcome';

  @override
  String get duplicateLinkTitle => 'Link already saved';

  @override
  String get duplicateLinkBody => 'This exact link is already in your library.';

  @override
  String get duplicateLinkLater => 'Later';

  @override
  String get duplicateLinkDetailsBody =>
      'This link is already in your library. Save another copy to keep your new caption or reminder. Opening the existing note leaves that note unchanged and clears this capture.';

  @override
  String get duplicateLinkDiscardShare => 'Discard share';

  @override
  String get captureDiscardBody =>
      'This removes the draft and any unsaved attachments, then returns you Home.';

  @override
  String get captureDiscardBoth =>
      'Discard the recording and the text you typed, or just the recording?';

  @override
  String get captureDiscardVoiceOnly => 'Recording only';

  @override
  String get duplicateLinkDiscardDraft => 'Discard draft';

  @override
  String get duplicateLinkOpen => 'Open existing';

  @override
  String get duplicateLinkCopy => 'Save another copy';

  @override
  String get onlineLinkPreviews => 'Online link previews';

  @override
  String get onlineLinkPreviewsHint =>
      'Fetch titles and pictures from linked sites. Enabled by default. AI summaries use your Intelligence settings.';

  @override
  String get linkNotValid => 'That does not look like a link.';

  @override
  String get captureKindNote => 'Note';

  @override
  String get captureKinds => 'What you are capturing';

  @override
  String get captureRecording => 'Recording';

  @override
  String get linkKeptAsNote => 'That is not a link, so it stays a note.';

  @override
  String get captureFlickTitle => 'Flick the + button';

  @override
  String get captureFlickSubtitle =>
      'Flick + to one side to start something straight away, without the capture sheet. A tap still writes a note; holding still opens the assistant.';

  @override
  String get captureFlickLeft => 'Flick left';

  @override
  String get captureFlickRight => 'Flick right';

  @override
  String get captureFlickOff => 'Nothing';

  @override
  String get openLink => 'Open link';

  @override
  String get copyLink => 'Copy link';

  @override
  String checklistProgress(int done, int total) {
    final intl.NumberFormat doneNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String doneString = doneNumberFormat.format(done);
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return '$doneString of $totalString';
  }

  @override
  String get checklistAllDone => 'All done';

  @override
  String get chatGreeting => 'Ask about your notes';

  @override
  String get chatHint => 'Enter a prompt here';

  @override
  String get foreignImportTitle => 'Import notes';

  @override
  String get foreignImportSubtitle =>
      'From Google Keep, or any folder of .md and .txt files';

  @override
  String get foreignImportWorking => 'Reading your export…';

  @override
  String foreignImportDone(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString notes imported.',
      one: '1 note imported.',
      zero: 'No notes found in that file.',
    );
    return '$_temp0';
  }

  @override
  String get foreignImportUnreadable =>
      'Nex could not read that file. Pick the .zip you downloaded, or a .json, .md or .txt file.';

  @override
  String get localModelPause => 'Pause';

  @override
  String get localModelResume => 'Resume';

  @override
  String get localModelStop => 'Stop';

  @override
  String localModelPaused(String done, String total) {
    return 'Paused · $done of $total';
  }

  @override
  String localModelBytes(String done, String total) {
    return '$done of $total';
  }

  @override
  String get localModelLoading => 'Starting the model up…';

  @override
  String get localModelStopTitle => 'Stop the download?';

  @override
  String get localModelStopBody =>
      'What has downloaded so far is thrown away, and starting again begins from the beginning. Pause keeps it instead.';

  @override
  String get localModelManageInstalled => 'Downloaded and ready on this phone';

  @override
  String get localModelManageMissing =>
      'Not downloaded yet — the assistant needs it to work offline';

  @override
  String get localModelLoadFailed =>
      'The model is downloaded but would not start on this phone.';

  @override
  String get localModelLoadFailedDetail => 'What the runtime reported:';

  @override
  String get localModelTitle => 'On-device model';

  @override
  String get localModelExplained =>
      'Nex can run a language model on this phone, so chat works with no internet and nothing you type leaves the device. It is a large download and it stays on your phone until you remove it.';

  @override
  String get localModelQualityCaveat =>
      'A model on the phone is small, and it never reaches the quality of a cloud model: it does well with simple requests, but with complex questions or many notes it can get things wrong or leave things out.';

  @override
  String get localModelDeviceCaveat =>
      'It runs on this phone\'s own processor, so how well it works depends on the phone. On an older or slower device the replies come slowly, and on one short of memory the model may not start at all.';

  @override
  String localModelDownload(String size) {
    return 'Download · $size GB';
  }

  @override
  String get localModelDownloading => 'Downloading…';

  @override
  String localModelDownloadingPart(int index, int count) {
    final intl.NumberFormat indexNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String indexString = indexNumberFormat.format(index);
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'Downloading part $indexString of $countString';
  }

  @override
  String get localModelJoining =>
      'Putting the pieces together and checking them…';

  @override
  String get localModelKeepOpen =>
      'You can leave this screen — the download keeps going. Closing the app stops it, and it picks up where it left off.';

  @override
  String get localModelReady => 'The model is ready. Chat works offline now.';

  @override
  String get localModelFailed =>
      'That download did not finish. Try again — it carries on from where it stopped.';

  @override
  String localModelInstalled(String size) {
    return 'Installed · $size GB on this phone';
  }

  @override
  String get localModelDelete => 'Remove the model';

  @override
  String get localModelDeleteTitle => 'Remove the model?';

  @override
  String get localModelDeleteBody =>
      'Offline chat stops working until you download it again. Your notes are not affected.';

  @override
  String get localModelDeleted => 'The model was removed.';

  @override
  String get localModelLicenseTitle => 'Before you download';

  @override
  String get localModelLicenseRead => 'Read the full terms';

  @override
  String get localModelLicenseAccept => 'I have read and accept these terms';

  @override
  String get localModelBlockedPlatform =>
      'On-device chat runs on Android and iPhone. This build cannot use it.';

  @override
  String get localModelBlockedArchitecture =>
      'This phone\'s processor is not one the model runs on. It needs a 64-bit ARM device.';

  @override
  String localModelBlockedStorage(String size) {
    return 'There is not enough free space. The download needs about $size GB free while it installs.';
  }

  @override
  String get localModelBlockedUnpublished =>
      'No model is available to download in this version yet.';

  @override
  String get tourNext => 'Next';

  @override
  String get tourDone => 'Got it';

  @override
  String get tourSkip => 'Skip';

  @override
  String get tourCaptureTitle => 'Everything starts here';

  @override
  String get tourCaptureBody =>
      'Tap to write a note, or record, photograph and attach one. Hold it to ask the assistant instead.';

  @override
  String get tourSearchTitle => 'Find anything';

  @override
  String get tourSearchBody =>
      'Search by word, or by what a note meant. Try tag:work or type:link to narrow it down.';

  @override
  String get tourLibraryTitle => 'Tags and deleted notes';

  @override
  String get tourLibraryBody =>
      'Your tags live here, and so does anything you deleted — for a while.';

  @override
  String get tourSettingsTitle => 'Make it yours';

  @override
  String get tourSettingsBody =>
      'Your name, theme, language, backups, and the AI provider that writes your summaries.';

  @override
  String get translate => 'Translate';

  @override
  String get translateSaveAsNote => 'Keep as a note';

  @override
  String get translateSaved => 'Saved as a new note.';

  @override
  String get chatSpeak => 'Speak';

  @override
  String get chatTranscribing => 'Reading your recording…';

  @override
  String get chatVoiceDone => 'Done';

  @override
  String get chatTranscribeFailed => 'Nothing came back from that recording.';

  @override
  String get chatSend => 'Send';

  @override
  String get chatIncompleteReply =>
      'The response was interrupted. Your message is kept; try again.';

  @override
  String get chatFailed =>
      'No answer came back. Your message is kept; try again.';

  @override
  String get chatPromptSummarise => 'Summarise what I captured this week';

  @override
  String get chatPromptPlan => 'Turn my notes into a to-do list';

  @override
  String get chatPromptIdeas => 'Suggest what I might be forgetting';

  @override
  String get assistantActionDone => 'Done.';

  @override
  String assistantActionPartlyDone(int done, int total) {
    final intl.NumberFormat doneNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String doneString = doneNumberFormat.format(done);
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return '$doneString of $totalString changes were made before one failed. Check the notes before asking again.';
  }

  @override
  String get assistantActionFailed => 'That didn\'t work.';

  @override
  String get assistantConfirmCreate => 'Save this as a new note?';

  @override
  String get assistantConfirmEdit => 'Replace this note\'s text?';

  @override
  String get assistantConfirmDelete => 'Move this note to Recently Deleted?';

  @override
  String get assistantConfirmTags => 'Change this note\'s tags?';

  @override
  String get assistantApply => 'Do it';

  @override
  String chatAboutNote(String note) {
    return 'About: $note';
  }

  @override
  String get chatHistory => 'Conversations';

  @override
  String get chatHistoryEmpty => 'No saved conversations yet.';

  @override
  String get chatNewConversation => 'New conversation';

  @override
  String get chatClearHistoryBody =>
      'Delete every conversation? They cannot be brought back; your notes are not touched.';

  @override
  String get chatClearHistory => 'Delete all conversations';

  @override
  String get assistant => 'Assistant';

  @override
  String get assistantNeedsIntelligence =>
      'The assistant needs intelligence turned on.';

  @override
  String get assistantTurnOnIntelligence => 'Turn on';

  @override
  String get assistantSubtitle =>
      'Your profile, response style, and what it can see';

  @override
  String get assistantCreativity => 'Creativity';

  @override
  String get assistantCreativityPrecise => 'Precise';

  @override
  String get assistantCreativityBalanced => 'Balanced';

  @override
  String get assistantCreativityInventive => 'Inventive';

  @override
  String get assistantLength => 'Answer length';

  @override
  String get assistantLengthBrief => 'Brief';

  @override
  String get assistantLengthStandard => 'Standard';

  @override
  String get assistantLengthFull => 'Full';

  @override
  String get assistantUseTools => 'Let it see my tools';

  @override
  String get assistantUseToolsSubtitle =>
      'What your tools have coming up in the next two weeks goes with each question, so it can answer \"what\'s due this week?\". Money and health tools only as a count.';

  @override
  String get assistantScope => 'Stay in my notes';

  @override
  String get assistantScopeSubtitle =>
      'Off, it will answer anything — including things it is bad at.';

  @override
  String get assistantInstructionHint => 'Answer with a bit of humour';

  @override
  String get assistantInstructionSubtitle =>
      'Your own note to the assistant, sent with every question. It changes the tone, not what it is allowed to do.';

  @override
  String get assistantContext => 'Notes it can see';

  @override
  String get assistantContextSlow =>
      'Sending 100 notes or more makes every question slower — the model reads all of them before it answers. On the on-device model it is very noticeable.';

  @override
  String get assistantContextNone => 'None';

  @override
  String assistantContextCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'Last $countString';
  }

  @override
  String get askAboutNote => 'Ask';

  @override
  String get saveSearch => 'Save this search';

  @override
  String get savedSearches => 'Saved';

  @override
  String get savedViews => 'Saved views';

  @override
  String get saveView => 'Save view';

  @override
  String get saveViewNameHint => 'View name';

  @override
  String get renameViewTitle => 'Rename view';

  @override
  String viewSaved(String name) {
    return 'Saved “$name”';
  }

  @override
  String viewDeleted(String name) {
    return 'Removed “$name”';
  }

  @override
  String get viewOptions => 'View options';

  @override
  String savedViewsLimitReached(String limit) {
    return 'You already have $limit saved views. Delete one to save another.';
  }

  @override
  String get recentSearches => 'Recent';

  @override
  String get clearRecentSearches => 'Clear recent searches';

  @override
  String get pinToHome => 'Pin to home';

  @override
  String get unpinFromHome => 'Unpin from home';

  @override
  String get toolPinned => 'Pinned to the home screen';

  @override
  String get toolUnpinned => 'Removed from the home screen';

  @override
  String get toolsPinHint => 'Hold a tool to pin it to the home screen.';

  @override
  String get toolsMessages => 'Private saved messages';

  @override
  String get toolsMessagesHint => 'A private space for your words';

  @override
  String get assistantConfirmMerge => 'Combine these notes into one?';

  @override
  String get assistantConfirmThread => 'Add these notes to a thread?';

  @override
  String get assistantConfirmChecklist => 'Turn this into a checklist?';

  @override
  String get assistantConfirmCheck => 'Tick this item off?';

  @override
  String get assistantConfirmUncheck => 'Untick this item?';

  @override
  String get assistantConfirmCommitment => 'Set up this recurring item?';

  @override
  String get assistantConfirmCommitmentMet =>
      'Mark this done and roll it forward?';

  @override
  String get assistantConfirmCommitmentDelete => 'Remove this recurring item?';

  @override
  String get commitmentNotify => 'Remind me';

  @override
  String get commitmentNotifyOn => 'A notification when it falls due';

  @override
  String get commitmentNotifyOff => 'Only in the digest and on this screen';

  @override
  String get commitmentsTitle => 'Recurring';

  @override
  String get commitmentsEmpty =>
      'Nothing recurring yet.\nInsurance, rent, a tablet every eight hours.';

  @override
  String get commitmentAdd => 'Add a recurring item';

  @override
  String get commitmentEdit => 'Edit recurring item';

  @override
  String get commitmentDeleteTitle => 'Delete this recurring item?';

  @override
  String get commitmentPaused => 'paused';

  @override
  String get commitmentTitleLabel => 'What';

  @override
  String get commitmentTitleHint => 'Car insurance';

  @override
  String get commitmentEvery => 'How often';

  @override
  String get commitmentCount => 'Every';

  @override
  String get commitmentNextDue => 'Next time';

  @override
  String get commitmentLead => 'Tell me ahead of time';

  @override
  String get commitmentAuto => 'Automatic';

  @override
  String get commitmentLeadNone => 'When it is due';

  @override
  String get commitmentWindow => 'Only during these hours';

  @override
  String get commitmentWindowOff => 'Any hour, including while you sleep';

  @override
  String get commitmentWindowFrom => 'From';

  @override
  String get commitmentWindowTo => 'Until';

  @override
  String commitmentTally(int done, int total) {
    final intl.NumberFormat doneNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String doneString = doneNumberFormat.format(done);
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return '$doneString of $totalString today';
  }

  @override
  String commitmentDueIn(String span) {
    return 'due in $span';
  }

  @override
  String get commitmentDueNow => 'Due now';

  @override
  String get commitmentSnoozed => 'Snoozed';

  @override
  String commitmentOverdue(String span) {
    return '$span overdue';
  }

  @override
  String commitmentLeadAuto(String span) {
    return 'Automatic ($span)';
  }

  @override
  String cadenceHours(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'every $countString hours',
      one: 'every hour',
    );
    return '$_temp0';
  }

  @override
  String cadenceDays(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'every $countString days',
      one: 'every day',
    );
    return '$_temp0';
  }

  @override
  String cadenceWeeks(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'every $countString weeks',
      one: 'every week',
    );
    return '$_temp0';
  }

  @override
  String cadenceMonths(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'every $countString months',
      one: 'every month',
    );
    return '$_temp0';
  }

  @override
  String cadenceYears(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'every $countString years',
      one: 'every year',
    );
    return '$_temp0';
  }

  @override
  String spanMinutes(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString minutes',
      one: '1 minute',
    );
    return '$_temp0';
  }

  @override
  String spanHours(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString hours',
      one: '1 hour',
    );
    return '$_temp0';
  }

  @override
  String spanDays(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString days',
      one: '1 day',
    );
    return '$_temp0';
  }

  @override
  String get assistantConfirmSetting => 'Change this setting?';

  @override
  String get briefEnabled => 'Show the recap';

  @override
  String get briefEnabledOn => 'Written for you each day on the timeline.';

  @override
  String get briefEnabledOff =>
      'Off: no summary is written and nothing is sent to a provider for it.';

  @override
  String get briefTitle => 'Recap';

  @override
  String get briefSubtitle =>
      'The card above your notes. You choose what it is for.';

  @override
  String get briefStyleLabel => 'What it writes';

  @override
  String get briefStyleAssistant => 'Assistant';

  @override
  String get briefStyleAssistantAbout =>
      'The model reads your notes and writes the brief.';

  @override
  String get briefStyleBlended => 'Facts, plus one observation';

  @override
  String get briefStyleBlendedAbout =>
      'Nex states what is due, exactly. The model adds the one thing only the whole set shows.';

  @override
  String get briefStyleReport => 'Plain report';

  @override
  String get briefStyleReportAbout =>
      'What has slipped, what is due, what is half-done. Nothing is sent anywhere.';

  @override
  String get briefStylePlanner => 'Planner';

  @override
  String get briefStylePlannerAbout =>
      'The same facts, and one suggestion for what to do next — a suggestion only, nothing is changed.';

  @override
  String get briefStyleCustom => 'My own brief';

  @override
  String get briefStyleCustomAbout =>
      'You describe what you want it to tell you.';

  @override
  String get briefOffline => 'Works with no provider, no key and no signal.';

  @override
  String get briefNeedsAi =>
      'This one needs intelligence switched on. Plain report is the one that works without it.';

  @override
  String get briefInstructionLabel => 'What you want it to say';

  @override
  String get briefInstructionHint => 'Only what is overdue. No greeting.';

  @override
  String get briefLanguageShared =>
      'One setting, shared: it is also what the assistant answers in and what transcriptions and summaries come back in.';

  @override
  String get briefLengthLabel => 'How much of it';

  @override
  String briefLineOverdue(String title, String span) {
    return '$title — $span overdue';
  }

  @override
  String briefLineDue(String title, String span) {
    return '$title — due in $span';
  }

  @override
  String briefLineAt(String title, String when) {
    return '$title — $when';
  }

  @override
  String briefWhenToday(String time) {
    return 'today at $time';
  }

  @override
  String briefWhenTomorrow(String time) {
    return 'tomorrow at $time';
  }

  @override
  String briefWhenOn(String day, String time) {
    return '$day at $time';
  }

  @override
  String briefLineChecklist(String title, int remaining, int total) {
    final intl.NumberFormat remainingNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String remainingString = remainingNumberFormat.format(remaining);
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return '$title — $remainingString of $totalString left';
  }

  @override
  String get commitmentsAbout =>
      'Nex keeps the next date for each one, brings it up in the daily brief, and can send a notification before it falls due.';

  @override
  String get commitmentsOverdue => 'Overdue';

  @override
  String get commitmentsComingUp => 'Coming up';

  @override
  String get commitmentsRested => 'Paused';

  @override
  String commitmentsCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString recurring items',
      one: '1 recurring item',
    );
    return '$_temp0';
  }

  @override
  String get assistantConfirmRemind => 'Set this reminder?';

  @override
  String get assistantConfirmRemindClear => 'Stop this note reminding you?';

  @override
  String get assistantConfirmPin => 'Pin this note to the top?';

  @override
  String get assistantConfirmUnpin => 'Unpin this note?';

  @override
  String get assistantConfirmTitle => 'Give this note a title?';

  @override
  String get assistantConfirmTitleClear => 'Remove this note\'s title?';

  @override
  String get assistantConfirmRestore =>
      'Bring this note back from Recently Deleted?';

  @override
  String get assistantConfirmRenameTag =>
      'Rename this tag everywhere it is used?';

  @override
  String get assistantConfirmTagColor => 'Change this tag\'s colour?';

  @override
  String get remind => 'Remind';

  @override
  String get remindLater => 'In an hour';

  @override
  String get remindEvening => 'This evening';

  @override
  String get remindTomorrow => 'Tomorrow morning';

  @override
  String get remindNextWeek => 'Next week';

  @override
  String get remindPick => 'Pick a time…';

  @override
  String get remindClear => 'Remove reminder';

  @override
  String get scheduleTitle => 'Schedule note';

  @override
  String get scheduleInMonth => 'In a month';

  @override
  String get scheduleInYear => 'In a year';

  @override
  String scheduleActionToday(String time) {
    return 'Arrives today at $time';
  }

  @override
  String scheduleActionTomorrow(String time) {
    return 'Arrives tomorrow at $time';
  }

  @override
  String scheduleActionOn(String date, String time) {
    return 'Arrives on $date at $time';
  }

  @override
  String scheduleSet(String when) {
    return 'Scheduled — arrives $when';
  }

  @override
  String get scheduleFailed => 'This note could not be scheduled';

  @override
  String get scheduleHint => 'Hold ↑ to schedule it for later';

  @override
  String scheduledInDays(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'In $countString days',
      one: 'Tomorrow',
    );
    return '$_temp0';
  }

  @override
  String libraryScheduledCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString notes on their way',
      one: '1 note on its way',
      zero: 'Notes on their way',
    );
    return '$_temp0';
  }

  @override
  String get scheduledTitle => 'Scheduled';

  @override
  String get scheduledSubtitle => 'Notes on their way';

  @override
  String get scheduledEmpty =>
      'Nothing scheduled. While writing a note, hold the send button to have it arrive later.';

  @override
  String scheduledArrives(String when) {
    return 'Arrives $when';
  }

  @override
  String scheduledWritten(String when) {
    return 'Written $when';
  }

  @override
  String get scheduledSendNow => 'Deliver now';

  @override
  String get scheduledChangeTime => 'Change time';

  @override
  String get scheduledDiscard => 'Discard';

  @override
  String get scheduledDiscardConfirm =>
      'Discard this waiting note? It moves to Recently deleted, where it stays until the trash is emptied.';

  @override
  String get cycleStagePeriod => 'Period';

  @override
  String get cycleStageFollicular => 'Follicular phase';

  @override
  String get cycleStageFertile => 'Fertile window';

  @override
  String get cycleStageLuteal => 'Luteal phase';

  @override
  String cycleStageAbout(String stage, String day) {
    return '$stage · day $day';
  }

  @override
  String get cycleRingHint =>
      'Touch the ring to look at any day; touch the middle to come back to today.';

  @override
  String get cycleRingBack => 'Back to today';

  @override
  String get cycleTipTitle => 'For today';

  @override
  String get cycleTipPeriod1 =>
      'Warmth helps: a hot-water bottle on your lower belly or back can ease cramps.';

  @override
  String get cycleTipPeriod2 =>
      'Drink a little more water than usual and go easy on salt — it helps with bloating.';

  @override
  String get cycleTipPeriod3 =>
      'Iron-rich food — lentils, spinach, dates — makes up for what the period takes.';

  @override
  String get cycleTipPeriod4 =>
      'Rest is not a luxury these days. A slower day is a fine day.';

  @override
  String get cycleTipFollicular1 =>
      'Energy often climbs now — a good time to start something new.';

  @override
  String get cycleTipFollicular2 =>
      'Many feel sharper and more social in these days. Plan the busy things now.';

  @override
  String get cycleTipFollicular3 =>
      'A harder workout tends to feel easier in this phase.';

  @override
  String get cycleTipFollicular4 =>
      'Fresh vegetables and protein help the body build up again after the period.';

  @override
  String get cycleTipFertile1 =>
      'This is the most fertile part of the cycle, by the estimate.';

  @override
  String get cycleTipFertile2 =>
      'Some notice clearer, stretchy discharge or a slight ache on one side — both are common now.';

  @override
  String get cycleTipFertile3 =>
      'Confidence and energy often peak around ovulation. Enjoy it.';

  @override
  String get cycleTipFertile4 =>
      'Trying to conceive? These are the days that count most.';

  @override
  String get cycleTipLuteal1 =>
      'Cravings are common now. Complex carbs and a little dark chocolate are fine friends.';

  @override
  String get cycleTipLuteal2 =>
      'Feeling more sensitive is normal in these days. Be kind to yourself.';

  @override
  String get cycleTipLuteal3 =>
      'Magnesium-rich food — nuts, seeds, bananas — may ease tension before the period.';

  @override
  String get cycleTipLuteal4 =>
      'Lighter exercise — a walk, stretching, yoga — often feels best now.';

  @override
  String cycleEndCheck(String days) {
    return 'Has your period ended? It started $days days ago.';
  }

  @override
  String get cycleEndCheckYes => 'Yes, it ended';

  @override
  String get cycleEndCheckNo => 'Still going';

  @override
  String get cycleQuickMood => 'How do you feel today?';

  @override
  String get cycleTitle => 'Cycle';

  @override
  String get cycleSubtitle => 'Your cycle, kept on this phone';

  @override
  String get cycleWelcome => 'A few questions to begin';

  @override
  String get cycleWelcomeBody =>
      'Answer what you know; Nex learns the rest from what you log. Everything stays on this phone.';

  @override
  String get cycleAskLastStart => 'When did your last period start?';

  @override
  String get cycleAskPeriodLength => 'How many days does it usually last?';

  @override
  String get cycleAskCycleLength =>
      'How many days from one period to the next?';

  @override
  String get cycleDontKnow => 'I don\'t know';

  @override
  String get cyclePickDate => 'Pick a date';

  @override
  String cycleDays(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString days',
      one: '1 day',
    );
    return '$_temp0';
  }

  @override
  String get cycleBegin => 'Begin';

  @override
  String cycleDayOfPeriod(String day) {
    return 'Period, day $day';
  }

  @override
  String cyclePeriodDay(String day) {
    return 'Day $day of this period';
  }

  @override
  String cycleDaysUntil(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString days until your period',
      one: '1 day until your period',
    );
    return '$_temp0';
  }

  @override
  String get cycleDueToday => 'Your period may start today';

  @override
  String cycleLate(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString days late',
      one: '1 day late',
    );
    return '$_temp0';
  }

  @override
  String cycleDayOfCycle(String day) {
    return 'Day $day of your cycle';
  }

  @override
  String cycleLikelyBetween(String from, String to) {
    return 'Likely between $from and $to';
  }

  @override
  String get cycleForecastPaused =>
      'The expected range has passed. Calendar estimates will resume after you log the next start.';

  @override
  String get cycleStageUnknown => 'Timing uncertain';

  @override
  String get cycleConfidenceLow => 'Still learning your cycle';

  @override
  String get cycleConfidenceMedium => 'Getting to know your cycle';

  @override
  String get cycleConfidenceHigh => 'Based on your regular cycles';

  @override
  String get cycleFertileNow => 'Likely fertile days';

  @override
  String get cyclePeriodStarted => 'Period started';

  @override
  String get cyclePeriodEnded => 'Period ended';

  @override
  String get cycleAnotherDay => 'On another day?';

  @override
  String get cycleLogToday => 'Log today';

  @override
  String get cycleNothingLogged => 'Nothing noted yet';

  @override
  String get cycleDayToday => 'today';

  @override
  String get cycleDayOvulation => 'likely ovulation';

  @override
  String get cycleDayLogged => 'logged';

  @override
  String get cycleWriteFailed => 'Couldn’t save your changes. Try again.';

  @override
  String get cyclePeriodOverlap =>
      'Those dates overlap another period. Change them, or delete the other period first.';

  @override
  String get cycleLegendOvulation => 'Likely ovulation';

  @override
  String get cycleLegendPeriod => 'Period';

  @override
  String get cycleLegendPredicted => 'Expected';

  @override
  String get cycleLegendFertile => 'Fertile window';

  @override
  String get cycleInsights => 'Your averages';

  @override
  String get cycleLengthHistory => 'Recent cycle lengths';

  @override
  String get cycleAverageCycle => 'Cycle';

  @override
  String get cycleCyclesCounted => 'Cycles counted';

  @override
  String get cycleHistory => 'Past periods';

  @override
  String get cycleOngoing => 'ongoing';

  @override
  String get cycleEditPeriod => 'Edit period';

  @override
  String get cycleStart => 'Start';

  @override
  String get cycleEnd => 'End';

  @override
  String get cycleDeletePeriod => 'Delete this period';

  @override
  String get cycleDeletePeriodConfirm =>
      'This period will be removed from your history. This cannot be undone.';

  @override
  String get cycleDisclaimer =>
      'Predictions are estimates from your own history. Cycle is not a method of contraception and does not replace a doctor.';

  @override
  String get cyclePrivacy =>
      'Kept only on this phone and in your backups. Sent to an AI service only if you let the assistant read it.';

  @override
  String get cycleAlertLate =>
      'Your period is later than usual. Stress, travel and illness can all do this; if it goes on, or you might be pregnant, it is worth checking.';

  @override
  String get cycleAlertLongPeriod =>
      'This period has gone on for more than eight days. If it keeps on, or is very heavy, talk to a doctor.';

  @override
  String get cycleAlertShortCycle =>
      'Your last cycle was shorter than 21 days. One short cycle is common; if it happens often, mention it to a doctor.';

  @override
  String get cycleAlertLongCycle =>
      'Your last cycle was longer than 38 days. If your cycles stay this long, mention it to a doctor.';

  @override
  String get cycleAlertIrregular =>
      'Your cycles vary by more than a week, so predictions are wide. If this is new for you, a doctor can help.';

  @override
  String get cycleNotAdvice => 'This is not medical advice.';

  @override
  String get cycleFlow => 'Flow';

  @override
  String get cycleFlowNone => 'None';

  @override
  String get cycleFlowSpotting => 'Spotting';

  @override
  String get cycleFlowLight => 'Light';

  @override
  String get cycleFlowMedium => 'Medium';

  @override
  String get cycleFlowHeavy => 'Heavy';

  @override
  String get cycleMood => 'Mood';

  @override
  String get cycleMoodLow => 'Low';

  @override
  String get cycleMoodSensitive => 'Sensitive';

  @override
  String get cycleMoodCalm => 'Calm';

  @override
  String get cycleMoodGood => 'Good';

  @override
  String get cycleMoodGreat => 'Great';

  @override
  String get cycleEnergy => 'Energy';

  @override
  String get cycleSymptoms => 'Symptoms';

  @override
  String get cycleSymptomCramps => 'Cramps';

  @override
  String get cycleSymptomHeadache => 'Headache';

  @override
  String get cycleSymptomBackPain => 'Back pain';

  @override
  String get cycleSymptomBloating => 'Bloating';

  @override
  String get cycleSymptomBreastTenderness => 'Tender breasts';

  @override
  String get cycleSymptomAcne => 'Acne';

  @override
  String get cycleSymptomNausea => 'Nausea';

  @override
  String get cycleSymptomFatigue => 'Tiredness';

  @override
  String get cycleSymptomCravings => 'Cravings';

  @override
  String get cycleSymptomInsomnia => 'Poor sleep';

  @override
  String get cycleSymptomDizziness => 'Dizziness';

  @override
  String get cycleSymptomDischarge => 'Discharge';

  @override
  String get cyclePainRelief => 'Took pain relief';

  @override
  String get cycleIntimacy => 'Intimacy';

  @override
  String get cyclePillTaken => 'Took my pill';

  @override
  String get cycleNote => 'Note';

  @override
  String get cycleStartHere => 'Period started this day';

  @override
  String get cycleEndHere => 'Period ended this day';

  @override
  String get cycleSettings => 'Cycle settings';

  @override
  String get cycleReminders => 'Reminders';

  @override
  String get cycleRemindSoon => 'Two days before my period';

  @override
  String get cycleRemindLog => 'Each evening of my period, to log the day';

  @override
  String get cycleRemindPill => 'Daily pill';

  @override
  String get cycleRemindersHint =>
      'Notifications only say “Nex reminder”, never what they are about.';

  @override
  String get cycleTypicalLengths => 'Typical lengths';

  @override
  String get cycleDeleteAll => 'Delete all cycle data';

  @override
  String get cycleDeleteAllConfirm =>
      'Every period, every logged day and these settings are deleted from this phone, and the backups on this phone are replaced with one that does not hold them. Your notes are not touched. Copies you saved to a folder or shared are not changed. This cannot be undone.';

  @override
  String get cycleDeleted => 'Cycle data deleted';

  @override
  String get cycleNotifyTitle => 'Nex reminder';

  @override
  String get cycleNotifySoon => 'A reminder for the coming days';

  @override
  String get cycleNotifyLog => 'Time for today\'s check-in';

  @override
  String get cycleNotifyPill => 'Your daily reminder';

  @override
  String get cycleTurnOffTitle => 'Turn off Cycle?';

  @override
  String get cycleTurnOffBody =>
      'Its page and reminders will be gone. Keep your cycle data for when you turn it back on, or delete it now?';

  @override
  String get cycleTurnOffKeep => 'Keep data';

  @override
  String get cycleTurnOffDelete => 'Delete data';

  @override
  String get cycleMode => 'Mode';

  @override
  String get cycleModeNormal => 'Tracking my cycle';

  @override
  String get cycleModeConceive => 'Trying to conceive';

  @override
  String get cycleModePregnant => 'Pregnant';

  @override
  String get cycleModeBreastfeeding => 'Breastfeeding';

  @override
  String get cycleModeMenopause => 'Perimenopause or menopause';

  @override
  String get cycleModeNormalHint =>
      'Predictions, the fertile window and gentle alerts.';

  @override
  String get cycleModeConceiveHint =>
      'The fertile window and likely ovulation, front and centre.';

  @override
  String get cycleModePregnantHint =>
      'Weeks of pregnancy and the due date instead of predictions.';

  @override
  String get cycleModeOffHint =>
      'Predictions are off; you can still log periods and days.';

  @override
  String get cyclePredictionsOff =>
      'Predictions are off in this mode. Logging works as always.';

  @override
  String get cycleFertileToday => 'A likely fertile day';

  @override
  String cycleUntilFertile(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString days to your fertile window',
      one: '1 day to your fertile window',
    );
    return '$_temp0';
  }

  @override
  String cycleOvulationOn(String date) {
    return 'Likely ovulation: $date';
  }

  @override
  String cyclePregnancyWeek(String weeks, String days) {
    return 'Week $weeks, day $days';
  }

  @override
  String cycleDueDate(String date) {
    return 'Due date: $date';
  }

  @override
  String cycleTrimester(String n) {
    return 'Trimester $n';
  }

  @override
  String cycleDaysToGo(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString days to go',
      one: '1 day to go',
    );
    return '$_temp0';
  }

  @override
  String get cyclePregnancyStart => 'First day of the last period';

  @override
  String get cycleKnowDueDate => 'I know my due date';

  @override
  String get cyclePregnancyNote =>
      'Weeks are counted from the first day of your last period, the way doctors count them.';

  @override
  String get cyclePatterns => 'Patterns';

  @override
  String get cyclePatternsEmpty =>
      'Patterns appear here after a couple of cycles with symptoms logged.';

  @override
  String cyclePatternBefore(String symptom, String days) {
    return '$symptom: usually about $days before your period';
  }

  @override
  String cyclePatternDuring(String symptom) {
    return '$symptom: usually during your period';
  }

  @override
  String cyclePatternOvulation(String symptom) {
    return '$symptom: usually around ovulation';
  }

  @override
  String get cycleReport => 'Report for a doctor';

  @override
  String get cycleReportTitle => 'Cycle report';

  @override
  String cycleReportMade(String date) {
    return 'Made with Nex on $date';
  }

  @override
  String get cycleReportLmp => 'Last period started';

  @override
  String get cycleReportNext => 'Next period, likely';

  @override
  String get cycleReportPeriods => 'Recent periods';

  @override
  String get cycleReportCycleLength => 'Cycle length';

  @override
  String get cycleReportVariation => 'Variation';

  @override
  String get cycleReportSymptoms => 'Symptoms, last six months';

  @override
  String get cycleReportSave => 'Save PDF';

  @override
  String get cycleReportSaved => 'Report saved';

  @override
  String get cycleAssistantAccess => 'Let the assistant read Cycle';

  @override
  String get cycleAssistantAccessHint =>
      'When on, a summary of your cycle is sent to your AI provider only when you ask the assistant about it. Off by default.';

  @override
  String get cycleFertilitySigns => 'Fertility signs';

  @override
  String get cycleTemperature => 'Temperature on waking (°C)';

  @override
  String get cycleTemperatureHint => 'On waking, between 34 and 43 °C';

  @override
  String get cycleTemperatureInvalid =>
      'Enter a temperature between 34 and 43.';

  @override
  String get cycleOvulationTest => 'Ovulation test';

  @override
  String get cycleTestNegative => 'Negative';

  @override
  String get cycleTestPositive => 'Positive';

  @override
  String get cycleMucus => 'Cervical mucus';

  @override
  String get cycleMucusDry => 'Dry';

  @override
  String get cycleMucusSticky => 'Sticky';

  @override
  String get cycleMucusCreamy => 'Creamy';

  @override
  String get cycleMucusWatery => 'Watery';

  @override
  String get cycleMucusEggWhite => 'Egg white';

  @override
  String cyclePositiveTest(String date) {
    return 'Positive ovulation test on $date: ovulation is likely within a day or two.';
  }

  @override
  String get cycleBabyArrived => 'Has your baby arrived?';

  @override
  String get cycleBabyArrivedBody =>
      'Congratulations. Breastfeeding keeps logging without predictions; or go back to tracking your cycle.';

  @override
  String get cycleGreetingMorning => 'Good morning';

  @override
  String get cycleGreetingAfternoon => 'Good afternoon';

  @override
  String get cycleGreetingEvening => 'Good evening';

  @override
  String get cycleGreetingNight => 'A quiet night';

  @override
  String get cycleWhisperPeriod => 'Be gentle with yourself today.';

  @override
  String get cycleWhisperSoon =>
      'Your period is near; a little extra rest is a kindness.';

  @override
  String get cycleWhisperFertile =>
      'These are often the days your energy shines brightest.';

  @override
  String get cycleWhisperCalm =>
      'Every day of your cycle is part of your own rhythm.';

  @override
  String get cycleWhisperPregnant => 'Two heartbeats, one gentle rhythm.';

  @override
  String get cycleGentle => 'Gentle companion';

  @override
  String get cycleGentleHint =>
      'On the days that are often harder — just before and at the start of a period, or when you log feeling low, sensitive or in pain — the assistant answers more softly and patiently. It never brings up your cycle. Only a line about tone is sent to your AI provider, never your cycle data. Off by default.';

  @override
  String get cycleProfileAbout =>
      'Follows your menstrual cycle and predicts your next period and fertile days from your own history.\nLog how you feel and what you notice, and it shows you your body\'s patterns — and, if you like, the assistant becomes a gentler companion on harder days.\nEverything stays on this phone.';

  @override
  String get localModelChoose => 'Model';

  @override
  String get localModelOnPhone => 'On this phone';

  @override
  String localModelPartial(String size) {
    return '$size downloaded so far';
  }

  @override
  String localModelNoticeTitle(String model) {
    return 'Downloading $model';
  }

  @override
  String get chatLookedSearch => 'Searched your notes';

  @override
  String get chatLookedCycle => 'Read your Cycle summary';

  @override
  String get chatLookedThreads => 'Looked at your threads';

  @override
  String get chatLookedNotes => 'Read the notes asked about';

  @override
  String get chatLookedTags => 'Looked at your tags';

  @override
  String get chatLookedCommitments => 'Looked at your recurring items';

  @override
  String get chatLookedDeleted => 'Looked in Recently Deleted';

  @override
  String get searchModelTitle => 'On-device search';

  @override
  String get searchModelExplained =>
      'EmbeddingGemma 2 lets Nex find notes by what they mean, right on this phone — in search, in related notes, and when the assistant looks something up. It does not chat or write anything; it only finds. Nothing you write is sent anywhere for it, and it works with no internet.';

  @override
  String get searchModelReady =>
      'On-device search is ready. Your notes are being prepared for it in the background.';

  @override
  String get searchModelDeleteBody =>
      'Search by meaning goes back to your AI provider, if it offers it. Your notes are not affected.';

  @override
  String get searchModelRowOn => 'On — finds notes by meaning on this phone';

  @override
  String get searchModelRowOff => 'Find notes by meaning with no internet';

  @override
  String get localModelRetry => 'Try loading it again';

  @override
  String get remindTitle => 'Set a reminder';

  @override
  String get remindDayToday => 'Today';

  @override
  String get remindDayTomorrow => 'Tomorrow';

  @override
  String remindActionToday(String time) {
    return 'Remind today at $time';
  }

  @override
  String remindActionTomorrow(String time) {
    return 'Remind tomorrow at $time';
  }

  @override
  String remindActionOn(String date, String time) {
    return 'Remind on $date at $time';
  }

  @override
  String get remindPast => 'That moment has already gone by';

  @override
  String get nudgeTitle => 'Daily nudge';

  @override
  String get nudgeSubtitle => 'One notification a day, at a time you choose';

  @override
  String get nudgeMemoriesTitle => 'On this day';

  @override
  String get nudgeMemoriesSubtitle =>
      'On a day with nothing due, bring back a note you wrote on this date in an earlier year';

  @override
  String get nudgeTime => 'Time';

  @override
  String nudgeGreetingMorning(String name) {
    return 'Good morning, $name';
  }

  @override
  String nudgeGreetingDay(String name) {
    return 'Hello, $name';
  }

  @override
  String get nudgeGreetingPlain => 'Nex';

  @override
  String get localModelLicenseGloss =>
      'In short: the model belongs to its maker, it comes with its own terms, and downloading it means accepting them.';

  @override
  String timeMinutesShort(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '${countString}m';
  }

  @override
  String timeHoursShort(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '${countString}h';
  }

  @override
  String timeDaysShort(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '${countString}d';
  }

  @override
  String get remindOverdue => 'Overdue';

  @override
  String remindWhenToday(String time) {
    return 'Today at $time';
  }

  @override
  String remindWhenTomorrow(String time) {
    return 'Tomorrow at $time';
  }

  @override
  String remindWhenOn(String date, String time) {
    return '$date at $time';
  }

  @override
  String remindCurrent(String when) {
    return 'Set for $when';
  }

  @override
  String get swipeNoneHint => 'This edge does nothing';

  @override
  String get swipeDeleteHint => 'Move the note to Recently Deleted';

  @override
  String get swipeAddTagHint => 'Pick a tag for the note';

  @override
  String get swipePinHint => 'Keep the note at the top of the timeline';

  @override
  String get swipeRemindHint => 'Choose when it should come back';

  @override
  String get swipeShareHint => 'Send the note to another app';

  @override
  String get swipeAskHint => 'Open the assistant on this note';

  @override
  String get filePreviewTooLarge =>
      'Too large to show here — open it in another app.';

  @override
  String filePreviewUnreadable(String error) {
    return 'This file could not be read — $error';
  }

  @override
  String tableTruncated(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'Showing the first $countString rows.';
  }

  @override
  String get formatBold => 'Bold';

  @override
  String get formatItalic => 'Italic';

  @override
  String get formatMono => 'Mono';

  @override
  String get formatStrikethrough => 'Strikethrough';

  @override
  String get formatQuote => 'Quote';

  @override
  String get formatLink => 'Link';

  @override
  String get formatClear => 'Regular';

  @override
  String get documentTruncated =>
      'Only the start of this document is shown — open it in another app for the rest.';

  @override
  String get documentUnreadable => 'This document could not be shown here.';

  @override
  String get downloadStopped => 'Download stopped';

  @override
  String get resumeDownload => 'Resume';

  @override
  String get updateDownloadingTitle => 'Downloading update';

  @override
  String get updateReadyTitle => 'Update ready';

  @override
  String get updateReadyBody => 'Tap to install';

  @override
  String get expandCard => 'Show in full';

  @override
  String get collapseCard => 'Show two lines';

  @override
  String get guideTitle => 'How Nex works';

  @override
  String get guideSubtitle => 'Everything the app does, in one place';

  @override
  String get guideUnavailable => 'The guide could not be opened.';

  @override
  String get onboardingYoursTitle => 'It stays yours';

  @override
  String get onboardingYoursBody =>
      'No account and no server: your notes live on this phone and work offline. Lock the app with your fingerprint, keep passwords and cards in a private vault, and back up to a folder you choose — your keys and settings encrypted, your notes in files you can always open. No streaks, no nagging.';

  @override
  String get onboardingGuideTitle => 'Not sure where something is?';

  @override
  String get onboardingGuideBody =>
      'The guide walks through everything, and it is always in Settings.';

  @override
  String get onboardingGuideOpen => 'Read the guide';

  @override
  String get onboardingFindTitle => 'Find it again';

  @override
  String get onboardingFindBody =>
      'Search reads Persian the way it is typed — either form of a letter, the half-space, Persian or Latin digits — and offers the closest note when nothing matches. Tags, threads and pins are there for later, if you want them.';

  @override
  String get onboardingFindQuery => 'book';

  @override
  String get onboardingFindMatch => 'book';

  @override
  String get onboardingFindResultA =>
      'Borrow a book from the library on Saturday';

  @override
  String get onboardingFindResultB => 'Books to read this year';

  @override
  String get onboardingFindAi => 'AI is optional, and off by default';

  @override
  String get onboardingYoursOffline => 'Works offline';

  @override
  String get onboardingYoursLock => 'Fingerprint lock';

  @override
  String get onboardingYoursVault => 'Private vault';

  @override
  String get onboardingYoursBackup => 'Your own backups';

  @override
  String get onboardingSetupPreview => 'How Nex will greet you';

  @override
  String onboardingStep(int step, int total) {
    final intl.NumberFormat stepNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String stepString = stepNumberFormat.format(step);
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return 'Step $stepString of $totalString';
  }

  @override
  String get modulesSearchHint => 'Search modules…';

  @override
  String get modulesSearchEmpty =>
      'No matching modules. Try another name or keyword.';

  @override
  String get modulesTitle => 'Modules';

  @override
  String get modulesIntro =>
      'Tap a module for details. Add only what you need.';

  @override
  String get modulesWorkspace => 'Nex workspace';

  @override
  String get modulesTagline =>
      'Keep what you use close. Find the rest when you need it.';

  @override
  String get modulesMine => 'My modules';

  @override
  String get modulesExplore => 'Explore';

  @override
  String get modulesShelfTitle => 'Your shelf';

  @override
  String get modulesDetailMode => 'My details';

  @override
  String get modulesCompactMode => 'Compact';

  @override
  String get modulesDetailIntro => 'A snapshot of what’s in your modules.';

  @override
  String get modulesShelfHint => 'Tap a module to open its preview.';

  @override
  String get modulesLocalFacts => 'These details come from your device.';

  @override
  String get modulesMoreTools => 'Find more tools';

  @override
  String get modulesBrowse => 'Browse the collection';

  @override
  String get modulesDiscover => 'Discover modules';

  @override
  String get modulesDiscoverHint =>
      'Add only the tools you want in your workspace.';

  @override
  String get chatDeleteOne => 'Delete this conversation?';

  @override
  String get chatDeleteWarning => 'This cannot be undone.';

  @override
  String get modulesResults => 'Results across all modules';

  @override
  String get replaceValuesTitle => 'Replace current values?';

  @override
  String get replaceValuesAction => 'Replace';

  @override
  String get enterName => 'Enter a name.';

  @override
  String removePendingTag(String name) {
    return 'Remove $name from the selection';
  }

  @override
  String get modulesSettingsIntro =>
      'Manage your shelf and the shortcuts above your notes.';

  @override
  String get modulesSettingsLabel => 'Module settings';

  @override
  String get modulesArrangePin => 'Arrange & pin';

  @override
  String get modulesNoPins => 'No pinned module shortcuts yet.';

  @override
  String modulesRecordLabel(String module) {
    String _temp0 = intl.Intl.selectLogic(module, {
      'parking': 'Parking sessions',
      'maintenance': 'Assets tracked',
      'occasions': 'Saved occasions',
      'warranty': 'Saved warranties',
      'expenses': 'Transactions recorded',
      'cycle': 'Periods recorded',
      'other': 'Saved records',
    });
    return '$_temp0';
  }

  @override
  String get modulesGripHelp =>
      'Drag by the grip. With a keyboard, use the up and down arrow keys.';

  @override
  String get modulesAdded => 'Added';

  @override
  String get modulesAvailable => 'Available';

  @override
  String get moduleAdd => 'Add';

  @override
  String get moduleOpen => 'Open';

  @override
  String get moduleRemove => 'Remove';

  @override
  String get modulesManage => 'Add modules';

  @override
  String get modulesManageHint => 'Extra features, only if you want them';

  @override
  String get modulesMore =>
      'Each one stays out of the app until you add it, and leaves when you remove it.';

  @override
  String get modulesEmpty => 'Nothing added yet';

  @override
  String get moduleCyclePointPredict => 'Predicts your next period';

  @override
  String get moduleCyclePointLog => 'Daily log and patterns';

  @override
  String get moduleCyclePointModes => 'Pregnancy and more';

  @override
  String get moduleCyclePointPrivate => 'Only on this phone';

  @override
  String get cycleInModules => 'In Modules';

  @override
  String moduleRemoveTitle(String name) {
    return 'Remove $name?';
  }

  @override
  String get moduleRemoveBody =>
      'Its records can stay on this phone, ready if you add it again, or be deleted now.';

  @override
  String get moduleRemoveKeep => 'Remove, keep data';

  @override
  String get moduleRemoveDelete => 'Remove and delete';

  @override
  String get moduleStepPrepare => 'Preparing';

  @override
  String get moduleStepSetUp => 'Setting up';

  @override
  String get moduleStepAddToTools => 'Adding to Modules';

  @override
  String get moduleStepRemoveFromTools => 'Removing from Modules';

  @override
  String get moduleStepTidy => 'Tidying up';

  @override
  String moduleAddedBanner(String name) {
    return '$name is in Modules now';
  }

  @override
  String get moduleNotificationUnavailable =>
      'This module is currently unavailable or switched off.';

  @override
  String get moduleNotificationItemMissing =>
      'This item was removed or archived. Opening its module.';

  @override
  String moduleRemovedBanner(String name) {
    return '$name removed';
  }

  @override
  String get modulesComing => 'On the way';

  @override
  String get moduleStageSoon => 'Soon';

  @override
  String get moduleStagePlanned => 'Planned';

  @override
  String get modulesSuggest => 'Have an idea for a module? Tell us';

  @override
  String get moduleIdeaTitle => 'An idea for a module';

  @override
  String get moduleIdeaLead =>
      'What would you add to Nex? A sentence or two is enough: what it is for, and who it would help.';

  @override
  String get moduleIdeaHint =>
      'For example: a shelf for warranty cards, with a reminder a month before each one runs out';

  @override
  String get moduleIdeaSend => 'Send the idea';

  @override
  String get planSmokeFreeTitle => 'Smoke-free';

  @override
  String get planSmokeFreeAbout =>
      'Counts the days, the cigarettes not smoked and the money kept. A craving logged in one tap, what sets them off, and what your body gets back along the way.';

  @override
  String get planGoldTitle => 'Gold check';

  @override
  String get planGoldAbout =>
      'Before you pay, what the piece should cost: weight, karat and the day\'s price, with the making charge, the seller\'s profit and the tax worked out the way the invoice should show them. Each piece\'s receipt kept for the day you sell.';

  @override
  String get planParkingTitle => 'Where I parked';

  @override
  String get planParkingAbout =>
      'One tap saves where the car is: the spot on a map, the floor and pillar, a photo and a note. A reminder before the parking time runs out.';

  @override
  String get planTelegramTitle => 'Telegram bridge';

  @override
  String get planDeviceInfoTitle => 'My Device';

  @override
  String get planDeviceInfoAbout =>
      'See your phone’s model, Android version, battery level, and available storage in one place.';

  @override
  String get planExerciseAbout =>
      'Desk movement breaks for long workdays, with gentle shoulder and wrist stretches and short walks.';

  @override
  String get planExerciseTitle => 'Exercise';

  @override
  String get planMeditationAbout =>
      'Short guided sessions for taking a quiet break or resetting your focus.';

  @override
  String get planMeditationTitle => 'Meditation';

  @override
  String get planTelegramAbout =>
      'Forward a message to your own Telegram bot and it lands in Nex as a note. Your bot and your token, read straight from this phone, with no server of ours in between.';

  @override
  String get planChequeManagerTitle => 'Cheque manager';

  @override
  String get planChequeManagerAbout =>
      'Track incoming and outgoing cheques, due dates and collection status, with Persian-calendar dates and reminders tailored to the Iranian market.';

  @override
  String get planLanguageLearningTitle => 'Language learning';

  @override
  String get planLanguageLearningAbout =>
      'Learn and review a language through short lessons and exercises, learning cards on the home screen and interactive notification reminders.';

  @override
  String get planPromptStudioTitle => 'Prompt Studio';

  @override
  String get planPromptStudioAbout =>
      'Write what you want in plain words, and Nex turns it into a clear, complete prompt for any AI: the role, the context, the steps and the shape of the answer. Keep the ones that work as notes. It uses your own AI provider.';

  @override
  String get planWordsTitle => 'Word by word';

  @override
  String get planWordsAbout =>
      'Save words and phrases from whatever you read, then review a few at a time, spaced so they stay. Your own notes become the lesson.';

  @override
  String get planMedicineTitle => 'Medicine cabinet';

  @override
  String get planMedicineAbout =>
      'What you take and when, a gentle reminder for each dose, and the boxes in the cupboard with their expiry dates.';

  @override
  String get planWarrantyTitle => 'Warranties';

  @override
  String get planWarrantyAbout =>
      'The receipt and the warranty card of everything you buy, in a photo, and a reminder before the warranty ends, while a call still costs nothing.';

  @override
  String get planLentTitle => 'Lent & borrowed';

  @override
  String get planLentAbout =>
      'Who owes you and whom you owe, money or things, with a quiet reminder on the day it was due back.';

  @override
  String get planHabitsTitle => 'Habits';

  @override
  String get planHabitsAbout =>
      'The small things you want to keep doing, ticked off in a tap, with streaks that forgive a missed day.';

  @override
  String get addLink => 'Add link';

  @override
  String get linkAddress => 'Address';

  @override
  String remindSetIn(String when) {
    return 'Reminder set — $when from now';
  }

  @override
  String remindInDays(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString days',
      one: '1 day',
    );
    return '$_temp0';
  }

  @override
  String remindInHours(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString hours',
      one: '1 hour',
    );
    return '$_temp0';
  }

  @override
  String remindInMinutes(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString minutes',
      one: '1 minute',
    );
    return '$_temp0';
  }

  @override
  String get remindNotScheduled =>
      'That time was saved on the note, but this phone would not take the alarm.';

  @override
  String get remindDenied => 'Nex needs permission to send notifications.';

  @override
  String get micDenied =>
      'Nex needs permission to use the microphone. You can grant it in your device\'s app settings.';

  @override
  String get searchFailed => 'That search could not be run.';

  @override
  String get cycleStepFewer => 'One day fewer';

  @override
  String get cycleStepMore => 'One day more';

  @override
  String get assistantHoldHint => 'Hold + for the assistant';

  @override
  String get gotIt => 'Got it';

  @override
  String get aiAnalyzeVideo => 'Analyze video';

  @override
  String get aiVideoFailed =>
      'Couldn\'t reach Gemini to analyze this video. Check the connection and try again.';

  @override
  String get summarizeFailed => 'No summary came back for this note.';

  @override
  String get unsavedChanges => 'Discard unsaved changes?';

  @override
  String get keepEditing => 'Keep editing';

  @override
  String checklistItemCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString items',
      one: '1 item',
    );
    return '$_temp0';
  }

  @override
  String annotateColor(String color) {
    String _temp0 = intl.Intl.selectLogic(color, {
      'white': 'White',
      'black': 'Black',
      'red': 'Red',
      'yellow': 'Yellow',
      'green': 'Green',
      'blue': 'Blue',
      'other': 'Color',
    });
    return '$_temp0';
  }

  @override
  String get annotateStrokeWidth => 'Stroke width';

  @override
  String get playAudio => 'Play audio';

  @override
  String get pauseAudio => 'Pause audio';

  @override
  String get convertToMarkdown => 'Convert to MD';

  @override
  String get convertToNote => 'Convert to note';

  @override
  String get markdownConvertFailed =>
      'Could not convert this file. The original is still safe. Markdown files must be UTF-8 and at most 16 MB.';

  @override
  String get fullBackupTitle => 'Complete device backup';

  @override
  String get fullBackupPrivateHint =>
      'Encrypts your library, settings and API keys with this recovery code. Save the code separately: without it this backup cannot be restored. This backup can replace your current library.';

  @override
  String get backupKeySaved => 'I saved the recovery code somewhere safe';

  @override
  String get backupIncludeModel =>
      'Include downloaded offline model (about 2.6 GB)';

  @override
  String get backupRecoveryKey => 'Enter the recovery code';

  @override
  String get toolsTitle => 'Private vault';

  @override
  String get vaultDockLabel => 'Vault';

  @override
  String get toolsPrivateHint => 'Separate from notes, search and AI.';

  @override
  String get vaultPasswords => 'Passwords';

  @override
  String get vaultPasswordsHint => 'Accounts, passwords and Chrome CSV import.';

  @override
  String get vaultCards => 'Bank cards';

  @override
  String get vaultCardsHint => 'Card details and IBAN, ready to copy.';

  @override
  String get vaultLocked => 'Your vault is locked';

  @override
  String get vaultUnlockHint =>
      'Use your device fingerprint or screen lock to open this private space.';

  @override
  String get vaultUnlock => 'Unlock vault';

  @override
  String get vaultAuthReason => 'Verify your identity to open the Nex vault';

  @override
  String get vaultUnavailable =>
      'Unlock was not completed. Set up a screen lock if needed, then try again.';

  @override
  String get vaultError =>
      'Could not access the vault. Your stored data has not been reset.';

  @override
  String get vaultLock => 'Lock vault';

  @override
  String get vaultSearch => 'Find in this vault';

  @override
  String get vaultEmpty => 'Keep your first item here';

  @override
  String get vaultEmptyHint =>
      'Add an item to keep its details private and easy to copy.';

  @override
  String get vaultAddPassword => 'Add password';

  @override
  String get vaultAddCard => 'Add bank card';

  @override
  String get vaultFavorites => 'Favorites';

  @override
  String get vaultFavorite => 'Favorite';

  @override
  String get vaultNoResults => 'No matching items';

  @override
  String get vaultTitleField => 'Name';

  @override
  String get vaultLogin => 'Username or email';

  @override
  String get vaultPassword => 'Password';

  @override
  String get vaultWebsite => 'Website';

  @override
  String get vaultNotes => 'Private notes';

  @override
  String get vaultBank => 'Bank';

  @override
  String get vaultHolder => 'Cardholder';

  @override
  String get vaultNumber => 'Card number';

  @override
  String get vaultExpiry => 'Expiry as printed (MM/YY)';

  @override
  String get vaultCvv2 => 'CVV2';

  @override
  String get vaultInvalidCvv2 => 'CVV2 is 3 or 4 digits';

  @override
  String get vaultIban => 'IBAN';

  @override
  String get vaultAccount => 'Account number';

  @override
  String get vaultRequired => 'This field is required';

  @override
  String get vaultInvalidCard => 'A card number has 12 to 19 digits';

  @override
  String get vaultInvalidIban => 'Check the IBAN';

  @override
  String get vaultInvalidExpiry =>
      'Use a month from 01 to 12 and a 2- or 4-digit year';

  @override
  String get vaultShow => 'Reveal';

  @override
  String get vaultHide => 'Hide';

  @override
  String get vaultCopied => 'Copied';

  @override
  String get vaultCopyFailed => 'Could not copy. Try again.';

  @override
  String get vaultGenerate => 'Generate a new password';

  @override
  String get vaultSymbols => 'Include symbols';

  @override
  String get vaultLength => 'Length';

  @override
  String get vaultEdit => 'Edit item';

  @override
  String get vaultSave => 'Save securely';

  @override
  String get vaultDiscard => 'Discard draft';

  @override
  String get vaultResume => 'Continue unfinished edit';

  @override
  String get vaultDelete => 'Delete item';

  @override
  String get vaultDeleteHint => 'This removes the item from this vault.';

  @override
  String get vaultDeleteConfirm => 'Delete permanently';

  @override
  String get vaultBackupHint =>
      'For a transferable copy, select Include vault in Complete app backup and keep its recovery code separately.';

  @override
  String get vaultPinShortcutHint =>
      'Touch and hold a card to add a shortcut to the Nex home screen.';

  @override
  String get vaultPrivacyHint =>
      'Vaults are encrypted on this device. One unlock opens every private tool; they lock after 2 minutes without activity, even while you are in another app. Leaving the app always hides their contents.';

  @override
  String get vaultEditHint =>
      'Unfinished edits are kept as an encrypted draft.';

  @override
  String get backupIncludeVault =>
      'Include private vault (requires device authentication)';

  @override
  String get vaultRestoreAuth =>
      'Verify your identity before restoring this complete backup';

  @override
  String get assistantGeneralKnowledge =>
      'From general knowledge, not your notes';

  @override
  String get assistantOpenSource => 'Open this note';

  @override
  String get threads => 'Threads';

  @override
  String get threadsSubtitle =>
      'Notes about the same thing, gathered without moving them';

  @override
  String get threadsEmpty =>
      'No threads yet. When a new note clearly continues an earlier one, Nex offers to gather them — or add a note to a thread from its details.';

  @override
  String get threadNew => 'New thread';

  @override
  String get threadName => 'Thread name';

  @override
  String get threadRename => 'Rename';

  @override
  String get threadDelete => 'Delete thread';

  @override
  String get threadDeleteBody =>
      'The thread goes; its notes stay exactly where they are.';

  @override
  String get threadRemoveNote => 'Remove from thread';

  @override
  String threadNoteCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString notes',
      one: '1 note',
    );
    return '$_temp0';
  }

  @override
  String get threadEmpty => 'No notes in this thread any more.';

  @override
  String threadSuggestJoin(String name) {
    return 'Continues “$name”?';
  }

  @override
  String threadSuggestStart(String name) {
    return 'Start a thread “$name”?';
  }

  @override
  String get threadSuggestAdd => 'Add';

  @override
  String get threadSuggestStartAction => 'Start';

  @override
  String threadAdded(String name) {
    return 'Added to “$name”';
  }

  @override
  String get threadSuggestions => 'Suggest threads after a capture';

  @override
  String get threadSuggestionsSubtitle =>
      'Only when a new note clearly continues an earlier one. Nothing is added without a tap.';

  @override
  String get searchByMeaning => 'Found by meaning';

  @override
  String get splashTagline => 'One mind. A thousand connections.';

  @override
  String get cameraClose => 'Close camera';

  @override
  String get cameraShutter => 'Take photo';

  @override
  String get cameraOptions => 'Camera options';

  @override
  String get cameraSwitch => 'Switch camera';

  @override
  String get cameraFlashOff => 'Flash off';

  @override
  String get cameraFlashAuto => 'Flash auto';

  @override
  String get cameraFlashOn => 'Flash on';

  @override
  String get cameraUnavailable =>
      'Nex can\'t open the camera. Allow camera access for Nex in Android settings, or use the phone\'s camera app.';

  @override
  String get cameraUseSystem => 'Use the camera app';

  @override
  String get cameraStarting => 'Turning the camera on…';

  @override
  String get cameraHoldForVideo => 'Hold the shutter to record a video';

  @override
  String get cameraRecordVideo => 'Record a video';

  @override
  String get cameraGallery => 'Photos and videos';

  @override
  String get cameraStopRecording => 'Stop recording';

  @override
  String cameraRecordingElapsed(Object elapsed) {
    return 'Recording, $elapsed';
  }

  @override
  String get cameraSilentVideo =>
      'Recording without sound — the microphone is off';

  @override
  String get cameraVideoTooShort => 'Hold a little longer to record';

  @override
  String get cameraVideoTooLarge => 'That clip is too large to keep';

  @override
  String get disclosuresTitle => 'What left this device';

  @override
  String get disclosuresRow => 'Every request Nex made to an AI provider';

  @override
  String get disclosuresIntro =>
      'Each time Nex sent something to an AI provider: which one, what for, what kind of content and from which notes. This record stays on this phone, is never uploaded and is not part of any backup. An offline model sends nothing and never appears here.';

  @override
  String get disclosuresEmpty => 'Nothing has left this device.';

  @override
  String get disclosuresClear => 'Clear record';

  @override
  String get disclosuresClearBody =>
      'Delete this record of what was sent? What was already sent is not affected.';

  @override
  String disclosuresFromNotes(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'From $countString notes',
      one: 'From 1 note',
    );
    return '$_temp0';
  }

  @override
  String disclosuresNotesGone(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString notes have since been deleted.',
      one: '1 note has since been deleted.',
    );
    return '$_temp0';
  }

  @override
  String get disclosureChat => 'Assistant question';

  @override
  String get disclosureTags => 'Tag suggestions';

  @override
  String get disclosureSummary => 'Note summary';

  @override
  String get disclosureDailySummary => 'Recap';

  @override
  String get disclosureGreeting => 'Greeting';

  @override
  String get disclosureTranslation => 'Translation';

  @override
  String get disclosureRewrite => 'Rewrite';

  @override
  String get disclosureTranscription => 'Voice transcription';

  @override
  String get disclosurePhotoText => 'Text in a photo';

  @override
  String get disclosureSearchIndex => 'Search by meaning';

  @override
  String get disclosureConnectionTest => 'Connection test';

  @override
  String get disclosureOther => 'Other request';

  @override
  String get disclosureText => 'text';

  @override
  String get disclosureFileText => 'file';

  @override
  String get disclosureImage => 'image';

  @override
  String get disclosureAudio => 'audio';

  @override
  String get backupFolderTitle => 'Automatic copy to a folder';

  @override
  String get backupFolderExplained =>
      'Once a day while Nex is open, an encrypted complete backup — notes, media, settings and service keys, never the private vault — goes into a folder you choose: on this phone, or one that Google Drive, Nextcloud or Syncthing offers in the picker. The newest three are kept. Everything in it is locked with your recovery code.';

  @override
  String get backupFolderChoose => 'Choose folder';

  @override
  String get backupFolderKeyHint =>
      'Every automatic copy is encrypted with this recovery code. Keep it somewhere other than this phone: without it a copy cannot be restored.';

  @override
  String backupFolderStatus(String folder, String when) {
    return '$folder · last copy $when';
  }

  @override
  String backupFolderNever(String folder) {
    return '$folder · no copy yet';
  }

  @override
  String get backupFolderFailed =>
      'The last copy did not reach the folder. Check that it is still available, or choose it again.';

  @override
  String get backupFolderCopyNow => 'Copy now';

  @override
  String get backupFolderShowKey => 'Recovery code';

  @override
  String get backupFolderStop => 'Stop copying';

  @override
  String get backupFolderStopBody =>
      'Stop the automatic copies? The copies already in the folder stay there.';

  @override
  String get backupFolderCopied => 'Copied to the folder';

  @override
  String get backupFolderCopyFailed => 'Could not copy to the folder';

  @override
  String get metricsTitle => 'Speed and reliability';

  @override
  String get metricsRowOn => 'Measuring on this device';

  @override
  String get metricsRowOff => 'Off';

  @override
  String get metricsSwitch => 'Measure on this device';

  @override
  String get metricsIntro =>
      'Nex can time how fast it opens, how long a capture takes from opening to saved, and how long a search takes to find the note you open. The numbers stay on this phone: they are never sent, never backed up, and never include your notes or what you searched for. Turning this off deletes them.';

  @override
  String get metricsEmpty =>
      'Nothing measured yet. Use Nex as usual and come back later.';

  @override
  String get metricsLaunch => 'Opening, to your library';

  @override
  String get metricsTimeline => 'Opening, to your notes on screen';

  @override
  String get metricsTimelineHint =>
      'Includes the opening animation, which plays only the first time a new version opens';

  @override
  String get metricsCapture => 'Capture, from opening to saved';

  @override
  String get metricsSearch => 'Search, to opening a note';

  @override
  String metricsValue(String median, String slow) {
    return 'Usually $median · slowest $slow';
  }

  @override
  String metricsCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString times',
      one: '1 time',
    );
    return '$_temp0';
  }

  @override
  String get metricsNoData => 'Not measured yet';

  @override
  String get metricsSessions => 'Captures without an error';

  @override
  String metricsSessionsValue(String clean, String total) {
    return '$clean of $total sessions with a capture';
  }

  @override
  String metricsMs(String value) {
    return '$value ms';
  }

  @override
  String metricsSeconds(String value) {
    return '$value s';
  }

  @override
  String get metricsFootnote =>
      'Timed from Nex\'s own code starting, on cold starts only. \"Slowest\" is the slowest one in ten.';

  @override
  String get feedbackAttachMetrics => 'Attach my speed measurements';

  @override
  String get feedbackAttachMetricsHint =>
      'Timings and counts only — nothing from your notes. Shown below before sending.';

  @override
  String get backupFolderFailedCode =>
      'The recovery code for this folder is missing. Choose the folder again to make a new one.';

  @override
  String get backupFolderFailedAccess =>
      'Nex no longer has access to this folder. Choose it again.';

  @override
  String backupFolderFailedBackup(String detail) {
    return 'The backup could not be made ($detail).';
  }

  @override
  String backupFolderFailedWrite(String detail) {
    return 'The folder\'s app did not accept the file ($detail). Try again, or choose a folder on this phone.';
  }

  @override
  String get cardDensity => 'Card size';

  @override
  String get timelineView => 'View';

  @override
  String get timelineViewList => 'List';

  @override
  String get timelineViewGrid => 'Grid';

  @override
  String get cardDensityCompact => 'Compact';

  @override
  String get cardDensityStandard => 'Standard';

  @override
  String get cardDensityReadable => 'Easier to read';

  @override
  String get selectNotes => 'Select';

  @override
  String selectionCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString selected',
      one: '1 selected',
    );
    return '$_temp0';
  }

  @override
  String get selectionClose => 'Stop selecting';

  @override
  String selectionCopied(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Copied $countString notes',
      one: 'Copied 1 note',
    );
    return '$_temp0';
  }

  @override
  String selectionTagged(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Tagged $countString notes',
      one: 'Tagged 1 note',
    );
    return '$_temp0';
  }

  @override
  String selectionPinned(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Pinned $countString notes',
      one: 'Pinned 1 note',
    );
    return '$_temp0';
  }

  @override
  String selectionUnpinned(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Unpinned $countString notes',
      one: 'Unpinned 1 note',
    );
    return '$_temp0';
  }

  @override
  String get recoveryCodeCopy => 'Copy the recovery code';

  @override
  String get assistantSettingPalette => 'Colour palette';

  @override
  String get assistantValueOn => 'On';

  @override
  String get assistantValueOff => 'Off';

  @override
  String get assistantReminderPast =>
      'this time has passed, so it will not ring';

  @override
  String get assistantReminderPastFailed =>
      'That time has already passed, so no reminder was set. Ask again with a time still ahead.';

  @override
  String assistantMoreNotes(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'and $countString more',
      one: 'and 1 more',
    );
    return '$_temp0';
  }

  @override
  String get assistantConfirmSearch => 'Search your notes for this?';

  @override
  String get assistantConfirmDeleted =>
      'Read up to 30 recently deleted notes for this answer?';

  @override
  String get assistantConfirmCommitments =>
      'Read your recurring items for this answer?';

  @override
  String get settingsLanguageAndCalendar => 'Language and calendar';

  @override
  String get settingsGesturesAndMenus => 'Gestures and menus';

  @override
  String get settingsSecurityAndPrivacy => 'Security and privacy';

  @override
  String get settingsRemindersAndNotifications => 'Reminders and notifications';

  @override
  String get vaultMessagesEmpty =>
      'Only you can see these. Write yourself a note, or tap + to keep a voice message, a photo or a file.';

  @override
  String get vaultMessageHint => 'Write a private message';

  @override
  String get vaultShareLeaves =>
      'A copy leaves the vault for the app you choose';

  @override
  String get vaultOpenPhoto => 'Open photo';

  @override
  String get vaultAttach => 'Attach';

  @override
  String get vaultAttachVoice => 'Voice message';

  @override
  String get vaultAttachCamera => 'Take a photo';

  @override
  String get vaultAttachPhoto => 'Photo from the gallery';

  @override
  String get vaultAttachFile => 'File';

  @override
  String get vaultAttachTooLarge =>
      'That is larger than 25 MB, too large to keep in private messages.';

  @override
  String get vaultAttachUnreadable =>
      'This attachment could not be opened on this phone.';

  @override
  String get vaultAttachPlay => 'Play';

  @override
  String get vaultAttachPause => 'Pause';

  @override
  String get assistantVoiceReview => 'Check what I said before sending';

  @override
  String get assistantVoiceReviewSubtitle =>
      'A spoken request is put in the box to edit instead of being sent straight away.';

  @override
  String get editPhotoBeforeCapture => 'Edit photos before capture';

  @override
  String get editPhotoBeforeCaptureSubtitle =>
      'Open the preview and editing tools after taking or choosing a photo. Off saves it straight away.';

  @override
  String get pauseTitle => 'Breathing break';

  @override
  String get pauseTagline => 'A minute or two of guided breathing';

  @override
  String get pausePointModes => 'Calm, Focus and Relax';

  @override
  String get pausePointMotion => 'Motion that follows each breath';

  @override
  String get pausePointSound => 'Sound made on the phone, nothing downloaded';

  @override
  String get pausePointHaptics => 'Taps you can follow with your eyes closed';

  @override
  String get pauseModeCalm => 'Calm';

  @override
  String get pauseModeFocus => 'Focus';

  @override
  String get pauseModeRelax => 'Relax';

  @override
  String get pauseForCalm => 'For calm';

  @override
  String get pauseForFocus => 'For focus';

  @override
  String get pauseForRelax => 'For relax';

  @override
  String get pauseAboutCalm => 'Calm your mind. Find balance.';

  @override
  String get pauseAboutFocus => 'Ease stress. Sharpen focus.';

  @override
  String get pauseAboutRelax => 'Wind down. Sleep better.';

  @override
  String pauseRhythm(String rhythm, String breaths, String length) {
    return '$rhythm s · $breaths breaths · $length';
  }

  @override
  String get pauseStart => 'Start';

  @override
  String get pauseLengthShort => 'Short';

  @override
  String get pauseLengthStandard => 'Standard';

  @override
  String get pauseLengthLong => 'Long';

  @override
  String get pauseCardAction => 'Double-tap to pause or carry on';

  @override
  String get pauseSound => 'Sound';

  @override
  String get pauseSoundAbout =>
      'A soft chord and chimes that follow the breath';

  @override
  String get pauseHaptics => 'Vibration';

  @override
  String get pauseHapticsAbout =>
      'Taps that quicken as you breathe in and slow as you breathe out';

  @override
  String get pauseInhale => 'Inhale';

  @override
  String get pauseExhale => 'Exhale';

  @override
  String get pauseHold => 'Hold';

  @override
  String get pausePaused => 'Paused';

  @override
  String get pauseTapToResume => 'Tap to carry on';

  @override
  String get pauseDoneTitle => 'Well done';

  @override
  String pauseDoneBody(String breaths, String length) {
    return '$breaths breaths · $length';
  }

  @override
  String get pauseAgain => 'Again';

  @override
  String pauseBreathsLeft(String count) {
    return '$count breaths left';
  }

  @override
  String get pauseSoundOn => 'Sound on';

  @override
  String get pauseSoundOff => 'Sound off';

  @override
  String get pauseHapticsOn => 'Vibration on';

  @override
  String get pauseHapticsOff => 'Vibration off';

  @override
  String get pauseEnd => 'End the session';

  @override
  String get planPauseAbout =>
      'A brief breathing break with calm, focus and relax modes. Gentle motion follows each breath, with optional vibration and offline use.';

  @override
  String get aiDescribeImage => 'Describe & read image';

  @override
  String get aiTranscribeAudio => 'Transcribe audio';

  @override
  String get aiImageResult => 'Image description & text';

  @override
  String get aiAddToCaption => 'Add to caption';

  @override
  String get aiAppendCaptionTitle => 'This item already has a caption';

  @override
  String get aiAppendCaptionBody =>
      'Keep the existing caption and append this result, or replace the caption completely.';

  @override
  String get aiAppendCaption => 'Append text';

  @override
  String get aiCaptionAdded => 'Added to caption';

  @override
  String get aiCaptionFailed => 'Could not add this text to the caption.';

  @override
  String get aiReplaceCaption => 'Replace caption';

  @override
  String get aiCaptionReplaced => 'Caption replaced';

  @override
  String get aiCaptionChanged =>
      'The caption changed while this dialog was open. Nothing was replaced. Try again.';

  @override
  String get aiProcessing => 'Working…';

  @override
  String get aiNoResult => 'Choose an action to see its result here.';

  @override
  String get aiTagsAction => 'Suggest tags';

  @override
  String get relatedNotesPaused => 'Temporarily paused';

  @override
  String get aiResultExpand => 'Show full result';

  @override
  String get aiResultCollapse => 'Collapse result';

  @override
  String get aiRunAgain => 'Run again';

  @override
  String get aiShowResults => 'Show results';

  @override
  String get aiExtractedText => 'Extracted text';

  @override
  String get chatThinking => 'Thinking it through…';

  @override
  String get planPersianCalendarTitle => 'Persian calendar & prayer times';

  @override
  String get planPersianCalendarAbout =>
      'A Solar Hijri calendar with occasions and date conversion. Prayer times for your chosen city, with optional adhan alerts and a separate setting for each prayer.';

  @override
  String get aiProviderSaveFailed =>
      'Could not save the provider. Please try again.';

  @override
  String get planSecurityToolsTitle => 'Security toolbox';

  @override
  String get planSecurityToolsAbout =>
      'Text encryption and decryption (AES-256-GCM), hashes, encoding and decoding, random passwords and passphrases, with encrypted local secret storage.';

  @override
  String get aiResultImageTab => 'Image';

  @override
  String get aiResultTextTab => 'Text';

  @override
  String get aiModelsCapabilities => 'Speech and search models';

  @override
  String get aiAdvancedHelp =>
      'Only if your account uses other models for these. Left empty, the defaults shown are used; the next test checks whatever is here.';

  @override
  String get aiSpeechModel => 'Transcription model';

  @override
  String get aiEmbeddingModel => 'Embedding model';

  @override
  String get aiSpeechEndpoint => 'Transcription endpoint (optional)';

  @override
  String get aiEmbeddingEndpoint => 'Embedding endpoint (optional)';

  @override
  String get aiIncompleteReply =>
      'A complete answer could not be obtained. Your original text is kept. Try a shorter text or a model with a larger limit.';

  @override
  String get chatStop => 'Stop response';

  @override
  String get chatStopped =>
      'Response stopped. Your question is saved; you can try again.';

  @override
  String get chatContextLimit =>
      'This question is too long for one request. Shorten it or start a new conversation.';

  @override
  String get searchMore => 'Load more results';

  @override
  String get playVideo => 'Play video';

  @override
  String get pauseVideo => 'Pause video';

  @override
  String get muteVideo => 'Mute video';

  @override
  String get unmuteVideo => 'Unmute video';

  @override
  String get openInOtherApp => 'Open in another app';

  @override
  String get openOnYouTube => 'Open in YouTube';

  @override
  String get youtubePlaybackUnavailable =>
      'This video could not be played here. Try opening it in YouTube.';

  @override
  String get inlineMediaUnavailable =>
      'This file cannot be shown here. Try opening it in another app.';

  @override
  String get previousPdfPage => 'Previous page';

  @override
  String get nextPdfPage => 'Next page';

  @override
  String get zoomIn => 'Zoom in';

  @override
  String get resetZoom => 'Reset zoom';

  @override
  String pdfPageShort(String page, String total) {
    return '$page / $total';
  }

  @override
  String get pdfGoToPage => 'Go to page';

  @override
  String pdfPageCount(String page, String total) {
    return 'Page $page of $total';
  }

  @override
  String get aiProviderNoneLabel => 'On-device only';

  @override
  String get aiProviderCustomLabel => 'Custom (OpenAI-compatible)';

  @override
  String aiModelDefault(String model) {
    return 'Left empty, $model is used.';
  }

  @override
  String get aiModelBrowse => 'Choose from the provider\'s list';

  @override
  String aiModelBrowseTitle(String provider) {
    return 'Models at $provider';
  }

  @override
  String get aiModelBrowseSearch => 'Search models';

  @override
  String get aiModelBrowseEmpty => 'No model matches.';

  @override
  String get aiModelBrowseNeedsKey => 'Enter the API key first.';

  @override
  String get aiModelBrowseFailed => 'The list could not be loaded.';

  @override
  String get aiModelBrowseDefault => 'used when the field is empty';

  @override
  String get aiCanDoTitle => 'What this model can do';

  @override
  String get aiCanDoChecking => 'Checking with a few small test requests…';

  @override
  String aiCanDoCheckedAt(String date) {
    return 'Checked $date';
  }

  @override
  String get aiCanDoUnchecked =>
      'Not checked yet. Test connection also finds out what the model can do.';

  @override
  String get aiCanDoStale =>
      'The fields changed since the last check. Test again to check this model.';

  @override
  String get aiCanDoPrivacy =>
      'The check sends only test material Nex makes itself — a picture of a number, a second of tone, one sentence and a public YouTube video — never your notes.';

  @override
  String get aiCheckAgain => 'Check again';

  @override
  String get aiSearchHeld =>
      'This model can also search by meaning. Search stays off until you turn it on in Intelligence, because it sends your notes\' text to be indexed.';

  @override
  String get aiCanImages => 'Read pictures';

  @override
  String get aiCanImagesUse =>
      'Photo text and descriptions, questions about a picture';

  @override
  String get aiCanAudio => 'Hear recordings';

  @override
  String get aiCanAudioUse => 'Voice notes into text, spoken questions';

  @override
  String get aiCanSearch => 'Search by meaning';

  @override
  String get aiCanSearchUse => 'Finding notes by what they mean';

  @override
  String get aiCanVideo => 'Watch YouTube videos';

  @override
  String get aiCanVideoUse => 'What a saved video says, in a few lines';

  @override
  String get aiCanWorks => 'Works';

  @override
  String aiCanWorksWith(String model) {
    return 'Works · $model';
  }

  @override
  String get aiCanChecking => 'Checking…';

  @override
  String get aiCanExpected => 'Should work · not checked yet';

  @override
  String get aiCanUncheckedOff => 'Off until a check finds it';

  @override
  String get aiCanRefusedImages => 'This model did not read the test picture';

  @override
  String aiCanRefusedAudio(String model) {
    return 'The speech model $model was refused';
  }

  @override
  String aiCanRefusedSearch(String model) {
    return 'The embedding model $model was refused';
  }

  @override
  String get aiCanRefusedVideo => 'This model cannot watch videos';

  @override
  String get aiCanFailedBefore => 'Did not pass the last check';

  @override
  String aiCanAbsentAudio(String provider) {
    return '$provider has no speech-to-text service';
  }

  @override
  String aiCanAbsentSearch(String provider) {
    return '$provider has no embedding service for search';
  }

  @override
  String get aiCanAbsentAddress =>
      'Needs its address under Speech and search models';

  @override
  String get aiCanAbsentVideo => 'Only Google Gemini can watch YouTube videos';

  @override
  String get aiCanUnknown => 'Could not be checked just now — try again later';

  @override
  String get aiCanNeedsCloud => 'Needs a cloud AI provider';

  @override
  String get intelligenceAbilities => 'Abilities';

  @override
  String get intelligenceUnchecked =>
      'What this model can do has not been checked yet — open to test it';

  @override
  String get aiGatewayAddress => 'Service address (optional)';

  @override
  String get aiGatewayHelp =>
      'Only for a reseller or gateway that serves Gemini\'s own format: its address, with or without /v1beta. Your key and every request go to it. Left empty, Google\'s own address is used.';

  @override
  String get aiGatewayInvalid => 'Enter a full address starting with https://';

  @override
  String get aiVideoFailedLimit =>
      'Gemini\'s usage limit was reached. On a free plan this usually means the video is long — wait a minute and try again, or try a shorter video.';

  @override
  String get aiVideoFailedSlow =>
      'Watching this video took too long. Try again, or try a shorter video.';

  @override
  String aiVideoFailedRefused(String code, String reason) {
    return 'Gemini didn\'t watch this video ($code): $reason';
  }

  @override
  String get aiVideoRefusedReason =>
      'it may be private, age-restricted or too long for this model';

  @override
  String get aiVideoFailedSilent =>
      'Gemini answered without saying anything about the video. Try again.';

  @override
  String get aiVideoFailedChanged =>
      'The note was deleted or its link changed while the video was being watched, so nothing was kept.';

  @override
  String get setAside => 'Archive';

  @override
  String get setAsideSheetTitle => 'Archive until…';

  @override
  String get setAsideSheetHint =>
      'It leaves the home screen but stays in your library, and search still finds it. Pick a time and it comes back by itself.';

  @override
  String get setAsideUntilBack => 'Until I bring it back';

  @override
  String get setAsideThisEvening => 'This evening';

  @override
  String get setAsideTomorrow => 'Tomorrow morning';

  @override
  String get setAsideNextWeek => 'Next week';

  @override
  String get setAsidePickDate => 'Pick a date…';

  @override
  String get setAsideDone => 'Archived';

  @override
  String setAsideDoneUntil(String when) {
    return 'Archived until $when';
  }

  @override
  String setAsideGroupDone(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString notes archived';
  }

  @override
  String setAsideBackBanner(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString notes are back from the archive';
  }

  @override
  String get setAsideBringBack => 'Unarchive';

  @override
  String get setAsideSection => 'Archive';

  @override
  String get setAsideSectionHint => 'Off the home screen, not gone';

  @override
  String get setAsidePageTitle => 'Archive';

  @override
  String get setAsideEmptyTitle => 'The archive is empty';

  @override
  String get setAsideEmptyBody =>
      'Hold a note and choose Archive to keep it out of the way for now. It stays searchable and can come back on its own.';

  @override
  String setAsideBackOn(String when) {
    return 'Back $when';
  }

  @override
  String get setAsideMark => 'Archived';

  @override
  String setAsideCountLabel(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString archived notes',
      one: '1 archived note',
    );
    return '$_temp0';
  }

  @override
  String get setAsideAllClear => 'All clear';

  @override
  String get setAsideView => 'Open the archive';

  @override
  String get archiveReadOnly => 'Archived — read only until you unarchive it.';

  @override
  String get archiveComingBack => 'Coming back on their own';

  @override
  String get archiveWaiting => 'Waiting for you';

  @override
  String archiveBackIn(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Back in $countString days',
      one: 'Back tomorrow',
      zero: 'Back today',
    );
    return '$_temp0';
  }

  @override
  String get trashRestored => 'Note restored';

  @override
  String get trashPurgeWaitingForSync =>
      'Sync pending deletions before deleting them permanently.';

  @override
  String get trashDeletionPending => 'Permanent deletion pending';

  @override
  String get archiveUnarchived => 'Back on the home screen';

  @override
  String get archiveDeleteAll => 'Delete all';

  @override
  String archiveDeleteAllBody(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$countString archived notes will move to the trash, where they stay for 30 days.',
      one:
          '1 archived note will move to the trash, where it stays for 30 days.',
    );
    return '$_temp0';
  }

  @override
  String archiveBringBackAllBody(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString notes will return to the home screen.',
      one: '1 note will return to the home screen.',
    );
    return '$_temp0';
  }

  @override
  String get archiveBringBackAll => 'Unarchive all';

  @override
  String archivedAgo(String when) {
    return 'Archived $when';
  }

  @override
  String trashGoneIn(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Gone for good in $countString days',
      one: 'Gone for good tomorrow',
      zero: 'Gone for good today',
    );
    return '$_temp0';
  }

  @override
  String get tagsHint =>
      'Each tag in its own colour, with how much of your library carries it. Use a tag\'s menu to colour, rename, merge or delete it.';

  @override
  String get threadsHint =>
      'Notes strung together into one story, read oldest first. Open a thread to follow it.';

  @override
  String threadLastActive(String when) {
    return 'Last added $when';
  }

  @override
  String get vaultCardChecksum =>
      'The last digit doesn’t match the rest of the number. It may still be right — check it against the card.';

  @override
  String vaultBankGuess(String bank) {
    return 'Looks like $bank';
  }

  @override
  String get desktopNotes => 'Notes';

  @override
  String get translationAutoDetect => 'Auto-detect';

  @override
  String get translationDetecting => 'Detecting source languages…';

  @override
  String get translationChooseLanguage => 'Translation language';

  @override
  String get translationMoreLanguages => 'More languages';

  @override
  String get translationContinue => 'Continue translation';

  @override
  String get translationLongWarning =>
      'This is a very long text! Translating all of it may take a while, and Nex may not be the best place for this much text. We can still continue if you like.';

  @override
  String get translationTooLarge =>
      'This text exceeds Nex’s current limit of 100,000 characters. Split it into smaller notes to translate it completely.';

  @override
  String translationProgress(String done, String total) {
    return 'Translated $done of $total parts. Completed parts stay available in this session.';
  }

  @override
  String get aiFailureNetwork =>
      'The connection to the AI service failed. Check the connection and try again.';

  @override
  String get aiFailureTimeout =>
      'The AI service did not finish in time. Please try again; completed translation parts are kept.';

  @override
  String get aiFailureRateLimit =>
      'The AI service’s usage limit was reached. Please try later or check your provider quota.';

  @override
  String get aiFailureCredentials =>
      'The AI service refused access. Check your key and access to the selected model.';

  @override
  String get aiFailureUnsupported =>
      'The AI service does not accept this media format. Try a supported format.';

  @override
  String get aiFailureTooLarge =>
      'This file exceeds Nex’s safe upload limit or the service’s request-size limit. Use a smaller file or split the recording.';

  @override
  String get aiFailureMissingFile =>
      'The media file is missing or empty. Please check the original file.';

  @override
  String get aiFailureUnknown =>
      'The AI service could not complete this request. The exact cause is not available. You can try again.';

  @override
  String get aiImageUnreadable =>
      'The image was processed, but no recognizable content could be described. Try a clearer image.';

  @override
  String get aiAudioNoSpeech =>
      'The recording was processed, but no intelligible speech was returned. Try a clearer recording.';

  @override
  String get translationSuggestedLanguage =>
      'A different target language was suggested because the source already uses your default language.';

  @override
  String get aiEditTooLong =>
      'This note is too long to edit in one AI request. Try a shorter text. Your original text is unchanged.';

  @override
  String briefUpdatedMinutes(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString min ago';
  }

  @override
  String briefUpdatedHours(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '${countString}h ago';
  }

  @override
  String briefUpdatedHoursMinutes(int hours, int minutes) {
    final intl.NumberFormat hoursNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String hoursString = hoursNumberFormat.format(hours);
    final intl.NumberFormat minutesNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String minutesString = minutesNumberFormat.format(minutes);

    return '${hoursString}h ${minutesString}m ago';
  }

  @override
  String briefUpdatedDaysHours(int days, int hours) {
    final intl.NumberFormat daysNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String daysString = daysNumberFormat.format(days);
    final intl.NumberFormat hoursNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String hoursString = hoursNumberFormat.format(hours);

    return '${daysString}d ${hoursString}h ago';
  }

  @override
  String briefLastUpdated(String when) {
    return 'Last updated: $when';
  }

  @override
  String get pinModuleLoading => 'Loading…';

  @override
  String get pinModuleUnavailable => 'Open to view';

  @override
  String pinHabitsProgress(int done, int total) {
    final intl.NumberFormat doneNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String doneString = doneNumberFormat.format(done);
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return '$doneString/$totalString done';
  }

  @override
  String pinHabitsLeft(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString left today';
  }

  @override
  String get pinHabitsRest => 'No habits due today';

  @override
  String get pinHabitsEmpty => 'Add your first habit';

  @override
  String pinWordsDue(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString to review';
  }

  @override
  String pinWordsNew(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString new today';
  }

  @override
  String get pinWordsEmpty => 'Add your first word';

  @override
  String get pinOccasionsEmpty => 'Add a date to remember';

  @override
  String pinOccasionInDays(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'In $countString days';
  }

  @override
  String pinPauseDuration(String time) {
    return '$time session';
  }

  @override
  String get pinCycleSetup => 'Set up your cycle';

  @override
  String get pinCycleLog => 'Log how you feel';

  @override
  String get filterUntagged => 'Untagged';

  @override
  String get noteEmoji => 'Mark';

  @override
  String get noteEmojiMore => 'More marks';

  @override
  String get noteEmojiRemove => 'Remove mark';

  @override
  String get commitmentMarkOccurrence => 'Mark this occurrence done';

  @override
  String get memoryTitle => 'Memory';

  @override
  String get memorySubtitle => 'A short introduction for the assistant.';

  @override
  String get memorySwitchSubtitle =>
      'Use your introduction in assistant requests. Your text stays saved when this is off.';

  @override
  String get memoryConsentBody =>
      'When Memory is on, your introduction is included in assistant requests and sent to your selected AI service. With an offline model it stays on this device. Nothing is learned automatically. Turning Memory off keeps your text.';

  @override
  String get memoryEnable => 'Enable Memory';

  @override
  String get rescueBackupTitle => 'Rescue library backup';

  @override
  String get rescueBackupHint =>
      'Save recoverable library data when attachment files are missing.';

  @override
  String get rescueBackupWarning =>
      'This copy may be incomplete. Missing attachments are listed and remain unavailable after restore. Settings and the private vault are not included.';

  @override
  String rescueBackupMissing(int count) {
    return 'Missing files: $count';
  }

  @override
  String spanMonths(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString months',
      one: '1 month',
    );
    return '$_temp0';
  }

  @override
  String get timelineArrange => 'Group by';

  @override
  String get timelineArrangeTime => 'Time';

  @override
  String get timelineArrangeType => 'Kind';

  @override
  String get timelineArrangeTag => 'Tag';

  @override
  String timelineArrangeHint(String by) {
    String _temp0 = intl.Intl.selectLogic(by, {
      'type':
          'Notes on shelves by kind, the newest few of each. Pins stay on top.',
      'tag': 'Notes on shelves by tag; a note with two tags is on both. Pins stay on top.',
      'other': 'Newest first, with recent days followed by months.',
    });
    return '$_temp0';
  }

  @override
  String timelineShelfType(String type) {
    String _temp0 = intl.Intl.selectLogic(type, {
      'text': 'Writing',
      'voice': 'Voice notes',
      'photo': 'Media',
      'file': 'Files',
      'checklist': 'Checklists',
      'link': 'Links',
      'other': 'Notes',
    });
    return '$_temp0';
  }

  @override
  String shelfSeeAll(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'See all $countString',
    );
    return '$_temp0';
  }

  @override
  String get shelfSeeAllUncounted => 'See all';

  @override
  String get groupMoveUp => 'Move up';

  @override
  String get groupMoveDown => 'Move down';

  @override
  String moduleRemoveFailed(String name) {
    return '$name\'s records could not be deleted, so nothing was removed. Try again.';
  }

  @override
  String aiDaySummaryMore(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString more';
  }

  @override
  String get homeViewAsGrid => 'Show as a grid';

  @override
  String get homeViewAsList => 'Show as a list';

  @override
  String get cardPlay => 'Play';

  @override
  String get cardPause => 'Pause';

  @override
  String tilePdfPages(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString pages',
      one: '1 page',
    );
    return '$_temp0';
  }

  @override
  String tileMorePhotos(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '+$countString';
  }

  @override
  String tileLinkKind(String kind) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'video': 'Video',
      'post': 'Post',
      'profile': 'Profile',
      'repo': 'Code repository',
      'article': 'Article',
      'place': 'Place',
      'file': 'File',
      'other': 'Page',
    });
    return '$_temp0';
  }

  @override
  String get moduleSettingsTitle => 'Arrange tools and modules';

  @override
  String get moduleSettingsTip => 'Arrange';

  @override
  String get moduleSettingsHome => 'On your home screen';

  @override
  String get moduleSettingsHomeHint =>
      'They sit at the top of your notes. Drag to change their order.';

  @override
  String get moduleSettingsHomeEmpty =>
      'Nothing is pinned yet. Tap the pin beside a tool below and it appears at the top of your notes.';

  @override
  String get moduleSettingsYours => 'Your modules';

  @override
  String get moduleSettingsYoursHint => 'Drag to set their order in Modules.';

  @override
  String get moduleSettingsNoModules => 'No modules added yet.';

  @override
  String get moduleDragTip => 'Drag to move';

  @override
  String modulesSummary(int added, int available) {
    final intl.NumberFormat addedNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String addedString = addedNumberFormat.format(added);
    final intl.NumberFormat availableNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String availableString = availableNumberFormat.format(available);

    String _temp0 = intl.Intl.pluralLogic(
      added,
      locale: localeName,
      other: '$addedString added',
      zero: 'None added',
    );
    String _temp1 = intl.Intl.pluralLogic(
      available,
      locale: localeName,
      other: '$availableString to add',
      zero: 'nothing left to add',
    );
    return '$_temp0 · $_temp1';
  }

  @override
  String moduleCategory(String kind) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'money': 'Money',
      'health': 'Health and habits',
      'everyday': 'Everyday',
      'work': 'Writing & work',
      'security': 'Security',
      'other': 'All',
    });
    return '$_temp0';
  }

  @override
  String get moduleWant => 'I want this';

  @override
  String get moduleWanted => 'You want this';

  @override
  String get moduleWantBanner =>
      'Marked. Tell the developer too, so it comes sooner?';

  @override
  String get moduleWantTell => 'Tell them';

  @override
  String moduleWantIdea(String name) {
    return 'I\'d like $name in Nex.';
  }

  @override
  String get remindClears => 'Remove the note when done';

  @override
  String get remindClearsHint =>
      'When it is done, the note goes to Recently deleted';

  @override
  String remindClearedNotes(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Done — $countString notes moved to Recently deleted',
      one: 'Done — the note moved to Recently deleted',
    );
    return '$_temp0';
  }

  @override
  String get remindClearsOnCard => 'Removed when done';

  @override
  String get onboardingModulesTitle => 'Small tools, when you want them';

  @override
  String get onboardingModulesBody =>
      'Nex is notes first. Beside them you can add small tools — habits, birthdays, medicines, cheques and instalments, parking, gold and more. Each stays off until you add it and keeps its own data. Tap any to add it now, or later from Modules.';

  @override
  String get tipLabel => 'Tip';

  @override
  String get tipClose => 'Close this tip';

  @override
  String get tipTurnOff => 'No more tips';

  @override
  String get tipOpenTools => 'Open Tools';

  @override
  String get layoutTips => 'Tips';

  @override
  String get tipReminderClearsTitle => 'Reminders that tidy up';

  @override
  String get tipReminderClearsBody =>
      'A one-time reminder can remove its note once it is done: choose “Remove the note when done” beside Repeat. Done in the notification, or opening the note after it rings, sends it to Recently deleted — with Undo.';

  @override
  String get tipModulesTitle => 'Small tools beside your notes';

  @override
  String get tipModulesBody =>
      'Habits, birthdays, medicines, cheques and instalments, parking and more are in Modules. Add only the ones you want.';

  @override
  String get tipPinToolsTitle => 'Your tools on the home screen';

  @override
  String get tipPinToolsBody =>
      'Open Arrange in Modules to pin a tool above your notes.';

  @override
  String get tipFlickPlusTitle => 'Flick + to skip a step';

  @override
  String get tipFlickPlusBody =>
      'Slide + left or right to run the shortcut assigned to that side. Choose the actions in Settings → Gestures and menus.';

  @override
  String get tipSendLaterTitle => 'Send a note to the future';

  @override
  String get tipSendLaterBody =>
      'Hold the send button instead of tapping it, and the note arrives when you choose — tomorrow morning, next month, next year.';

  @override
  String get tipGridTitle => 'Notes as tiles';

  @override
  String get tipGridBody =>
      'Choose Grid in Home layout to see your notes as tiles. Play voice notes directly from their tiles.';

  @override
  String get tipGroupByTitle => 'Group by what, not when';

  @override
  String get tipGroupByBody =>
      'Home layout can group your notes by kind or by tag instead of by day, each on its own shelf.';

  @override
  String get tipPinchTitle => 'Fold every day at once';

  @override
  String get tipPinchBody =>
      'Pinch the timeline with two fingers to collapse every day or shelf. Spread them to open the groups again.';

  @override
  String get tipPinNoteTitle => 'Keep a note on top';

  @override
  String get tipPinNoteBody =>
      'Hold a note and choose Pin. Up to five notes stay at the top of your timeline.';

  @override
  String get tipSelectTitle => 'Many notes at once';

  @override
  String get tipSelectBody =>
      'Tap a card\'s round icon to start picking notes, then tag, pin, archive or delete them together.';

  @override
  String get tipArchiveTitle => 'Out of sight, not deleted';

  @override
  String get tipArchiveBody =>
      'Archive takes a note off the home screen until a time you choose — this evening, next week — and brings it back by itself.';

  @override
  String get tipLockTitle => 'Lock Nex with your fingerprint';

  @override
  String get tipLockBody =>
      'Turn on App lock in Settings, and Nex opens only for you.';

  @override
  String get tipBackupTitle => 'A copy somewhere safe';

  @override
  String get tipBackupBody =>
      'In Settings → Data & backup → Backup & restore, turn on Automatic copy to a folder. Choose a synced folder offered by your device, such as Google Drive, to keep a copy you can reach if you lose your phone.';

  @override
  String get tipWidgetTitle => 'Nex on your home screen';

  @override
  String get tipWidgetBody =>
      'Add the Nex Timeline widget from your launcher to start a note, a voice note or a photo in one tap.';

  @override
  String get tipShareInTitle => 'Save from any app';

  @override
  String get tipShareInBody =>
      'Share anything to Nex, or select words in another app and choose “Save to Nex” from the menu.';

  @override
  String get tipTrashTitle => 'Deleted is not gone';

  @override
  String get tipTrashBody =>
      'Deleted notes wait 30 days in Library → Trash, where any of them can be restored.';

  @override
  String get tipRecapWidgetTitle => 'See your recap on the home screen';

  @override
  String get tipRecapWidgetBody =>
      'Add the Smart summary widget from your Android launcher. It keeps your last successful recap visible while Nex prepares a new one.';

  @override
  String get tipNightPreviewTitle => 'Preview your theme in Night mode';

  @override
  String get tipNightPreviewBody =>
      'Go to Settings → Appearance → Theme. Try Light, Dark and Night in the preview before choosing a palette.';

  @override
  String get tipEditorUndoTitle => 'Step back while editing a note';

  @override
  String get tipEditorUndoBody =>
      'Use Undo and Redo in the note editor to step through your changes. Undo also works after applying formatting.';

  @override
  String get tipGuideTitle => 'Everything Nex can do';

  @override
  String get tipGuideBody =>
      'The guide walks through every part of the app, and it is always in Settings.';

  @override
  String get toolDatesTitle => 'Dates from your tools';

  @override
  String get toolDatesToday => 'today';

  @override
  String get toolDatesTomorrow => 'tomorrow';

  @override
  String toolDatesIn(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'in $countString days',
      one: 'in 1 day',
    );
    return '$_temp0';
  }

  @override
  String toolDatesLate(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString days late',
      one: '1 day late',
    );
    return '$_temp0';
  }

  @override
  String toolDatesMore(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '+$countString more',
      one: '+1 more',
    );
    return '$_temp0';
  }

  @override
  String toolDatesCount(String title, int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$title · $countString';
  }

  @override
  String get layoutToolDates => 'Tool dates';

  @override
  String get tipToolDatesTitle => 'Your tools\' dates, on the home screen';

  @override
  String get tipToolPeekTitle => 'A quick look at a tool';

  @override
  String get tipToolPeekBody =>
      'Tap a pinned module for its quick view: what it holds and what is coming up, right here. Open it only when you want to change something.';

  @override
  String get tipToolDatesBody =>
      'See overdue and upcoming dates from your tools above your notes. Private records are grouped by tool name and count. Manage Tool dates in Home layout.';

  @override
  String toolDatesWhat(String title, String what) {
    return '$title · $what';
  }

  @override
  String get toolsPinSettings => 'Private tool shortcuts';

  @override
  String get toolsUnpinned => 'More private tools';

  @override
  String get peekFacts => 'Details';

  @override
  String get peekFewerFacts => 'Show fewer details';

  @override
  String peekPrivateDates(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString private dates',
      one: '1 private date',
    );
    return '$_temp0';
  }

  @override
  String get peekNothing => 'Nothing here yet. Open it to begin.';

  @override
  String get peekComing => 'Coming up';

  @override
  String peekOpen(String module) {
    return 'Open $module';
  }

  @override
  String moneyToman(String amount) {
    return '$amount toman';
  }

  @override
  String get code => 'Code';

  @override
  String get codeIndent => 'Indent lines';

  @override
  String get codeOutdent => 'Outdent lines';

  @override
  String get askAboutCode => 'Ask about this code';

  @override
  String get chatCodeExplain => 'Explain what this code does';

  @override
  String get chatCodeReview => 'Review this code for mistakes';

  @override
  String get chatCodeTests => 'Suggest test cases for this code';

  @override
  String get codeSuggestedLanguage => 'Use suggested language';

  @override
  String bannerPending(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString in the queue';
  }

  @override
  String get codeShowMore => 'Show more code';

  @override
  String get codeShowLess => 'Show less code';

  @override
  String get codeLineNumbers => 'Line numbers';

  @override
  String get codeShareFile => 'Share code as file';

  @override
  String get codeShareFailed => 'Could not share the code file';

  @override
  String get codeFind => 'Find in code';

  @override
  String get codeNoMatches => 'No matches in this code';

  @override
  String codeFirstMatches(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'Showing the first $countString matches';
  }

  @override
  String get codeWrap => 'Wrap long lines';

  @override
  String get codeHint => 'Paste or type code';

  @override
  String get codeLanguage => 'Language';

  @override
  String get codeLanguagePlainText => 'Plain text';

  @override
  String get codeLanguageDart => 'Dart';

  @override
  String get codeLanguageJavaScript => 'JavaScript';

  @override
  String get codeLanguagePython => 'Python';

  @override
  String get codeLanguageJson => 'JSON';

  @override
  String get codeLanguageHtml => 'HTML';

  @override
  String get codeLanguageCss => 'CSS';

  @override
  String get codeLanguagePhp => 'PHP';

  @override
  String get copyCode => 'Copy code';

  @override
  String get editCode => 'Edit code';

  @override
  String get formatMenu => 'Formatting';

  @override
  String get textSyncTitle => 'Device sync beta';

  @override
  String get textSyncInvalidServer =>
      'Enter a valid HTTPS server address (for example, https://sync.example.com).';

  @override
  String get textSyncInvalidCode =>
      'Pairing code is invalid, already used, or expired. Generate a fresh code and try again.';

  @override
  String get textSyncDisabled =>
      'Device sync beta is turned off on this server.';

  @override
  String textSyncServerError(String code) {
    return 'The server returned an error ($code). Try again shortly.';
  }

  @override
  String get textSyncInvalidResponse =>
      'This server did not return a valid pairing response. Check the server address.';

  @override
  String get textSyncUnreachable =>
      'Couldn’t reach the server. Check your internet connection and server address.';

  @override
  String get textSyncDifferentServer =>
      'This library is linked to a different sync server. Use “Use a different server” to switch.';

  @override
  String get textSyncDifferentLibrary =>
      'That pairing code belongs to a different library than the one linked to this phone.';

  @override
  String get textSyncRequestFailed =>
      'Could not complete the request. Check the server and pairing code.';

  @override
  String get textSyncInvite => 'Pair another phone';

  @override
  String textSyncInviteInstructions(String expiry) {
    return 'Enter both this server address and one-use code on the other phone. Expires $expiry.';
  }

  @override
  String get textSyncServer => 'HTTPS server';

  @override
  String get textSyncCopyServer => 'Copy server address';

  @override
  String get textSyncOneUseCode => 'One-use pairing code';

  @override
  String get textSyncCopyCode => 'Copy pairing code';

  @override
  String get textSyncDisconnectTitle => 'Disconnect this phone?';

  @override
  String get textSyncDisconnectBody =>
      'Sync stops on this phone and its local notes stay here.';

  @override
  String get textSyncDisconnect => 'Disconnect';

  @override
  String get textSyncFreshCode =>
      'Enter a fresh pairing code from another paired phone or server operator.';

  @override
  String get textSyncDisconnected => 'Phone disconnected';

  @override
  String get textSyncRevocationUnconfirmed =>
      'Phone disconnected locally. The server could not confirm revocation.';

  @override
  String get textSyncSwitchTitle => 'Use a different sync server?';

  @override
  String get textSyncSwitchBody =>
      'Your local notes stay on this phone. Pairing with a different library can combine its plain text notes with this phone.';

  @override
  String get textSyncSwitch => 'Switch server';

  @override
  String get textSyncOfflineOnly => 'Offline only · not syncing';

  @override
  String get textSyncOfflineOnlyDetail =>
      'Nex works fully offline. Nothing is uploaded unless you pair this phone.';

  @override
  String get textSyncConnected => 'Connected';

  @override
  String get textSyncPending => 'Changes waiting to sync';

  @override
  String get textSyncSynced => 'All eligible text notes synced';

  @override
  String get textSyncSyncing => 'Syncing…';

  @override
  String get textSyncSyncingDetail =>
      'Exchanging eligible plain text notes and tags';

  @override
  String get textSyncOffline => 'Offline · changes kept on this phone';

  @override
  String get textSyncOfflineDetail =>
      'Pending edits will sync automatically when you reconnect.';

  @override
  String get textSyncExpired => 'Access expired or revoked';

  @override
  String get textSyncExpiredDetail =>
      'Disconnect and pair again with a fresh code to resume syncing.';

  @override
  String get textSyncFailed => 'Sync needs attention';

  @override
  String get textSyncFailedDetail =>
      'Your notes are safe on this phone. Tap Sync now to retry.';

  @override
  String textSyncLastSuccess(String date) {
    return 'Last successful sync $date';
  }

  @override
  String get textSyncConflict =>
      'Saved a copy for a conflicting offline edit so nothing was overwritten.';

  @override
  String get textSyncOk => 'OK';

  @override
  String get textSyncReconnect => 'Reconnect';

  @override
  String get textSyncNow => 'Sync now';

  @override
  String get textSyncDevices => 'Devices & access';

  @override
  String get textSyncInviteHint => 'Create a one-use code for a second phone';

  @override
  String get textSyncDisconnectHint =>
      'Stop syncing and keep all notes on this phone';

  @override
  String get textSyncPair => 'Pair this phone';

  @override
  String get textSyncPairHint =>
      'Use a one-time code from the test server operator or a phone already paired to it.';

  @override
  String get textSyncPreviousServer =>
      'This library was previously linked to this server so notes from different libraries stay separate.';

  @override
  String get textSyncChangeServer => 'Use a different server';

  @override
  String get textSyncCode => 'Pairing code';

  @override
  String get textSyncEnable => 'Pair and enable sync';

  @override
  String get textSyncIncluded => 'What syncs between paired phones';

  @override
  String get textSyncText => 'Plain text notes & edits';

  @override
  String get textSyncTextDetail =>
      'Synced while Nex is open. Conflicting offline edits save a copy so nothing is overwritten.';

  @override
  String get textSyncTags => 'Tags and changes to the tags on a note';

  @override
  String get textSyncDeletions => 'Note deletions';

  @override
  String get textSyncDeletionsDetail =>
      'Notes already on the other phone move to Trash there. Restoring a synced deletion keeps the note on this phone.';

  @override
  String get textSyncExcluded => 'What stays on this phone only';

  @override
  String get textSyncMedia =>
      'Photos, voice notes, files & notes with attachments';

  @override
  String get textSyncReminders => 'Notes with reminders or schedules';

  @override
  String get textSyncModules => 'Notebooks & modules';

  @override
  String get textSyncModulesDetail =>
      'Cycle, habits, installments, warranties, and other module records.';

  @override
  String get textSyncPrivate =>
      'Private vault, settings, AI keys & offline model';

  @override
  String get textSyncLocalChanges =>
      'Tag deletions & notes restored from Trash after sync';

  @override
  String get textSyncTransfer => 'Encrypted backup & phone transfer';

  @override
  String get textSyncTransferDetail =>
      'Live sync sends plain text over HTTPS to the server you choose (which can read it). Use Backup & restore for an encrypted copy of everything, including Google Drive.';

  @override
  String get textSyncOff => 'Off';

  @override
  String get textSyncSyncingShort => 'Syncing';

  @override
  String get textSyncOfflineShort => 'Offline';

  @override
  String get textSyncExpiredShort => 'Reconnect needed';

  @override
  String get textSyncFailedShort => 'Needs attention';

  @override
  String get textSyncPendingShort => 'Changes waiting';

  @override
  String get syncServerHint => 'https://sync.example.com';

  @override
  String get readArticle => 'Read in Nex';

  @override
  String get readArticleOfflineBadge => 'Offline';

  @override
  String get readerTitle => 'Reader';

  @override
  String get readerLoading => 'Fetching article…';

  @override
  String readerReadingTime(int minutes) {
    final intl.NumberFormat minutesNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String minutesString = minutesNumberFormat.format(minutes);

    String _temp0 = intl.Intl.pluralLogic(
      minutes,
      locale: localeName,
      other: '$minutesString min read',
      one: '1 min read',
    );
    return '$_temp0';
  }

  @override
  String get readerSaveOffline => 'Save offline';

  @override
  String get readerSavedOffline => 'Saved offline';

  @override
  String get readerSavedOfflineBanner => 'Saved for offline reading';

  @override
  String get readerSaveFailed => 'Could not save an offline copy.';

  @override
  String get readerRemoveOffline => 'Remove offline copy';

  @override
  String get readerRemoveOfflineTitle => 'Remove offline copy?';

  @override
  String get readerRemoveOfflineBody =>
      'Only the saved reading copy is removed. Your note and link stay in Nex.';

  @override
  String get readerRemovedOfflineBanner => 'Offline copy removed';

  @override
  String get readerRefreshFromWeb => 'Refresh from web';

  @override
  String get readerRefreshedBanner => 'Article updated';

  @override
  String get readerRefreshFailed =>
      'Could not refresh right now. Keeping your saved copy.';

  @override
  String get readerCopyText => 'Copy article text';

  @override
  String get readerOpenInBrowser => 'Open in browser';

  @override
  String get readerTextOnlyNote =>
      'Text and headings only · saved on this device';

  @override
  String get readerStyleTooltip => 'Reading style';

  @override
  String get readerStyleTitle => 'Reading style';

  @override
  String get readerTextSize => 'Text size';

  @override
  String get readerDecreaseTextSize => 'Smaller text';

  @override
  String get readerIncreaseTextSize => 'Larger text';

  @override
  String get readerTypeface => 'Typeface';

  @override
  String get readerTypefaceSans => 'Clean';

  @override
  String get readerTypefaceSerif => 'Book';

  @override
  String get readerLineSpacing => 'Line spacing';

  @override
  String get readerSpacingCompact => 'Compact';

  @override
  String get readerSpacingBalanced => 'Balanced';

  @override
  String get readerSpacingAiry => 'Airy';

  @override
  String get readerErrorNetworkTitle => 'Couldn’t reach this page';

  @override
  String get readerErrorNetworkBody =>
      'Check your connection and try again, or open the original link in your browser. Your note wasn’t changed.';

  @override
  String get readerErrorRestrictedTitle => 'Open this page in your browser';

  @override
  String get readerErrorRestrictedBody =>
      'This page asks you to sign in or requires direct access. Nex does not bypass logins or subscriptions, and your note wasn’t changed.';

  @override
  String get readerErrorUnreadableTitle => 'Couldn’t simplify this page';

  @override
  String get readerErrorUnreadableBody =>
      'This link doesn’t have a readable article body that Nex can extract cleanly. Your note wasn’t changed—you can open the original in your browser.';

  @override
  String get readerRetry => 'Try again';

  @override
  String get readerProgressLabel => 'Reading progress';

  @override
  String get followingTitle => 'Following';

  @override
  String get followingSubtitle => 'Articles from feeds you follow';

  @override
  String get followingAdd => 'Follow a feed';

  @override
  String get followingEmpty =>
      'Add an RSS or Atom feed to see its latest articles here.';

  @override
  String get followingUrl => 'Feed address';

  @override
  String get followingInvalidUrl =>
      'Enter a public HTTPS address for an RSS or Atom feed.';

  @override
  String get followingAdding => 'Opening feed';

  @override
  String get followingAddFailed =>
      'Could not read this feed. Check the address or try again.';

  @override
  String get followingLimit => 'You can follow up to 12 feeds.';

  @override
  String get followingRefresh => 'Refresh feed';

  @override
  String get followingRefreshing => 'Refreshing feed';

  @override
  String get followingRefreshFailed =>
      'Could not refresh. Showing the last articles received.';

  @override
  String get followingNoArticles => 'No articles in this feed yet.';

  @override
  String followingUpdated(String date) {
    return 'Last refreshed $date';
  }

  @override
  String followingSourceActions(String name) {
    return 'Actions for $name';
  }

  @override
  String get followingRemove => 'Remove feed';

  @override
  String followingRemoveBody(String name) {
    return 'Stop following $name? Articles you saved stay in your library.';
  }

  @override
  String get followingSave => 'Save article';

  @override
  String get followingSaved => 'Article saved';

  @override
  String get followingOpenSaved => 'Open saved note';

  @override
  String get followingRelated => 'From your notes';

  @override
  String get followingRefreshAll => 'Refresh all feeds';

  @override
  String followingAlreadyFollowing(String name) {
    return 'Already following $name';
  }

  @override
  String libraryFollowingCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString feeds',
      one: '1 feed',
      zero: 'Articles from feeds you follow',
    );
    return '$_temp0';
  }

  @override
  String get captureDailyPlanTemplate => 'Daily plan template';

  @override
  String get captureSavedHiddenByFilter =>
      'Saved — hidden by your active filter';

  @override
  String get captureShowInTimeline => 'Show';

  @override
  String get smoothnessLabBlurStrength => 'Blur strength';

  @override
  String get smoothnessLabScrimStrength => 'Background dimming';

  @override
  String get smoothnessLabScrimHint => 'Independent of blur. Default: 45%';

  @override
  String get motionAppearanceTitle => 'Motion & effects';

  @override
  String get motionAppearanceSubtitle =>
      'Adjust how note cards open and close, their speed and background effects.';

  @override
  String get smoothnessLabEffects => 'Background effects';

  @override
  String get smoothnessLabBlurEngine => 'Blur engine';

  @override
  String get smoothnessLabLiveBlurHint =>
      'Blurs the live background on each frame; may be heavier on slower devices.';

  @override
  String get smoothnessLabOptimizedBlurHint =>
      'Reuses a blurred image to reduce rendering work.';

  @override
  String get smoothnessLabOptimizedBlur => 'Optimized';

  @override
  String get smoothnessLabLiveBlur => 'Live';

  @override
  String get smoothnessLabBlurTransition => 'Blur transition';

  @override
  String get smoothnessLabGradualBlur => 'Gradual';

  @override
  String get smoothnessLabInstantBlur => 'Instant';

  @override
  String get smoothnessLabTiming => 'Card opening and closing';

  @override
  String get smoothnessLabDetailLoading => 'Detail loading';

  @override
  String get smoothnessLabMeasurements => 'Measurements';

  @override
  String get smoothnessLabTitle => 'Developer Lab';

  @override
  String get smoothnessLabTemporary => 'Temporary';

  @override
  String get smoothnessLabDefault => 'Default';

  @override
  String get smoothnessLabCustom => 'Custom';

  @override
  String get smoothnessLabInfo =>
      'Developer tools for testing detail rendering, scrolling and page transitions.';

  @override
  String get smoothnessLabDepthTitle => 'Background depth effect';

  @override
  String get smoothnessLabDepthSubtitle =>
      'Scale and round the page behind the detail panel';

  @override
  String get smoothnessLabBlurTitle => 'Background blur';

  @override
  String get smoothnessLabBlurSubtitle =>
      'Blur the visible area above the panel';

  @override
  String get smoothnessLabOpenDuration => 'Opening duration';

  @override
  String get smoothnessLabCloseDuration => 'Closing duration';

  @override
  String smoothnessLabDurationMs(String ms) {
    return '$ms ms';
  }

  @override
  String smoothnessLabDefaultValue(String value) {
    return 'Default: $value';
  }

  @override
  String get smoothnessLabCurveTitle => 'Animation style';

  @override
  String get smoothnessLabCurveCurrent => 'Default';

  @override
  String get smoothnessLabCurveFasterStart => 'Faster start';

  @override
  String get smoothnessLabCurveSofterEnd => 'Softer end';

  @override
  String get smoothnessLabCurveCurrentDesc =>
      'A balanced motion that slows naturally at the end.';

  @override
  String get smoothnessLabCurveFasterStartDesc =>
      'The card starts moving faster as soon as you tap it.';

  @override
  String get smoothnessLabCurveSofterEndDesc =>
      'The card settles more gently near the end.';

  @override
  String get smoothnessLabLoadTitle => 'Detail loading';

  @override
  String get smoothnessLabLoadImmediate => 'Current';

  @override
  String get smoothnessLabLoadDeferred => 'After animation';

  @override
  String get smoothnessLabLoadImmediateDesc =>
      'Current behavior: builds the full detail body on the first frame.';

  @override
  String get smoothnessLabLoadDeferredDesc =>
      'Shows the frame and actions immediately, then builds heavy content after the opening animation finishes.';

  @override
  String get smoothnessLabReset => 'Reset motion settings';

  @override
  String get smoothnessLabResetDone => 'Motion settings reset to defaults';

  @override
  String get cardLabTitle => 'Card appearance';

  @override
  String get cardLabDescription =>
      'Customize list and grid cards. Changes are visible immediately in the previews.';

  @override
  String get cardLabBorder => 'Card border';

  @override
  String get cardLabGradient => 'Gradient fill';

  @override
  String get cardLabIntensity => 'Color intensity';

  @override
  String get cardLabRadius => 'Corner radius';

  @override
  String get cardLabReset => 'Reset card appearance';

  @override
  String get cardLabDefaultRadius => 'Original for each view';

  @override
  String get cardLabGridMedia =>
      'Photos keep their original colors. Selection outlines remain visible.';

  @override
  String get smoothnessLabMeasure => 'Measure lag';

  @override
  String get smoothnessLabMeasureHint =>
      'The selected depth and blur settings run first. To measure a cold opening, force-stop and relaunch Nex, then come here before opening any notes or folders. Leave Home untouched in the foreground for about 30 seconds as it opens and closes a text note. No settings or notes are changed.';

  @override
  String get smoothnessLabMeasureUnavailable =>
      'Add a text note without a reminder to Home and enable normal motion and contrast before measuring.';

  @override
  String get smoothnessLabMeasureInterrupted =>
      'Measurement interrupted. Return to the lab and try again.';

  @override
  String get smoothnessLabScrollTitle => 'Measure scrolling';

  @override
  String get smoothnessLabScrollHint =>
      'Automatically scrolls down and up on Home, comparing Landscape on and off over the same distance. Keep the app in front and do not touch the screen.';

  @override
  String get smoothnessLabPagesTitle => 'Measure page transitions';

  @override
  String get smoothnessLabPagesHint =>
      'Automatically opens Settings, Library and Plan and returns Home, with Landscape on and off. Keep the app in front and do not touch the screen.';

  @override
  String get smoothnessLabMotionUnavailable =>
      'Open Home with normal motion and contrast, without search or selection.';

  @override
  String get smoothnessLabScrollUnavailable =>
      'Home needs more scrollable content to compare the two Landscape settings.';

  @override
  String get smoothnessLabDisplayTitle => 'Display & VSync diagnostics';

  @override
  String get smoothnessLabDisplayRefresh => 'Refresh display info';

  @override
  String get smoothnessLabDisplayUnavailable =>
      'Native Android display telemetry is unavailable on this platform.';

  @override
  String get smoothnessLabChoreographerTitle => 'Probe Choreographer';

  @override
  String get smoothnessLabChoreographerRunning => 'Probing VSync callbacks…';

  @override
  String get smoothnessLabChoreographerHint =>
      'Measures live Android Choreographer callback delivery while idle to separate VSync pacing from UI/raster load.';

  @override
  String get smoothnessLabChoreographerUnavailable =>
      'Native Choreographer probe is only available on Android.';

  @override
  String get smoothnessLabMinimalBenchTitle => 'Minimal animation benchmark';

  @override
  String get smoothnessLabMinimalBenchHint =>
      'Runs a trivial single-rect animation with no cards, glass or blur, pairing Flutter frame timings with native Choreographer readings.';

  @override
  String get smoothnessLabMinimalBenchRun => 'Run benchmark';

  @override
  String get smoothnessLabMinimalBenchRunning => 'Running minimal benchmark…';

  @override
  String get smoothnessLabMinimalBenchReducedMotion =>
      'Enable normal animations to run the minimal animation benchmark.';

  @override
  String get smoothnessLabMinimalBenchVisualLabel =>
      'Minimal animation benchmark indicator';

  @override
  String get calendarSecondaryTitle => 'Show secondary date';

  @override
  String get calendarSecondarySubtitle =>
      'Show the matching Gregorian or Persian date softly beside the primary date in Plan';

  @override
  String get plannerViewFlow => 'Flow';

  @override
  String get plannerViewTimeline => 'Timeline';

  @override
  String get plannerNextUp => 'Up next';

  @override
  String get plannerNowLabel => 'Now';

  @override
  String get plannerAllClear => 'All clear';

  @override
  String get plannerNoTimedItems => 'No timed items left today';

  @override
  String get plannerLoadFree => 'Open';

  @override
  String get plannerLoadLight => 'Light';

  @override
  String get plannerLoadBalanced => 'Balanced';

  @override
  String get plannerLoadHeavy => 'Busy';

  @override
  String plannerHoursFree(String span) {
    return '$span open';
  }

  @override
  String plannerFreeSlot(String span) {
    return '$span free';
  }

  @override
  String get plannerScheduleHere => 'Add here';

  @override
  String get plannerAllDayModules => 'All-day & tools';

  @override
  String get plannerTomorrowPeek => 'Tomorrow';

  @override
  String get plannerNextDay => 'Next day';

  @override
  String get plannerFilteredEmpty => 'No events match your filters';

  @override
  String get plannerQuietDay => 'A quiet, open day';

  @override
  String get plannerQuietDayHint =>
      'Tap + to add a reminder, recurring item, or scheduled note.';

  @override
  String get plannerModuleDue => 'Tool due';

  @override
  String get plannerModulesLabel => 'Tools';

  @override
  String get plannerModulesRetry => 'Couldn’t load some tools · Retry';

  @override
  String get plannerPrivateItem => 'Private item';

  @override
  String plannerPrivateCount(int count) {
    return '$count private item(s)';
  }

  @override
  String get plannerOpenModule => 'Open tool';

  @override
  String get plannerDueSensitiveNote =>
      'Financial, health, and tool dates are excluded from bulk or automatic moves. Open the tool to update them.';

  @override
  String plannerConflictCount(int count) {
    return '$count overlap';
  }

  @override
  String get plannerConflictTitle => 'Time overlaps';

  @override
  String get plannerConflictSubtitle =>
      'Review overlapping plans. Nothing moves without your confirmation.';

  @override
  String get plannerConflictProtected =>
      'Contains a protected or tool date — update it inside its tool.';

  @override
  String plannerConflictSuggested(String when) {
    return 'Suggested slot: $when';
  }

  @override
  String plannerConflictMoveAction(String time) {
    return 'Move to $time';
  }

  @override
  String plannerConflictMoved(String when) {
    return 'Moved to $when';
  }

  @override
  String get plannerConflictNoSlot => 'No open slot found today.';

  @override
  String plannerOverdueCount(int count) {
    return '$count overdue';
  }

  @override
  String get plannerOverdueTitle => 'Overdue review';

  @override
  String get plannerOverdueSubtitle =>
      'Choose which items to bring forward. Sensitive and tool dates stay untouched.';

  @override
  String get plannerOverdueMovableHeading => 'Can be rescheduled';

  @override
  String get plannerOverdueProtectedHeading => 'Protected & tool dates';

  @override
  String get plannerOverdueMoveSelectedToday => 'Move selected to today';

  @override
  String get plannerOverdueMoveSelectedTomorrow => 'Move selected to tomorrow';

  @override
  String plannerOverdueMoveConfirm(int count, String target) {
    return 'Move $count item(s) to $target?';
  }

  @override
  String plannerOverdueMoved(int count) {
    return 'Moved $count item(s)';
  }

  @override
  String get plannerOverdueNone => 'Nothing overdue right now.';

  @override
  String get plannerQuickAddTitle => 'New plan';

  @override
  String get plannerQuickAddHint => 'e.g. Tomorrow 5pm call Sam';

  @override
  String get plannerQuickAddTypeReminder => 'Reminder';

  @override
  String get plannerQuickAddTypeRecurring => 'Recurring';

  @override
  String get plannerQuickAddTypeScheduled => 'Scheduled note';

  @override
  String get plannerQuickAddSubmit => 'Add to plan';

  @override
  String get plannerQuickAddSaved => 'Added to plan';

  @override
  String get plannerQuickAddEmpty => 'Write a short title first.';

  @override
  String get plannerQuickAddTime => 'Time';

  @override
  String get plannerQuickAddDate => 'Date';

  @override
  String get plannerQuickAddRepeatDaily => 'Every day';

  @override
  String get plannerQuickAddRepeatWeekly => 'Every week';

  @override
  String get plannerQuickAddRepeatOnce => 'Once';

  @override
  String get plannerRescheduleTitle => 'Move plan';

  @override
  String get plannerReschedulePlusHour => '+1 hour';

  @override
  String get plannerRescheduleTonight => 'Tonight';

  @override
  String get plannerRescheduleTomorrow => 'Tomorrow';

  @override
  String get plannerRescheduleNextWeek => 'Next week';

  @override
  String get plannerRescheduleFirstFree => 'First open slot';

  @override
  String get plannerReschedulePick => 'Pick date & time';

  @override
  String get plannerRescheduleConfirmTitle => 'Confirm move';

  @override
  String plannerRescheduleConfirmBody(String title, String from, String to) {
    return 'Move “$title” from $from to $to?';
  }

  @override
  String get plannerMoveConfirmButton => 'Move';

  @override
  String get plannerKeepButton => 'Keep';

  @override
  String get plannerManageRecurring => 'All recurring items';

  @override
  String get plannerManageScheduled => 'All scheduled notes';

  @override
  String get plannerExpandCalendar => 'Open month calendar';

  @override
  String get plannerNextWeekJump => 'Next week';

  @override
  String get plannerMorning => 'Morning';

  @override
  String get plannerAfternoon => 'Afternoon';

  @override
  String get plannerEvening => 'Evening';

  @override
  String plannerProgressLabel(int done, int total) {
    return '$done of $total done';
  }

  @override
  String plannerDurationMin(int minutes) {
    return '$minutes min';
  }

  @override
  String get plannerActionDone => 'Done';

  @override
  String get plannerActionReview => 'Review';

  @override
  String get plannerActionMove => 'Move';

  @override
  String get plannerJumpToToday => 'Today';

  @override
  String get plannerOpenItem => 'Open';

  @override
  String get plannerQuickAddRepeatMonthly => 'Every month';

  @override
  String get plannerQuickAddFailed =>
      'Could not save this plan. Please try again.';

  @override
  String plannerOverdueSkipped(int moved, int skipped) {
    return '$moved moved; $skipped stayed (no open slot or changed)';
  }

  @override
  String get plannerMoveConflictChanged =>
      'This item changed or is no longer available. Refreshed.';

  @override
  String plannerDoneOpens(String time) {
    return 'Done opens $time';
  }

  @override
  String get plannerRecurringUpdated => 'Recurring item updated';

  @override
  String get plannerUndoUnavailable =>
      'Could not undo because this item changed or its previous time has passed.';

  @override
  String get noteCardCover => 'Cover';

  @override
  String get noteCardCoverRemove => 'Remove cover';

  @override
  String get noteCardCoverBackground => 'Cover color';

  @override
  String get noteCardCoverText => 'Cover text (optional)';

  @override
  String get noteCardCoverTextColor => 'Text color';

  @override
  String get noteCardCoverFailed => 'Could not save the card cover. Try again.';

  @override
  String get assistantConfirmAppend => 'Append this to the note?';

  @override
  String get assistantConfirmCaption => 'Set this note\'s caption?';

  @override
  String get assistantConfirmClearCaption => 'Remove this note\'s caption?';

  @override
  String assistantConfirmEmoji(String emoji) {
    return 'React to this note with $emoji?';
  }

  @override
  String get assistantConfirmClearEmoji =>
      'Remove the reaction from this note?';

  @override
  String get assistantConfirmArchive => 'Move this note to Archive?';

  @override
  String assistantConfirmArchiveUntil(String when) {
    return 'Move this note to Archive until $when?';
  }

  @override
  String get assistantConfirmUnarchive => 'Bring this note back from Archive?';

  @override
  String assistantConfirmSchedule(String when) {
    return 'Schedule this note for $when?';
  }

  @override
  String assistantConfirmCreateScheduled(String when) {
    return 'Schedule a new note for $when?';
  }

  @override
  String get assistantConfirmSendNow => 'Deliver this scheduled note now?';

  @override
  String get assistantConfirmDiscardScheduled =>
      'Move this scheduled note to Recently Deleted?';

  @override
  String get assistantScheduleSideEffectNote =>
      'Scheduling removes this note\'s pin and reminder.';

  @override
  String assistantConfirmFolder(String folder) {
    return 'Move this note into folder “$folder”?';
  }

  @override
  String assistantConfirmCreateFolder(String folder) {
    return 'Create folder “$folder” and put this note in it?';
  }

  @override
  String get assistantConfirmUnfolder => 'Take this note out of its folder?';

  @override
  String assistantConfirmRenameFolder(String from, String to) {
    return 'Rename folder “$from” to “$to”?';
  }

  @override
  String assistantConfirmPinFolder(String folder) {
    return 'Pin folder “$folder”?';
  }

  @override
  String assistantConfirmUnpinFolder(String folder) {
    return 'Unpin folder “$folder”?';
  }

  @override
  String assistantConfirmDeleteFolderKeep(String folder, int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Delete folder “$folder” and keep its $countString notes on Home?',
      one: 'Delete folder “$folder” and keep its 1 note on Home?',
      zero: 'Delete empty folder “$folder”?',
    );
    return '$_temp0';
  }

  @override
  String assistantConfirmDeleteFolderTrash(String folder, int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Delete folder “$folder” and move its $countString notes to Recently Deleted?',
      one: 'Delete folder “$folder” and move its 1 note to Recently Deleted?',
      zero: 'Delete empty folder “$folder”?',
    );
    return '$_temp0';
  }

  @override
  String assistantConfirmThreadRemove(String name) {
    return 'Remove these notes from thread “$name”?';
  }

  @override
  String assistantConfirmThreadRename(String from, String to) {
    return 'Rename thread “$from” to “$to”?';
  }

  @override
  String assistantConfirmThreadDelete(String name) {
    return 'Delete thread “$name”? Your notes stay.';
  }

  @override
  String assistantConfirmDeleteTag(String tag, int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Delete tag #$tag from $countString notes?',
      one: 'Delete tag #$tag from 1 note?',
      zero: 'Delete unused tag #$tag?',
    );
    return '$_temp0';
  }

  @override
  String assistantConfirmMergeTag(String from, String into, int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Merge tag #$from ($countString notes) into #$into?',
      one: 'Merge tag #$from (1 note) into #$into?',
      zero: 'Merge empty tag #$from into #$into?',
    );
    return '$_temp0';
  }

  @override
  String assistantConfirmCommitmentSkip(String name) {
    return 'Skip the next occurrence of “$name”?';
  }

  @override
  String assistantConfirmCommitmentSnooze(String name, String when) {
    return 'Snooze “$name” until $when?';
  }

  @override
  String assistantConfirmCommitmentPause(String name) {
    return 'Pause recurring item “$name”?';
  }

  @override
  String assistantConfirmCommitmentResume(String name) {
    return 'Resume recurring item “$name”?';
  }

  @override
  String assistantConfirmSearchFolder(String folder) {
    return 'Read the notes in folder “$folder” for this answer?';
  }

  @override
  String get assistantConfirmFolders =>
      'Read your Home folders for this answer?';

  @override
  String get assistantConfirmArchived =>
      'Read your archived notes for this answer?';

  @override
  String get assistantConfirmScheduled =>
      'Read your scheduled notes for this answer?';

  @override
  String get assistantActionCardDismissLine => 'Remove this action';

  @override
  String assistantCreateWithFolder(String folder) {
    return 'In folder “$folder”';
  }

  @override
  String get assistantReminderClearsHint => 'Removed when done';

  @override
  String get assistantArchivedReadOnly =>
      'Archived notes are read-only. Bring the note back from Archive first.';

  @override
  String get assistantPinLimitReached =>
      'You can pin up to 5 notes. Unpin one first.';

  @override
  String get assistantCommitmentPaused =>
      'This recurring item is paused. Resume it before marking it done.';

  @override
  String assistantCommitmentNotYet(String when) {
    return 'This recurring item can be marked done starting $when.';
  }

  @override
  String get assistantSettingValueRefused =>
      'That setting value isn\'t supported.';

  @override
  String get assistantEmptyNoteRefused =>
      'There\'s no text to save for that action.';

  @override
  String get assistantScheduleNotAllowed =>
      'Only plain text notes without attachments can be scheduled.';

  @override
  String get assistantCaptionOnlyMedia =>
      'Captions apply only to link, photo, voice, and file notes.';

  @override
  String get assistantActionUndone => 'Undone.';

  @override
  String get assistantUndoUnavailable => 'That action could not be undone.';

  @override
  String get assistantLookupFolders => 'Checking folders';

  @override
  String get assistantLookupArchived => 'Checking Archive';

  @override
  String get assistantLookupScheduled => 'Checking scheduled notes';

  @override
  String assistantLookupFolder(String folder) {
    return 'Reading folder “$folder”';
  }

  @override
  String get assistantSettingSolarCalendar => 'Solar Hijri calendar';

  @override
  String get assistantSettingSecondaryCalendar => 'Secondary calendar';

  @override
  String get assistantSettingShowToolDates => 'Tool dates on Home';

  @override
  String get assistantSettingShowTips => 'Tips on Home';

  @override
  String get assistantSettingTimelineGrid => 'Grid view';

  @override
  String get assistantSettingTimelineArrange => 'Home grouping';

  @override
  String get assistantSettingCardDensity => 'Card density';

  @override
  String get assistantSettingDailyNudgeMemories => 'Memories in daily nudge';

  @override
  String get assistantSettingEnterSubmitsCapture => 'Enter submits capture';

  @override
  String get assistantSettingEditPhotoBeforeCapture =>
      'Edit photo before saving';

  @override
  String get assistantSettingThreadSuggestions => 'Thread suggestions';

  @override
  String get assistantSettingBriefStyle => 'Recap style';

  @override
  String get assistantSettingBriefLength => 'Recap length';

  @override
  String get assistantSettingResponseStyle => 'Response style';

  @override
  String get assistantSettingAnswerLength => 'Answer length';

  @override
  String get assistantSettingCreativity => 'Creativity';

  @override
  String get assistantSettingNotesOnly => 'Stay inside notes';

  @override
  String get assistantSettingArrangeTime => 'By date';

  @override
  String get assistantSettingArrangeType => 'By type';

  @override
  String get assistantSettingArrangeTag => 'By tag';

  @override
  String get assistantSettingDensityCompact => 'Compact';

  @override
  String get assistantSettingDensityStandard => 'Standard';

  @override
  String get assistantSettingDensityReadable => 'Readable';

  @override
  String get assistantSettingBriefAssistant => 'Assistant';

  @override
  String get assistantSettingBriefBlended => 'Blended';

  @override
  String get assistantSettingBriefReport => 'Report';

  @override
  String get assistantSettingBriefPlanner => 'Planner';

  @override
  String get assistantSettingBriefShort => 'Short';

  @override
  String get assistantSettingBriefMedium => 'Medium';

  @override
  String get assistantSettingBriefLong => 'Long';

  @override
  String get assistantNewChat => 'New conversation';

  @override
  String get assistantSaveAsNote => 'Save as note';

  @override
  String get assistantSavedAsNote => 'Saved as a note.';

  @override
  String get assistantRegenerate => 'Regenerate';

  @override
  String get assistantSearchHistoryHint => 'Search conversations…';

  @override
  String get assistantContextNoneNote =>
      'Recent notes won\'t be sent automatically, though notes matching your question may still be searched.';

  @override
  String get assistantMemoryShortcut => 'Memory';

  @override
  String get assistantMemoryShortcutSubtitle =>
      'Manage your optional personal introduction';

  @override
  String get assistantPermissionsGroup => 'Permissions';

  @override
  String get assistantPermissionsReadTitle => 'What runs automatically';

  @override
  String get assistantPermissionsReadSubtitle =>
      'Searching notes and reading tags, folders, or threads when asked.';

  @override
  String get assistantPermissionsWriteTitle =>
      'What waits for your confirmation';

  @override
  String get assistantPermissionsWriteSubtitle =>
      'Reading Archive, scheduled notes, recurring items, or Trash, and every note creation, edit, caption, reaction, move, archive, schedule, delete, and setting change. Reversible actions include Undo.';

  @override
  String get assistantPromptChecklistNext => 'What\'s left to do here?';

  @override
  String get assistantPromptChecklistSummarize => 'Group the unchecked items';

  @override
  String get assistantPromptNoteSummarize => 'Summarize this note briefly';

  @override
  String get assistantPromptNoteTasks => 'List any action items here';

  @override
  String get assistantPromptScopeSummarize => 'Summarize these notes';

  @override
  String get assistantPromptScopeCommon => 'What themes appear across these?';

  @override
  String get assistantProviderOnDevice => 'On-device';

  @override
  String get assistantToChecklistTextOnly =>
      'Only plain text notes can be turned into checklists.';

  @override
  String get assistantMergeIncompatibleType =>
      'Only plain text notes (or checklists together) can be merged without losing links or media.';

  @override
  String get assistantMergeConflictingReminders =>
      'These notes have different active reminders. Clear or align them before merging.';

  @override
  String get assistantCheckingImpact => 'Checking affected items…';

  @override
  String get assistantImpactLoadFailed =>
      'Could not check affected items. Cancel or try again.';

  @override
  String get assistantImpactChanged =>
      'Affected items changed before confirmation. Ask again to review the updated count.';

  @override
  String get assistantTargetMissing =>
      'That folder or tag is no longer available or is ambiguous.';

  @override
  String assistantUndoPartial(int undone, int total) {
    final intl.NumberFormat undoneNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String undoneString = undoneNumberFormat.format(undone);
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return '$undoneString of $totalString changes were undone. Some items changed since.';
  }

  @override
  String get briefHabitsTitle => 'Use habits in the recap';

  @override
  String get briefHabitsSubtitle =>
      'Include relevant goals, progress and short statistics. Habit reminders stay separate. No notes or raw history are sent.';

  @override
  String get briefUnlimitedTitle => 'No token limit';

  @override
  String get briefUnlimitedSubtitle =>
      'For models that think before answering and come back empty under the usual limit. The recap refreshes many times a day, so token use can rise a lot.';

  @override
  String get briefUnlimitedDialogTitle => 'Remove the token limit?';

  @override
  String get briefUnlimitedDialogBody =>
      'Each refresh of the recap and the greeting may then use as many tokens as your model allows. They refresh several times a day, so with a paid provider your costs can grow quickly. Turn this on only if your model returns an empty recap under the normal limit.';

  @override
  String get briefUnlimitedDialogConfirm => 'Remove the limit';

  @override
  String get briefLengthShortAbout =>
      'Instant triage: up to 2 short lines, 3-day horizon, lowest token use.';

  @override
  String get briefLengthMediumAbout =>
      'Balanced overview: up to 4 lines, 7-day horizon, active topics and one insight.';

  @override
  String get briefLengthLongAbout =>
      'Deep briefing: up to 8 detailed lines, 14-day horizon, themes, connections and next steps.';

  @override
  String get nudgePreviewTitle => 'Preview today’s nudge';

  @override
  String get nudgePreviewSubtitle =>
      'See what would be sent on this device right now';

  @override
  String get nudgePreviewHeading => 'Today’s Daily Nudge';

  @override
  String get nudgePreviewQuiet =>
      'Quiet today — nothing is waiting and no memory matched, so no notification would be sent.';

  @override
  String get nudgePreviewLockNote =>
      'App Lock is on, so lock-screen notifications hide personal details.';

  @override
  String nudgePreviewScheduledAt(String time) {
    return 'Scheduled daily at $time · local preview (no AI request)';
  }
}
