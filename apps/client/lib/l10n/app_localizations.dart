import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_fa.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('fa'),
  ];

  /// No description provided for @homeFoldersLabel.
  ///
  /// In en, this message translates to:
  /// **'Folders'**
  String get homeFoldersLabel;

  /// No description provided for @homeContentType.
  ///
  /// In en, this message translates to:
  /// **'Content type'**
  String get homeContentType;

  /// No description provided for @homeFolderRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove from folder'**
  String get homeFolderRemove;

  /// No description provided for @homeFolderCreate.
  ///
  /// In en, this message translates to:
  /// **'Create new folder'**
  String get homeFolderCreate;

  /// No description provided for @homeFolderName.
  ///
  /// In en, this message translates to:
  /// **'Folder name'**
  String get homeFolderName;

  /// No description provided for @homeFolderFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not update the folder. Check the selection and try again.'**
  String get homeFolderFailed;

  /// No description provided for @homeFolderExisting.
  ///
  /// In en, this message translates to:
  /// **'Add to existing folder'**
  String get homeFolderExisting;

  /// No description provided for @homeFolderAdd.
  ///
  /// In en, this message translates to:
  /// **'Add to folder'**
  String get homeFolderAdd;

  /// No description provided for @homeFolderMove.
  ///
  /// In en, this message translates to:
  /// **'Move to folder'**
  String get homeFolderMove;

  /// No description provided for @homeFolderFind.
  ///
  /// In en, this message translates to:
  /// **'Find a folder'**
  String get homeFolderFind;

  /// No description provided for @homeFolderNoMatch.
  ///
  /// In en, this message translates to:
  /// **'No matching folders'**
  String get homeFolderNoMatch;

  /// No description provided for @homeFolderDeleted.
  ///
  /// In en, this message translates to:
  /// **'Folder deleted'**
  String get homeFolderDeleted;

  /// No description provided for @homeFolderChanged.
  ///
  /// In en, this message translates to:
  /// **'Could not restore {count} changed items.'**
  String homeFolderChanged(String count);

  /// No description provided for @homeFolderTime.
  ///
  /// In en, this message translates to:
  /// **'Sort by time'**
  String get homeFolderTime;

  /// No description provided for @homeFolderType.
  ///
  /// In en, this message translates to:
  /// **'Sort by type'**
  String get homeFolderType;

  /// No description provided for @homeFolderEmpty.
  ///
  /// In en, this message translates to:
  /// **'This folder is empty'**
  String get homeFolderEmpty;

  /// No description provided for @homeFolderMultiple.
  ///
  /// In en, this message translates to:
  /// **'{count} folders'**
  String homeFolderMultiple(String count);

  /// No description provided for @homeFolderTrashSummary.
  ///
  /// In en, this message translates to:
  /// **'{count} to Trash · {archived} archived · {scheduled} scheduled'**
  String homeFolderTrashSummary(
    String count,
    String archived,
    String scheduled,
  );

  /// No description provided for @homeFolderKeep.
  ///
  /// In en, this message translates to:
  /// **'Keep folder contents'**
  String get homeFolderKeep;

  /// No description provided for @homeFolderDeleteOnly.
  ///
  /// In en, this message translates to:
  /// **'Delete folder only'**
  String get homeFolderDeleteOnly;

  /// No description provided for @homeFolderDeleteOnlyMany.
  ///
  /// In en, this message translates to:
  /// **'Delete folders only'**
  String get homeFolderDeleteOnlyMany;

  /// No description provided for @homeFolderKeepPins.
  ///
  /// In en, this message translates to:
  /// **'Keep all items and their pins.'**
  String get homeFolderKeepPins;

  /// No description provided for @homeFolderKeepLoose.
  ///
  /// In en, this message translates to:
  /// **'Delete the selected folders and move separate notes ({count}) to Trash.'**
  String homeFolderKeepLoose(String count);

  /// No description provided for @homeFolderDeleteAll.
  ///
  /// In en, this message translates to:
  /// **'Delete folder and items'**
  String get homeFolderDeleteAll;

  /// No description provided for @homeFolderDeleteAllMany.
  ///
  /// In en, this message translates to:
  /// **'Delete folders and items'**
  String get homeFolderDeleteAllMany;

  /// No description provided for @homeFolderConfirmLoose.
  ///
  /// In en, this message translates to:
  /// **'Delete the selected folders and move separate notes ({count}) to Trash? Keep folder contents.'**
  String homeFolderConfirmLoose(String count);

  /// No description provided for @homeFolderLabel.
  ///
  /// In en, this message translates to:
  /// **'Folder'**
  String get homeFolderLabel;

  /// No description provided for @homeFolderMoved.
  ///
  /// In en, this message translates to:
  /// **'Moved {count} to “{name}”.'**
  String homeFolderMoved(String count, String name);

  /// No description provided for @homeFolderRemoved.
  ///
  /// In en, this message translates to:
  /// **'Removed {count} from “{name}”.'**
  String homeFolderRemoved(String count, String name);

  /// No description provided for @homeFolderSkipped.
  ///
  /// In en, this message translates to:
  /// **'Could not restore {count} items.'**
  String homeFolderSkipped(String count);

  /// No description provided for @homeFolderItem.
  ///
  /// In en, this message translates to:
  /// **'1 item'**
  String get homeFolderItem;

  /// No description provided for @homeFolderItems.
  ///
  /// In en, this message translates to:
  /// **'{count} items'**
  String homeFolderItems(String count);

  /// No description provided for @homeFolderSelected.
  ///
  /// In en, this message translates to:
  /// **'{picked} of {total}'**
  String homeFolderSelected(String picked, String total);

  /// No description provided for @planAlarmUpdateFailed.
  ///
  /// In en, this message translates to:
  /// **'Saved, but the notification could not be updated.'**
  String get planAlarmUpdateFailed;

  /// No description provided for @planUndoExpired.
  ///
  /// In en, this message translates to:
  /// **'The original delivery time has passed.'**
  String get planUndoExpired;

  /// No description provided for @planUndoSkipped.
  ///
  /// In en, this message translates to:
  /// **'Could not undo {count} items due to changes or errors.'**
  String planUndoSkipped(String count);

  /// No description provided for @homeReadBrief.
  ///
  /// In en, this message translates to:
  /// **'Read full recap'**
  String get homeReadBrief;

  /// No description provided for @settingsLandscape.
  ///
  /// In en, this message translates to:
  /// **'Landscape'**
  String get settingsLandscape;

  /// No description provided for @landscapeEnable.
  ///
  /// In en, this message translates to:
  /// **'Show on Home'**
  String get landscapeEnable;

  /// No description provided for @landscapePreview.
  ///
  /// In en, this message translates to:
  /// **'Interactive preview'**
  String get landscapePreview;

  /// No description provided for @homeDamavand.
  ///
  /// In en, this message translates to:
  /// **'Damavand'**
  String get homeDamavand;

  /// No description provided for @homeTools.
  ///
  /// In en, this message translates to:
  /// **'My tools'**
  String get homeTools;

  /// No description provided for @homeDueCount.
  ///
  /// In en, this message translates to:
  /// **'{count} due'**
  String homeDueCount(String count);

  /// No description provided for @homeHi.
  ///
  /// In en, this message translates to:
  /// **'Hello'**
  String get homeHi;

  /// No description provided for @homeMorning.
  ///
  /// In en, this message translates to:
  /// **'Morning'**
  String get homeMorning;

  /// No description provided for @homeEvening.
  ///
  /// In en, this message translates to:
  /// **'Evening'**
  String get homeEvening;

  /// No description provided for @homeNight.
  ///
  /// In en, this message translates to:
  /// **'Good night'**
  String get homeNight;

  /// No description provided for @homeHey.
  ///
  /// In en, this message translates to:
  /// **'Hi'**
  String get homeHey;

  /// No description provided for @homeRefreshBrief.
  ///
  /// In en, this message translates to:
  /// **'Refresh recap'**
  String get homeRefreshBrief;

  /// No description provided for @planOccasionsTitle.
  ///
  /// In en, this message translates to:
  /// **'Birthdays & occasions'**
  String get planOccasionsTitle;

  /// No description provided for @planOccasionsAbout.
  ///
  /// In en, this message translates to:
  /// **'Birthdays, anniversaries and your own occasions, with Persian and Gregorian dates, age and anniversary counts, advance reminders and gift notes.'**
  String get planOccasionsAbout;

  /// No description provided for @reminderDailyShort.
  ///
  /// In en, this message translates to:
  /// **'Daily'**
  String get reminderDailyShort;

  /// No description provided for @libraryTagsHint.
  ///
  /// In en, this message translates to:
  /// **'Colour and name what you file'**
  String get libraryTagsHint;

  /// No description provided for @libraryTrashHint.
  ///
  /// In en, this message translates to:
  /// **'Kept for 30 days'**
  String get libraryTrashHint;

  /// No description provided for @libraryTagCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No tags yet} =1{1 tag} other{{count} tags}}'**
  String libraryTagCount(int count);

  /// No description provided for @libraryThreadCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No threads yet} =1{1 thread} other{{count} threads}}'**
  String libraryThreadCount(int count);

  /// No description provided for @libraryTrashCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{Empty} =1{1 note · kept 30 days} other{{count} notes · kept 30 days}}'**
  String libraryTrashCount(int count);

  /// No description provided for @toolsSectionPrivate.
  ///
  /// In en, this message translates to:
  /// **'Private'**
  String get toolsSectionPrivate;

  /// No description provided for @intelligenceStateOn.
  ///
  /// In en, this message translates to:
  /// **'On · {provider}'**
  String intelligenceStateOn(String provider);

  /// No description provided for @intelligenceAbilitiesOn.
  ///
  /// In en, this message translates to:
  /// **'{count} of {total} abilities working'**
  String intelligenceAbilitiesOn(String count, String total);

  /// No description provided for @intelligenceStateOffShort.
  ///
  /// In en, this message translates to:
  /// **'Nothing leaves this phone'**
  String get intelligenceStateOffShort;

  /// No description provided for @languagePreviewTitle.
  ///
  /// In en, this message translates to:
  /// **'How it will look'**
  String get languagePreviewTitle;

  /// No description provided for @languagePreviewNote.
  ///
  /// In en, this message translates to:
  /// **'Call the landlord about the heating before Friday'**
  String get languagePreviewNote;

  /// No description provided for @calendar.
  ///
  /// In en, this message translates to:
  /// **'Calendar'**
  String get calendar;

  /// No description provided for @calendarPersian.
  ///
  /// In en, this message translates to:
  /// **'Solar Hijri'**
  String get calendarPersian;

  /// No description provided for @calendarGregorian.
  ///
  /// In en, this message translates to:
  /// **'Gregorian'**
  String get calendarGregorian;

  /// No description provided for @openSettings.
  ///
  /// In en, this message translates to:
  /// **'Open settings'**
  String get openSettings;

  /// No description provided for @chatNetworkError.
  ///
  /// In en, this message translates to:
  /// **'Could not reach the service. Check your connection and try again.'**
  String get chatNetworkError;

  /// No description provided for @chatTimeout.
  ///
  /// In en, this message translates to:
  /// **'The service took too long to respond. Your message is kept; try again.'**
  String get chatTimeout;

  /// No description provided for @chatAuthError.
  ///
  /// In en, this message translates to:
  /// **'The service rejected access. Check your API key and account permissions.'**
  String get chatAuthError;

  /// No description provided for @chatRateLimited.
  ///
  /// In en, this message translates to:
  /// **'The service limit was reached. Wait a little and try again.'**
  String get chatRateLimited;

  /// No description provided for @chatServiceError.
  ///
  /// In en, this message translates to:
  /// **'The service is temporarily unavailable. Try again later.'**
  String get chatServiceError;

  /// No description provided for @appTitle.
  ///
  /// In en, this message translates to:
  /// **'Nex'**
  String get appTitle;

  /// No description provided for @capture.
  ///
  /// In en, this message translates to:
  /// **'Capture'**
  String get capture;

  /// No description provided for @captureHint.
  ///
  /// In en, this message translates to:
  /// **'What\'s on your mind?'**
  String get captureHint;

  /// No description provided for @homeMenuLayout.
  ///
  /// In en, this message translates to:
  /// **'Control Center'**
  String get homeMenuLayout;

  /// No description provided for @layoutTitle.
  ///
  /// In en, this message translates to:
  /// **'Control Center'**
  String get layoutTitle;

  /// No description provided for @controlCenterDisplay.
  ///
  /// In en, this message translates to:
  /// **'Display and card size'**
  String get controlCenterDisplay;

  /// No description provided for @controlCenterSections.
  ///
  /// In en, this message translates to:
  /// **'Home sections'**
  String get controlCenterSections;

  /// No description provided for @controlCenterCustomizeHint.
  ///
  /// In en, this message translates to:
  /// **'Drag to reorder controls or hide the ones you do not use.'**
  String get controlCenterCustomizeHint;

  /// No description provided for @controlCenterReset.
  ///
  /// In en, this message translates to:
  /// **'Reset to default'**
  String get controlCenterReset;

  /// No description provided for @controlCenterEmpty.
  ///
  /// In en, this message translates to:
  /// **'No controls shown. Customize Control Center in Appearance settings.'**
  String get controlCenterEmpty;

  /// No description provided for @layoutSubtitle.
  ///
  /// In en, this message translates to:
  /// **'What sits above your notes.'**
  String get layoutSubtitle;

  /// No description provided for @layoutGreeting.
  ///
  /// In en, this message translates to:
  /// **'Greeting'**
  String get layoutGreeting;

  /// No description provided for @layoutDaySummary.
  ///
  /// In en, this message translates to:
  /// **'Recap'**
  String get layoutDaySummary;

  /// No description provided for @layoutSearchField.
  ///
  /// In en, this message translates to:
  /// **'Search box'**
  String get layoutSearchField;

  /// No description provided for @layoutTagRow.
  ///
  /// In en, this message translates to:
  /// **'Tag row'**
  String get layoutTagRow;

  /// No description provided for @layoutConsoleSections.
  ///
  /// In en, this message translates to:
  /// **'Sections'**
  String get layoutConsoleSections;

  /// No description provided for @layoutRandomTheme.
  ///
  /// In en, this message translates to:
  /// **'Random theme'**
  String get layoutRandomTheme;

  /// No description provided for @layoutShowSection.
  ///
  /// In en, this message translates to:
  /// **'On the home screen'**
  String get layoutShowSection;

  /// No description provided for @layoutLookSection.
  ///
  /// In en, this message translates to:
  /// **'Look'**
  String get layoutLookSection;

  /// No description provided for @chatAboutGroup.
  ///
  /// In en, this message translates to:
  /// **'About {label} · {count} notes'**
  String chatAboutGroup(String label, int count);

  /// No description provided for @groupActions.
  ///
  /// In en, this message translates to:
  /// **'Group actions'**
  String get groupActions;

  /// No description provided for @groupAsk.
  ///
  /// In en, this message translates to:
  /// **'Ask about these'**
  String get groupAsk;

  /// No description provided for @groupDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete this group'**
  String get groupDelete;

  /// No description provided for @groupDeleteBody.
  ///
  /// In en, this message translates to:
  /// **'{count} notes move to Trash. You can put them back from Library → Trash.'**
  String groupDeleteBody(int count);

  /// No description provided for @groupDeleted.
  ///
  /// In en, this message translates to:
  /// **'{count} notes deleted'**
  String groupDeleted(int count);

  /// No description provided for @assistantVoiceGroup.
  ///
  /// In en, this message translates to:
  /// **'How it talks'**
  String get assistantVoiceGroup;

  /// No description provided for @assistantReachGroup.
  ///
  /// In en, this message translates to:
  /// **'Access'**
  String get assistantReachGroup;

  /// Says that the assistant's name and introduction reach the AI provider
  ///
  /// In en, this message translates to:
  /// **'This name is sent with assistant requests. Your separate profile name stays on this device.'**
  String get assistantAboutYouNote;

  /// No description provided for @assistantAboutYouGroup.
  ///
  /// In en, this message translates to:
  /// **'Personalization'**
  String get assistantAboutYouGroup;

  /// No description provided for @assistantProfileIntro.
  ///
  /// In en, this message translates to:
  /// **'Choose how the assistant addresses you and how it responds. A short introduction is available separately in Memory.'**
  String get assistantProfileIntro;

  /// No description provided for @assistantCallMe.
  ///
  /// In en, this message translates to:
  /// **'What should it call you?'**
  String get assistantCallMe;

  /// No description provided for @assistantCallMeHint.
  ///
  /// In en, this message translates to:
  /// **'Your preferred name'**
  String get assistantCallMeHint;

  /// No description provided for @assistantAboutMe.
  ///
  /// In en, this message translates to:
  /// **'A short introduction'**
  String get assistantAboutMe;

  /// No description provided for @assistantAboutMeHint.
  ///
  /// In en, this message translates to:
  /// **'What should the assistant know about you?'**
  String get assistantAboutMeHint;

  /// No description provided for @assistantResponseStyle.
  ///
  /// In en, this message translates to:
  /// **'Response style'**
  String get assistantResponseStyle;

  /// No description provided for @assistantStyleNatural.
  ///
  /// In en, this message translates to:
  /// **'Natural'**
  String get assistantStyleNatural;

  /// No description provided for @assistantStyleFriendly.
  ///
  /// In en, this message translates to:
  /// **'Friendly'**
  String get assistantStyleFriendly;

  /// No description provided for @assistantStyleFormal.
  ///
  /// In en, this message translates to:
  /// **'Formal'**
  String get assistantStyleFormal;

  /// No description provided for @assistantStyleSerious.
  ///
  /// In en, this message translates to:
  /// **'Serious'**
  String get assistantStyleSerious;

  /// No description provided for @assistantStyleRomantic.
  ///
  /// In en, this message translates to:
  /// **'Romantic'**
  String get assistantStyleRomantic;

  /// No description provided for @assistantStyleCustom.
  ///
  /// In en, this message translates to:
  /// **'Custom'**
  String get assistantStyleCustom;

  /// Heading of the portrait section in the profile.
  ///
  /// In en, this message translates to:
  /// **'Your writing portrait'**
  String get portraitTitle;

  /// No description provided for @portraitSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Read from how and what you write.'**
  String get portraitSubtitle;

  /// Locked portrait: notes still needed.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 more note to unlock your portrait} other{{count} more notes to unlock your portrait}}'**
  String portraitLocked(int count);

  /// Locked portrait: different days with a note still needed.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{…and notes on 1 more day.} other{…and notes on {count} more days.}}'**
  String portraitLockedDays(int count);

  /// No description provided for @portraitRhythm.
  ///
  /// In en, this message translates to:
  /// **'When you write'**
  String get portraitRhythm;

  /// No description provided for @portraitMorning.
  ///
  /// In en, this message translates to:
  /// **'Morning'**
  String get portraitMorning;

  /// No description provided for @portraitAfternoon.
  ///
  /// In en, this message translates to:
  /// **'Afternoon'**
  String get portraitAfternoon;

  /// No description provided for @portraitEvening.
  ///
  /// In en, this message translates to:
  /// **'Evening'**
  String get portraitEvening;

  /// No description provided for @portraitNight.
  ///
  /// In en, this message translates to:
  /// **'Night'**
  String get portraitNight;

  /// No description provided for @portraitPeakMorning.
  ///
  /// In en, this message translates to:
  /// **'An early writer: most of your notes come before noon.'**
  String get portraitPeakMorning;

  /// No description provided for @portraitPeakAfternoon.
  ///
  /// In en, this message translates to:
  /// **'Most of your notes are written in the afternoon.'**
  String get portraitPeakAfternoon;

  /// No description provided for @portraitPeakEvening.
  ///
  /// In en, this message translates to:
  /// **'An evening writer: most of your notes come after five.'**
  String get portraitPeakEvening;

  /// No description provided for @portraitPeakNight.
  ///
  /// In en, this message translates to:
  /// **'A night owl: most of your notes come after ten.'**
  String get portraitPeakNight;

  /// No description provided for @portraitNotes.
  ///
  /// In en, this message translates to:
  /// **'Notes'**
  String get portraitNotes;

  /// No description provided for @portraitActiveDays.
  ///
  /// In en, this message translates to:
  /// **'Days active, last 30'**
  String get portraitActiveDays;

  /// No description provided for @portraitTicked.
  ///
  /// In en, this message translates to:
  /// **'Checklist items done'**
  String get portraitTicked;

  /// No description provided for @portraitTopics.
  ///
  /// In en, this message translates to:
  /// **'Tags'**
  String get portraitTopics;

  /// No description provided for @portraitKinds.
  ///
  /// In en, this message translates to:
  /// **'What you keep'**
  String get portraitKinds;

  /// Button that asks the AI to write the portrait.
  ///
  /// In en, this message translates to:
  /// **'Write my portrait'**
  String get portraitWrite;

  /// No description provided for @portraitRewrite.
  ///
  /// In en, this message translates to:
  /// **'Write again'**
  String get portraitRewrite;

  /// Under the portrait button.
  ///
  /// In en, this message translates to:
  /// **'Writing it sends a sample of up to {count} of your notes to your AI provider, once.'**
  String portraitPrivacy(String count);

  /// No description provided for @portraitNeedsAi.
  ///
  /// In en, this message translates to:
  /// **'Choose an AI provider in Settings › Intelligence for a written portrait.'**
  String get portraitNeedsAi;

  /// No description provided for @portraitWriting.
  ///
  /// In en, this message translates to:
  /// **'Reading your notes…'**
  String get portraitWriting;

  /// No description provided for @portraitFailed.
  ///
  /// In en, this message translates to:
  /// **'The portrait couldn\'t be written. Try again in a while.'**
  String get portraitFailed;

  /// No description provided for @portraitStrengths.
  ///
  /// In en, this message translates to:
  /// **'Strengths'**
  String get portraitStrengths;

  /// No description provided for @portraitInvitation.
  ///
  /// In en, this message translates to:
  /// **'One thing to try'**
  String get portraitInvitation;

  /// Footer of a written portrait.
  ///
  /// In en, this message translates to:
  /// **'Written {date} from {count} notes'**
  String portraitWritten(String date, String count);

  /// No description provided for @portraitDisclaimer.
  ///
  /// In en, this message translates to:
  /// **'A reflection of your notes, not a test or a diagnosis.'**
  String get portraitDisclaimer;

  /// No description provided for @portraitStreak.
  ///
  /// In en, this message translates to:
  /// **'Day streak'**
  String get portraitStreak;

  /// No description provided for @portraitLast30.
  ///
  /// In en, this message translates to:
  /// **'The last 30 days'**
  String get portraitLast30;

  /// No description provided for @portraitShape.
  ///
  /// In en, this message translates to:
  /// **'Your shape'**
  String get portraitShape;

  /// Profile portrait: the longest run of days in a row with a note.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Your longest run: 1 day} other{Your longest run: {count} days}}'**
  String portraitBestStreak(int count);

  /// Disclosure log purpose for the profile portrait.
  ///
  /// In en, this message translates to:
  /// **'Writing portrait'**
  String get disclosurePortrait;

  /// No description provided for @settingsPersonalization.
  ///
  /// In en, this message translates to:
  /// **'Personalization'**
  String get settingsPersonalization;

  /// No description provided for @settingsUsingNex.
  ///
  /// In en, this message translates to:
  /// **'Using Nex'**
  String get settingsUsingNex;

  /// No description provided for @settingsPrivacyAndData.
  ///
  /// In en, this message translates to:
  /// **'Privacy and data'**
  String get settingsPrivacyAndData;

  /// No description provided for @timelineScrollToTop.
  ///
  /// In en, this message translates to:
  /// **'Scroll to top'**
  String get timelineScrollToTop;

  /// No description provided for @homeProfileMenu.
  ///
  /// In en, this message translates to:
  /// **'Profile menu'**
  String get homeProfileMenu;

  /// No description provided for @planRecurringItem.
  ///
  /// In en, this message translates to:
  /// **'Recurring item'**
  String get planRecurringItem;

  /// No description provided for @planRecurringItems.
  ///
  /// In en, this message translates to:
  /// **'Recurring items'**
  String get planRecurringItems;

  /// No description provided for @planScheduledNote.
  ///
  /// In en, this message translates to:
  /// **'Scheduled note'**
  String get planScheduledNote;

  /// No description provided for @planScheduledNotes.
  ///
  /// In en, this message translates to:
  /// **'Scheduled notes'**
  String get planScheduledNotes;

  /// No description provided for @planNoteReminder.
  ///
  /// In en, this message translates to:
  /// **'Note reminder'**
  String get planNoteReminder;

  /// No description provided for @planReminders.
  ///
  /// In en, this message translates to:
  /// **'Reminders'**
  String get planReminders;

  /// No description provided for @planArchiveReturn.
  ///
  /// In en, this message translates to:
  /// **'Archive return'**
  String get planArchiveReturn;

  /// No description provided for @planMoveOrSnooze.
  ///
  /// In en, this message translates to:
  /// **'Move or snooze'**
  String get planMoveOrSnooze;

  /// No description provided for @planAdvanceAlert.
  ///
  /// In en, this message translates to:
  /// **'Advance alert'**
  String get planAdvanceAlert;

  /// No description provided for @planOptional.
  ///
  /// In en, this message translates to:
  /// **'Optional'**
  String get planOptional;

  /// No description provided for @planReminderDone.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get planReminderDone;

  /// No description provided for @planActualDue.
  ///
  /// In en, this message translates to:
  /// **'Actual due: {when}'**
  String planActualDue(String when);

  /// No description provided for @planMovedFrom.
  ///
  /// In en, this message translates to:
  /// **'Moved from {when}'**
  String planMovedFrom(String when);

  /// No description provided for @planAdvanceFrom.
  ///
  /// In en, this message translates to:
  /// **'Advance alert from {when}'**
  String planAdvanceFrom(String when);

  /// No description provided for @planTimelineArrival.
  ///
  /// In en, this message translates to:
  /// **'Appears in timeline at {when}'**
  String planTimelineArrival(String when);

  /// No description provided for @planArchiveReturnDetail.
  ///
  /// In en, this message translates to:
  /// **'Returns to timeline from Archive'**
  String get planArchiveReturnDetail;

  /// No description provided for @planNudgeWithMemories.
  ///
  /// In en, this message translates to:
  /// **'Only if something is waiting or a memory matches'**
  String get planNudgeWithMemories;

  /// No description provided for @planNudgeWithoutMemories.
  ///
  /// In en, this message translates to:
  /// **'Only if something is waiting — quiet days stay silent'**
  String get planNudgeWithoutMemories;

  /// No description provided for @planNudgeExplanation.
  ///
  /// In en, this message translates to:
  /// **'Optional daily check-in. It only notifies when something is waiting or a memory matches — quiet days stay silent.'**
  String get planNudgeExplanation;

  /// No description provided for @planPreviousPeriod.
  ///
  /// In en, this message translates to:
  /// **'Previous'**
  String get planPreviousPeriod;

  /// No description provided for @planNextPeriod.
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get planNextPeriod;

  /// No description provided for @planLoanDue.
  ///
  /// In en, this message translates to:
  /// **'Loan due'**
  String get planLoanDue;

  /// No description provided for @planLoanDues.
  ///
  /// In en, this message translates to:
  /// **'Lent & borrowed'**
  String get planLoanDues;

  /// No description provided for @planLoanDuesRetry.
  ///
  /// In en, this message translates to:
  /// **'Retry loading loan due dates'**
  String get planLoanDuesRetry;

  /// No description provided for @planDateOnly.
  ///
  /// In en, this message translates to:
  /// **'Date only'**
  String get planDateOnly;

  /// No description provided for @planLoanReceivable.
  ///
  /// In en, this message translates to:
  /// **'Receivable due'**
  String get planLoanReceivable;

  /// No description provided for @planLoanPayable.
  ///
  /// In en, this message translates to:
  /// **'Payment due'**
  String get planLoanPayable;

  /// No description provided for @planWeek.
  ///
  /// In en, this message translates to:
  /// **'Week'**
  String get planWeek;

  /// No description provided for @planMonthCurrent.
  ///
  /// In en, this message translates to:
  /// **'This month'**
  String get planMonthCurrent;

  /// No description provided for @planMonthOpenDay.
  ///
  /// In en, this message translates to:
  /// **'Go to day plan'**
  String get planMonthOpenDay;

  /// No description provided for @planMonthDayEmpty.
  ///
  /// In en, this message translates to:
  /// **'No events this day'**
  String get planMonthDayEmpty;

  /// No description provided for @planMonthEvents.
  ///
  /// In en, this message translates to:
  /// **'Month events'**
  String get planMonthEvents;

  /// No description provided for @planMonthExpand.
  ///
  /// In en, this message translates to:
  /// **'Show month events'**
  String get planMonthExpand;

  /// No description provided for @planMonthCollapse.
  ///
  /// In en, this message translates to:
  /// **'Collapse month events'**
  String get planMonthCollapse;

  /// No description provided for @planMonthEmpty.
  ///
  /// In en, this message translates to:
  /// **'No events this month'**
  String get planMonthEmpty;

  /// No description provided for @planMonthIncomplete.
  ///
  /// In en, this message translates to:
  /// **'Some events could not be loaded.'**
  String get planMonthIncomplete;

  /// No description provided for @planMonthAllDay.
  ///
  /// In en, this message translates to:
  /// **'All day'**
  String get planMonthAllDay;

  /// No description provided for @planMonthPast.
  ///
  /// In en, this message translates to:
  /// **'Past'**
  String get planMonthPast;

  /// No description provided for @planMonthLoading.
  ///
  /// In en, this message translates to:
  /// **'Loading events…'**
  String get planMonthLoading;

  /// No description provided for @planMonth.
  ///
  /// In en, this message translates to:
  /// **'Month'**
  String get planMonth;

  /// No description provided for @planAgendaCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 item} other{{count} items}}'**
  String planAgendaCount(int count);

  /// No description provided for @planNothingScheduled.
  ///
  /// In en, this message translates to:
  /// **'Nothing scheduled for this day.'**
  String get planNothingScheduled;

  /// No description provided for @planNoEntriesOfType.
  ///
  /// In en, this message translates to:
  /// **'Nothing of this type on this day.'**
  String get planNoEntriesOfType;

  /// No description provided for @planShowAllTypes.
  ///
  /// In en, this message translates to:
  /// **'Show all types'**
  String get planShowAllTypes;

  /// No description provided for @planNotesRetry.
  ///
  /// In en, this message translates to:
  /// **'Retry loading notes'**
  String get planNotesRetry;

  /// No description provided for @planTitle.
  ///
  /// In en, this message translates to:
  /// **'Plan'**
  String get planTitle;

  /// No description provided for @profileTitle.
  ///
  /// In en, this message translates to:
  /// **'Profile'**
  String get profileTitle;

  /// No description provided for @profileOpenHint.
  ///
  /// In en, this message translates to:
  /// **'Photo, name, birthday, and bio'**
  String get profileOpenHint;

  /// No description provided for @profileChangePhoto.
  ///
  /// In en, this message translates to:
  /// **'Change profile photo'**
  String get profileChangePhoto;

  /// No description provided for @profileRemovePhoto.
  ///
  /// In en, this message translates to:
  /// **'Remove photo'**
  String get profileRemovePhoto;

  /// No description provided for @profilePhotoFailed.
  ///
  /// In en, this message translates to:
  /// **'The profile photo could not be saved.'**
  String get profilePhotoFailed;

  /// No description provided for @profileBirthday.
  ///
  /// In en, this message translates to:
  /// **'Birthday'**
  String get profileBirthday;

  /// No description provided for @profileBirthdayEmpty.
  ///
  /// In en, this message translates to:
  /// **'Not set'**
  String get profileBirthdayEmpty;

  /// No description provided for @profileBio.
  ///
  /// In en, this message translates to:
  /// **'Bio'**
  String get profileBio;

  /// No description provided for @profileBioHint.
  ///
  /// In en, this message translates to:
  /// **'A few words about you'**
  String get profileBioHint;

  /// No description provided for @profilePhotoTitle.
  ///
  /// In en, this message translates to:
  /// **'Profile photo'**
  String get profilePhotoTitle;

  /// No description provided for @profilePhotoGallery.
  ///
  /// In en, this message translates to:
  /// **'Choose from gallery'**
  String get profilePhotoGallery;

  /// No description provided for @profilePhotoCamera.
  ///
  /// In en, this message translates to:
  /// **'Take a photo'**
  String get profilePhotoCamera;

  /// No description provided for @profileAge.
  ///
  /// In en, this message translates to:
  /// **'{age} years old'**
  String profileAge(String age);

  /// No description provided for @profileBirthdayToday.
  ///
  /// In en, this message translates to:
  /// **'Happy birthday!'**
  String get profileBirthdayToday;

  /// No description provided for @profileBirthdayTomorrow.
  ///
  /// In en, this message translates to:
  /// **'Birthday tomorrow'**
  String get profileBirthdayTomorrow;

  /// No description provided for @profileBirthdayIn.
  ///
  /// In en, this message translates to:
  /// **'Birthday in {days} days'**
  String profileBirthdayIn(String days);

  /// No description provided for @securityTitle.
  ///
  /// In en, this message translates to:
  /// **'Security'**
  String get securityTitle;

  /// No description provided for @securityAppLock.
  ///
  /// In en, this message translates to:
  /// **'App lock'**
  String get securityAppLock;

  /// No description provided for @securityOff.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get securityOff;

  /// No description provided for @securityDevicePasscode.
  ///
  /// In en, this message translates to:
  /// **'Device passcode'**
  String get securityDevicePasscode;

  /// No description provided for @securityDevicePasscodeSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Unlock Nex with your phone or computer passcode, PIN, or pattern.'**
  String get securityDevicePasscodeSubtitle;

  /// No description provided for @securityBiometric.
  ///
  /// In en, this message translates to:
  /// **'Fingerprint or biometrics'**
  String get securityBiometric;

  /// No description provided for @securityBiometricSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Require an enrolled fingerprint, face, or Windows Hello instead of passcode fallback.'**
  String get securityBiometricSubtitle;

  /// No description provided for @securityLocalOnly.
  ///
  /// In en, this message translates to:
  /// **'Authentication is handled by your device. Nex never receives or stores your passcode or biometric data.'**
  String get securityLocalOnly;

  /// No description provided for @securityScreenshotBlocked.
  ///
  /// In en, this message translates to:
  /// **'While the lock is on, the recent-apps screen shows Nex blank, and nothing can be captured while it is locked. Open and in front of you, it is your own screen to capture.'**
  String get securityScreenshotBlocked;

  /// Small label at the top of the sponsor card, saying what it is
  ///
  /// In en, this message translates to:
  /// **'SPONSORED'**
  String get sponsorLabel;

  /// Tooltip of the sponsor card's dismiss button
  ///
  /// In en, this message translates to:
  /// **'Hide this'**
  String get sponsorDismiss;

  /// Settings row that opens the OS notification-channel screen for reminders
  ///
  /// In en, this message translates to:
  /// **'Reminder sound'**
  String get notificationSoundReminders;

  /// Settings row that opens the OS notification-channel screen for the daily digest
  ///
  /// In en, this message translates to:
  /// **'Daily nudge sound'**
  String get notificationSoundDaily;

  /// Explains that the sound choice lives in the OS settings
  ///
  /// In en, this message translates to:
  /// **'Sound, vibration and importance, in Android settings'**
  String get notificationSoundSubtitle;

  /// Shown when the OS notification settings could not be opened
  ///
  /// In en, this message translates to:
  /// **'This phone has no screen for that.'**
  String get notificationSoundUnavailable;

  /// Title of the widget settings screen and its row in Settings
  ///
  /// In en, this message translates to:
  /// **'Home screen widgets'**
  String get widgetSettingsTitle;

  /// No description provided for @widgetSettingsCapturePair.
  ///
  /// In en, this message translates to:
  /// **'Second shortcut in compact Capture'**
  String get widgetSettingsCapturePair;

  /// No description provided for @widgetSettingsPlanTitles.
  ///
  /// In en, this message translates to:
  /// **'Show titles in Today in Plan'**
  String get widgetSettingsPlanTitles;

  /// No description provided for @widgetSettingsPlanTitlesHint.
  ///
  /// In en, this message translates to:
  /// **'Times and item types stay visible when your agenda is shown.'**
  String get widgetSettingsPlanTitlesHint;

  /// Explains what the widget settings do
  ///
  /// In en, this message translates to:
  /// **'Choose which notes the Timeline widget shows.'**
  String get widgetSettingsIntro;

  /// Heading above the note-type filter chips
  ///
  /// In en, this message translates to:
  /// **'Kinds of note'**
  String get widgetSettingsKinds;

  /// Chip that clears the note-type filter
  ///
  /// In en, this message translates to:
  /// **'Everything'**
  String get widgetSettingsEverything;

  /// Heading above the tag filter chips
  ///
  /// In en, this message translates to:
  /// **'Tag'**
  String get widgetSettingsTag;

  /// Chip that clears the tag filter
  ///
  /// In en, this message translates to:
  /// **'Any tag'**
  String get widgetSettingsAnyTag;

  /// Shown in place of the tag chips when the library has no tags
  ///
  /// In en, this message translates to:
  /// **'No tags yet.'**
  String get widgetSettingsNoTags;

  /// Explains the bounded scan the filtered widget does
  ///
  /// In en, this message translates to:
  /// **'With a filter on, the widget shows matches from your most recent notes rather than searching the whole library.'**
  String get widgetSettingsScanNote;

  /// Switch that floats pinned notes to the top of the widget
  ///
  /// In en, this message translates to:
  /// **'Pinned notes first'**
  String get widgetSettingsPinnedFirst;

  /// Explains both sides of the pinned-first switch
  ///
  /// In en, this message translates to:
  /// **'On, pinned notes sit at the top the way they do in Nex. Off, they stay wherever their own date puts them, as though they were not pinned.'**
  String get widgetSettingsPinnedFirstHint;

  /// Switch that lets the widget keep showing notes while the app lock is closed
  ///
  /// In en, this message translates to:
  /// **'Show widget content while Nex is locked'**
  String get widgetSettingsWhenLocked;

  /// Explains both sides of the show-while-locked switch
  ///
  /// In en, this message translates to:
  /// **'Notes, recaps, and your Plan agenda stay visible on the home screen when this is on.'**
  String get widgetSettingsWhenLockedHint;

  /// Tooltip of the lock button on the timeline
  ///
  /// In en, this message translates to:
  /// **'Lock now'**
  String get securityLockNow;

  /// Security row that chooses when the app lock re-arms
  ///
  /// In en, this message translates to:
  /// **'Lock when'**
  String get securityLockWhen;

  /// App lock re-arms the moment the app is backgrounded
  ///
  /// In en, this message translates to:
  /// **'As soon as I leave'**
  String get securityLockImmediately;

  /// Explains the immediate lock timing
  ///
  /// In en, this message translates to:
  /// **'Every time Nex goes to the background'**
  String get securityLockImmediatelyHint;

  /// App lock re-arms only after a delay
  ///
  /// In en, this message translates to:
  /// **'After a while'**
  String get securityLockAfterTitle;

  /// Summary of the delayed lock timing on the security row
  ///
  /// In en, this message translates to:
  /// **'After {delay}'**
  String securityLockAfter(String delay);

  /// Explains the delayed lock timing
  ///
  /// In en, this message translates to:
  /// **'A quick trip to another app will not ask again'**
  String get securityLockAfterHint;

  /// App lock re-arms only on the explicit lock button
  ///
  /// In en, this message translates to:
  /// **'Only when I ask'**
  String get securityLockManual;

  /// Explains the manual lock timing
  ///
  /// In en, this message translates to:
  /// **'Nex stays open until you tap the lock'**
  String get securityLockManualHint;

  /// Heading on the Security page when the app lock is on
  ///
  /// In en, this message translates to:
  /// **'Nex asks before it opens'**
  String get securityStateOn;

  /// Heading on the Security page when the app lock is off
  ///
  /// In en, this message translates to:
  /// **'Nex opens without asking'**
  String get securityStateOff;

  /// A lock delay under a minute
  ///
  /// In en, this message translates to:
  /// **'{count} seconds'**
  String securityLockSeconds(int count);

  /// A lock delay in minutes
  ///
  /// In en, this message translates to:
  /// **'{count} minutes'**
  String securityLockMinutes(int count);

  /// A lock delay in hours
  ///
  /// In en, this message translates to:
  /// **'{count} hour'**
  String securityLockHours(int count);

  /// No description provided for @securityPasscodeUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Set up a device passcode, PIN, or pattern first.'**
  String get securityPasscodeUnavailable;

  /// No description provided for @securityBiometricUnavailable.
  ///
  /// In en, this message translates to:
  /// **'No enrolled fingerprint or other biometric was found.'**
  String get securityBiometricUnavailable;

  /// Under the lock, or on the Security page, when the phone has paused fingerprint attempts for a short while after too many failures
  ///
  /// In en, this message translates to:
  /// **'Too many tries. Wait a moment, then try again.'**
  String get securityLockedOut;

  /// When the phone has turned the fingerprint off until its own PIN, pattern or password is entered
  ///
  /// In en, this message translates to:
  /// **'Too many tries. Unlock your phone with its PIN, pattern or password, then try again.'**
  String get securityLockedOutHard;

  /// Reason shown in the system fingerprint prompt when someone changes the lock to close later or only on request
  ///
  /// In en, this message translates to:
  /// **'Confirm it is you to lock less often'**
  String get securityConfirmWeaker;

  /// No description provided for @securityAuthenticateReason.
  ///
  /// In en, this message translates to:
  /// **'Unlock Nex to protect your notes'**
  String get securityAuthenticateReason;

  /// No description provided for @securityLockedTitle.
  ///
  /// In en, this message translates to:
  /// **'Nex is locked'**
  String get securityLockedTitle;

  /// No description provided for @securityLockedSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Authenticate with your device to open your notes.'**
  String get securityLockedSubtitle;

  /// No description provided for @securityUnlock.
  ///
  /// In en, this message translates to:
  /// **'Unlock'**
  String get securityUnlock;

  /// No description provided for @pinLimitReached.
  ///
  /// In en, this message translates to:
  /// **'You can pin up to 5 notes'**
  String get pinLimitReached;

  /// Confirms a single pin from a swipe or the hold menu
  ///
  /// In en, this message translates to:
  /// **'Pinned'**
  String get notePinned;

  /// Action on a pin banner: scroll to the pinned cards
  ///
  /// In en, this message translates to:
  /// **'Show pinned'**
  String get showPinned;

  /// No description provided for @storageModels.
  ///
  /// In en, this message translates to:
  /// **'Offline model'**
  String get storageModels;

  /// No description provided for @storageImages.
  ///
  /// In en, this message translates to:
  /// **'Photos'**
  String get storageImages;

  /// No description provided for @storageAudio.
  ///
  /// In en, this message translates to:
  /// **'Recordings'**
  String get storageAudio;

  /// No description provided for @storageBackups.
  ///
  /// In en, this message translates to:
  /// **'Backups'**
  String get storageBackups;

  /// No description provided for @storageNotes.
  ///
  /// In en, this message translates to:
  /// **'Notes and index'**
  String get storageNotes;

  /// No description provided for @storageOther.
  ///
  /// In en, this message translates to:
  /// **'Other files'**
  String get storageOther;

  /// No description provided for @storageEmpty.
  ///
  /// In en, this message translates to:
  /// **'Nothing stored yet.'**
  String get storageEmpty;

  /// No description provided for @remindRepeat.
  ///
  /// In en, this message translates to:
  /// **'Repeat'**
  String get remindRepeat;

  /// No description provided for @remindRepeatOnce.
  ///
  /// In en, this message translates to:
  /// **'Once'**
  String get remindRepeatOnce;

  /// No description provided for @remindRepeatDaily.
  ///
  /// In en, this message translates to:
  /// **'Every day'**
  String get remindRepeatDaily;

  /// No description provided for @remindRepeatWeekly.
  ///
  /// In en, this message translates to:
  /// **'Every week'**
  String get remindRepeatWeekly;

  /// No description provided for @remindRepeatingAt.
  ///
  /// In en, this message translates to:
  /// **'{when} · {repeat}'**
  String remindRepeatingAt(String when, String repeat);

  /// No description provided for @nudgeNotScheduled.
  ///
  /// In en, this message translates to:
  /// **'The daily nudge was turned on, but this phone would not take the alarm.'**
  String get nudgeNotScheduled;

  /// No description provided for @search.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get search;

  /// No description provided for @searchHint.
  ///
  /// In en, this message translates to:
  /// **'Search notes…'**
  String get searchHint;

  /// No description provided for @searchStart.
  ///
  /// In en, this message translates to:
  /// **'Start typing to find a note.'**
  String get searchStart;

  /// No description provided for @settings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settings;

  /// No description provided for @voice.
  ///
  /// In en, this message translates to:
  /// **'Voice'**
  String get voice;

  /// No description provided for @camera.
  ///
  /// In en, this message translates to:
  /// **'Camera'**
  String get camera;

  /// No description provided for @gallery.
  ///
  /// In en, this message translates to:
  /// **'Gallery'**
  String get gallery;

  /// No description provided for @photo.
  ///
  /// In en, this message translates to:
  /// **'Photo'**
  String get photo;

  /// No description provided for @file.
  ///
  /// In en, this message translates to:
  /// **'File'**
  String get file;

  /// No description provided for @text.
  ///
  /// In en, this message translates to:
  /// **'Text'**
  String get text;

  /// No description provided for @filters.
  ///
  /// In en, this message translates to:
  /// **'Filters'**
  String get filters;

  /// No description provided for @date.
  ///
  /// In en, this message translates to:
  /// **'Date'**
  String get date;

  /// No description provided for @clear.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get clear;

  /// No description provided for @resultCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No results} =1{1 result} other{{count} results}}'**
  String resultCount(int count);

  /// No description provided for @nothingMatches.
  ///
  /// In en, this message translates to:
  /// **'Nothing matches “{query}”.'**
  String nothingMatches(String query);

  /// No description provided for @closestThing.
  ///
  /// In en, this message translates to:
  /// **'The closest thing you wrote:'**
  String get closestThing;

  /// No description provided for @nothingClose.
  ///
  /// In en, this message translates to:
  /// **'Nothing close either.'**
  String get nothingClose;

  /// No description provided for @emptyPromise.
  ///
  /// In en, this message translates to:
  /// **'Anything you put here is kept.'**
  String get emptyPromise;

  /// No description provided for @emptySupport.
  ///
  /// In en, this message translates to:
  /// **'Nothing else is asked.'**
  String get emptySupport;

  /// No description provided for @emptyType.
  ///
  /// In en, this message translates to:
  /// **'type'**
  String get emptyType;

  /// No description provided for @emptySpeak.
  ///
  /// In en, this message translates to:
  /// **'speak'**
  String get emptySpeak;

  /// No description provided for @emptyPhotograph.
  ///
  /// In en, this message translates to:
  /// **'photograph'**
  String get emptyPhotograph;

  /// No description provided for @emptyNoSave.
  ///
  /// In en, this message translates to:
  /// **'There is no Save button.'**
  String get emptyNoSave;

  /// No description provided for @emptyAi.
  ///
  /// In en, this message translates to:
  /// **'It can also read what you capture — voice becomes text, photos give up their words, tags get suggested. A provider in Settings adds summaries and search.'**
  String get emptyAi;

  /// No description provided for @delete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get delete;

  /// No description provided for @addTag.
  ///
  /// In en, this message translates to:
  /// **'Add tag'**
  String get addTag;

  /// No description provided for @noteDeleted.
  ///
  /// In en, this message translates to:
  /// **'Note deleted'**
  String get noteDeleted;

  /// No description provided for @undo.
  ///
  /// In en, this message translates to:
  /// **'Undo'**
  String get undo;

  /// No description provided for @undoLastEdit.
  ///
  /// In en, this message translates to:
  /// **'Undo last edit'**
  String get undoLastEdit;

  /// No description provided for @redoEdit.
  ///
  /// In en, this message translates to:
  /// **'Redo edit'**
  String get redoEdit;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @restore.
  ///
  /// In en, this message translates to:
  /// **'Restore'**
  String get restore;

  /// No description provided for @rename.
  ///
  /// In en, this message translates to:
  /// **'Rename'**
  String get rename;

  /// No description provided for @merge.
  ///
  /// In en, this message translates to:
  /// **'Merge'**
  String get merge;

  /// Confirms merging one tag into another
  ///
  /// In en, this message translates to:
  /// **'Merge tags?'**
  String get mergeTagTitle;

  /// No description provided for @mergeTagBody.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 note carrying {source} moves to {target}.} other{{count} notes carrying {source} move to {target}.}}'**
  String mergeTagBody(int count, String source, String target);

  /// Said after a merge completed; the target keeps the notes
  ///
  /// In en, this message translates to:
  /// **'Merged into {target}'**
  String mergeTagDone(String target);

  /// Said after the ✕ on a note's tag chip; Undo re-adds it
  ///
  /// In en, this message translates to:
  /// **'Removed tag {tag}'**
  String tagRemoved(String tag);

  /// Timeline section for the pinned note
  ///
  /// In en, this message translates to:
  /// **'Pinned'**
  String get timelineGroupPinned;

  /// Timeline section for today
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get timelineGroupToday;

  /// Timeline section for yesterday
  ///
  /// In en, this message translates to:
  /// **'Yesterday'**
  String get timelineGroupYesterday;

  /// Timeline section for the last seven calendar days, excluding today and yesterday which have their own sections
  ///
  /// In en, this message translates to:
  /// **'Last 7 days'**
  String get timelineGroupRecentDays;

  /// Timeline section for the past seven days
  ///
  /// In en, this message translates to:
  /// **'Last week'**
  String get timelineGroupWeek;

  /// Timeline section for the past month
  ///
  /// In en, this message translates to:
  /// **'Last month'**
  String get timelineGroupMonth;

  /// Timeline section for everything before that
  ///
  /// In en, this message translates to:
  /// **'Older'**
  String get timelineGroupOlder;

  /// How many notes a collapsed section holds
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 note} other{{count} notes}}'**
  String timelineGroupCount(int count);

  /// No description provided for @tags.
  ///
  /// In en, this message translates to:
  /// **'Tags'**
  String get tags;

  /// No description provided for @tagActions.
  ///
  /// In en, this message translates to:
  /// **'Tag actions'**
  String get tagActions;

  /// No description provided for @noteCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No notes} =1{1 note} other{{count} notes}}'**
  String noteCount(int count);

  /// No description provided for @renameTag.
  ///
  /// In en, this message translates to:
  /// **'Rename tag'**
  String get renameTag;

  /// No description provided for @deleteTag.
  ///
  /// In en, this message translates to:
  /// **'Delete tag?'**
  String get deleteTag;

  /// No description provided for @deleteTagBody.
  ///
  /// In en, this message translates to:
  /// **'This removes the tag from notes. It never deletes the notes themselves.'**
  String get deleteTagBody;

  /// No description provided for @recentlyDeletedEmpty.
  ///
  /// In en, this message translates to:
  /// **'Nothing recently deleted.'**
  String get recentlyDeletedEmpty;

  /// No description provided for @appearance.
  ///
  /// In en, this message translates to:
  /// **'Appearance'**
  String get appearance;

  /// No description provided for @language.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get language;

  /// No description provided for @haptics.
  ///
  /// In en, this message translates to:
  /// **'Haptic feedback'**
  String get haptics;

  /// No description provided for @intelligence.
  ///
  /// In en, this message translates to:
  /// **'Intelligence'**
  String get intelligence;

  /// No description provided for @about.
  ///
  /// In en, this message translates to:
  /// **'About Nex'**
  String get about;

  /// No description provided for @localFirstTitle.
  ///
  /// In en, this message translates to:
  /// **'Stored locally'**
  String get localFirstTitle;

  /// No description provided for @localFirstBody.
  ///
  /// In en, this message translates to:
  /// **'Your notes are stored on this device at {path}'**
  String localFirstBody(String path);

  /// No description provided for @copyPath.
  ///
  /// In en, this message translates to:
  /// **'Copy data path'**
  String get copyPath;

  /// No description provided for @silenceTitle.
  ///
  /// In en, this message translates to:
  /// **'Silence is a feature'**
  String get silenceTitle;

  /// No description provided for @silenceBody.
  ///
  /// In en, this message translates to:
  /// **'Nex sends only the reminders and download notices you request. No engagement prompts or streaks.'**
  String get silenceBody;

  /// No description provided for @privacy.
  ///
  /// In en, this message translates to:
  /// **'Privacy'**
  String get privacy;

  /// No description provided for @privacyPolicy.
  ///
  /// In en, this message translates to:
  /// **'Privacy policy'**
  String get privacyPolicy;

  /// No description provided for @privacyBody.
  ///
  /// In en, this message translates to:
  /// **'Core capture and search do not collect or transmit your notes.'**
  String get privacyBody;

  /// No description provided for @shareDiagnostics.
  ///
  /// In en, this message translates to:
  /// **'Share diagnostics'**
  String get shareDiagnostics;

  /// No description provided for @shareDiagnosticsBody.
  ///
  /// In en, this message translates to:
  /// **'A local log of the last few crashes, in case something breaks. Nothing is sent anywhere unless you choose to share it here.'**
  String get shareDiagnosticsBody;

  /// No description provided for @noDiagnosticsYet.
  ///
  /// In en, this message translates to:
  /// **'Nothing to share yet'**
  String get noDiagnosticsYet;

  /// No description provided for @openSourceLicenses.
  ///
  /// In en, this message translates to:
  /// **'Open-source licences'**
  String get openSourceLicenses;

  /// Settings and gallery title for preset palettes
  ///
  /// In en, this message translates to:
  /// **'Theme'**
  String get theme;

  /// No description provided for @appearanceModeSetting.
  ///
  /// In en, this message translates to:
  /// **'Appearance mode'**
  String get appearanceModeSetting;

  /// No description provided for @themeViewAll.
  ///
  /// In en, this message translates to:
  /// **'View all'**
  String get themeViewAll;

  /// No description provided for @themeLight.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get themeLight;

  /// No description provided for @themeDark.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get themeDark;

  /// No description provided for @themeNight.
  ///
  /// In en, this message translates to:
  /// **'Night'**
  String get themeNight;

  /// No description provided for @themePreviewAppearance.
  ///
  /// In en, this message translates to:
  /// **'Preview appearance'**
  String get themePreviewAppearance;

  /// No description provided for @themePresetsPaused.
  ///
  /// In en, this message translates to:
  /// **'Temporarily unavailable. Your saved themes are kept.'**
  String get themePresetsPaused;

  /// No description provided for @themeSystem.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get themeSystem;

  /// No description provided for @comfortMode.
  ///
  /// In en, this message translates to:
  /// **'Comfort Mode'**
  String get comfortMode;

  /// Settings row that opens the accent-colour picker
  ///
  /// In en, this message translates to:
  /// **'Accent color'**
  String get accentColorSetting;

  /// Subtitle explaining what the accent colour affects
  ///
  /// In en, this message translates to:
  /// **'Recolors the caret, focus rings, and active states everywhere'**
  String get accentColorSettingSubtitle;

  /// Heading of the sheet used to pick the app's accent colour
  ///
  /// In en, this message translates to:
  /// **'Accent color'**
  String get accentColorPickerTitle;

  /// No description provided for @uiScale.
  ///
  /// In en, this message translates to:
  /// **'Text & UI size'**
  String get uiScale;

  /// No description provided for @uiScaleSmall.
  ///
  /// In en, this message translates to:
  /// **'Small'**
  String get uiScaleSmall;

  /// No description provided for @uiScaleDefault.
  ///
  /// In en, this message translates to:
  /// **'Default'**
  String get uiScaleDefault;

  /// No description provided for @uiScaleWideNote.
  ///
  /// In en, this message translates to:
  /// **'In a wide window the interface is drawn at 90% of the chosen size.'**
  String get uiScaleWideNote;

  /// No description provided for @uiScaleLarge.
  ///
  /// In en, this message translates to:
  /// **'Large'**
  String get uiScaleLarge;

  /// No description provided for @uiScaleLarger.
  ///
  /// In en, this message translates to:
  /// **'Larger'**
  String get uiScaleLarger;

  /// No description provided for @enterSubmitsCapture.
  ///
  /// In en, this message translates to:
  /// **'Enter saves the note'**
  String get enterSubmitsCapture;

  /// No description provided for @enterSubmitsCaptureSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Off starts a new line instead. Shift+Enter always starts a new line either way.'**
  String get enterSubmitsCaptureSubtitle;

  /// No description provided for @languageSystem.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get languageSystem;

  /// No description provided for @storage.
  ///
  /// In en, this message translates to:
  /// **'Storage'**
  String get storage;

  /// No description provided for @stopRecording.
  ///
  /// In en, this message translates to:
  /// **'Stop recording'**
  String get stopRecording;

  /// No description provided for @recordingElapsed.
  ///
  /// In en, this message translates to:
  /// **'Recording, {elapsed}'**
  String recordingElapsed(String elapsed);

  /// No description provided for @discard.
  ///
  /// In en, this message translates to:
  /// **'Discard'**
  String get discard;

  /// No description provided for @captureFailed.
  ///
  /// In en, this message translates to:
  /// **'Capture could not be stored. Your existing notes were not changed.'**
  String get captureFailed;

  /// No description provided for @noteNotFound.
  ///
  /// In en, this message translates to:
  /// **'Note not found'**
  String get noteNotFound;

  /// No description provided for @mediaUnavailable.
  ///
  /// In en, this message translates to:
  /// **'This media file is unavailable.'**
  String get mediaUnavailable;

  /// No description provided for @copy.
  ///
  /// In en, this message translates to:
  /// **'Copy'**
  String get copy;

  /// No description provided for @saveToDevice.
  ///
  /// In en, this message translates to:
  /// **'Save to device'**
  String get saveToDevice;

  /// No description provided for @savedToDevice.
  ///
  /// In en, this message translates to:
  /// **'Saved'**
  String get savedToDevice;

  /// No description provided for @saveToDeviceFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t save the file'**
  String get saveToDeviceFailed;

  /// No description provided for @renameFileTitle.
  ///
  /// In en, this message translates to:
  /// **'Rename file'**
  String get renameFileTitle;

  /// No description provided for @fileNameEmpty.
  ///
  /// In en, this message translates to:
  /// **'Enter a name'**
  String get fileNameEmpty;

  /// No description provided for @fileNameForbidden.
  ///
  /// In en, this message translates to:
  /// **'A name can\'t contain \\ / : * ? \" < > |'**
  String get fileNameForbidden;

  /// No description provided for @fileNameTooLong.
  ///
  /// In en, this message translates to:
  /// **'That name is too long'**
  String get fileNameTooLong;

  /// No description provided for @share.
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get share;

  /// No description provided for @swipeActions.
  ///
  /// In en, this message translates to:
  /// **'Swipe actions'**
  String get swipeActions;

  /// No description provided for @swipeListViewHint.
  ///
  /// In en, this message translates to:
  /// **'Swipe a card sideways in List view to reveal its shortcut.'**
  String get swipeListViewHint;

  /// No description provided for @transcription.
  ///
  /// In en, this message translates to:
  /// **'Transcription'**
  String get transcription;

  /// No description provided for @ocr.
  ///
  /// In en, this message translates to:
  /// **'Image description & text'**
  String get ocr;

  /// No description provided for @tagSuggestions.
  ///
  /// In en, this message translates to:
  /// **'Tag suggestions'**
  String get tagSuggestions;

  /// No description provided for @semanticSearch.
  ///
  /// In en, this message translates to:
  /// **'Semantic search'**
  String get semanticSearch;

  /// No description provided for @summarization.
  ///
  /// In en, this message translates to:
  /// **'Summarization'**
  String get summarization;

  /// No description provided for @relatedNotes.
  ///
  /// In en, this message translates to:
  /// **'Related notes'**
  String get relatedNotes;

  /// No description provided for @sync.
  ///
  /// In en, this message translates to:
  /// **'Sync'**
  String get sync;

  /// No description provided for @syncNow.
  ///
  /// In en, this message translates to:
  /// **'Sync now'**
  String get syncNow;

  /// No description provided for @export.
  ///
  /// In en, this message translates to:
  /// **'Export'**
  String get export;

  /// No description provided for @exportedTo.
  ///
  /// In en, this message translates to:
  /// **'Exported to {path}'**
  String exportedTo(String path);

  /// No description provided for @restoreBackup.
  ///
  /// In en, this message translates to:
  /// **'Restore backup'**
  String get restoreBackup;

  /// No description provided for @restoreBody.
  ///
  /// In en, this message translates to:
  /// **'Replace this library with the selected backup? A safety copy of the current library will be kept on this device before restoration.'**
  String get restoreBody;

  /// No description provided for @deleteBackup.
  ///
  /// In en, this message translates to:
  /// **'Delete backup'**
  String get deleteBackup;

  /// No description provided for @deleteBackupBody.
  ///
  /// In en, this message translates to:
  /// **'This local backup file will be deleted. It cannot be undone.'**
  String get deleteBackupBody;

  /// No description provided for @backupCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No backups} =1{1 backup} other{{count} backups}}'**
  String backupCount(int count);

  /// Banner when a sync attempt throws; the reason follows in brackets
  ///
  /// In en, this message translates to:
  /// **'Sync failed. Nothing on this device was changed.'**
  String get syncFailed;

  /// Banner when writing a local backup fails
  ///
  /// In en, this message translates to:
  /// **'The backup could not be written. Your notes were not changed.'**
  String get backupFailed;

  /// Banner when writing an export archive fails
  ///
  /// In en, this message translates to:
  /// **'The export could not be written. Your notes were not changed.'**
  String get exportFailed;

  /// Shown after a restore or import when a sync server is configured
  ///
  /// In en, this message translates to:
  /// **'Restored notes stay on this device — sync will not upload them.'**
  String get restoredStaysLocal;

  /// Banner when re-generating the daily recap fails; the old text stays on screen
  ///
  /// In en, this message translates to:
  /// **'Couldn’t refresh the recap.'**
  String get recapRefreshFailed;

  /// No description provided for @recapRefreshing.
  ///
  /// In en, this message translates to:
  /// **'Refreshing the recap…'**
  String get recapRefreshing;

  /// No description provided for @whatsNewAbout.
  ///
  /// In en, this message translates to:
  /// **'Every change, release by release'**
  String get whatsNewAbout;

  /// No description provided for @whatsNewBadge.
  ///
  /// In en, this message translates to:
  /// **'New'**
  String get whatsNewBadge;

  /// No description provided for @whatsNewEarlier.
  ///
  /// In en, this message translates to:
  /// **'Earlier releases'**
  String get whatsNewEarlier;

  /// No description provided for @whatsNewSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search every change'**
  String get whatsNewSearchHint;

  /// No description provided for @whatsNewNoMatch.
  ///
  /// In en, this message translates to:
  /// **'No change mentions that'**
  String get whatsNewNoMatch;

  /// No description provided for @whatsNewChanges.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 change} other{{count} changes}}'**
  String whatsNewChanges(int count);

  /// No description provided for @whatsNewTitle.
  ///
  /// In en, this message translates to:
  /// **'What’s new'**
  String get whatsNewTitle;

  /// No description provided for @whatsNewSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Nex {version} is here. This is what changed.'**
  String whatsNewSubtitle(String version);

  /// No description provided for @shareSaved.
  ///
  /// In en, this message translates to:
  /// **'Saved to Nex.'**
  String get shareSaved;

  /// Shown when a shared or picked file is over the attachment size limit
  ///
  /// In en, this message translates to:
  /// **'Nex keeps notes, not large files. “{name}” is {size}, and attachments are limited to {limit}.'**
  String shareTooLarge(Object name, Object size, Object limit);

  /// No description provided for @operationFailed.
  ///
  /// In en, this message translates to:
  /// **'The operation failed. Your existing notes were not changed.'**
  String get operationFailed;

  /// No description provided for @noteType.
  ///
  /// In en, this message translates to:
  /// **'{type, select, text{Text} voice{Voice} photo{Photo} video{Video} media{Media} file{File} checklist{Checklist} link{Link} other{Note}}'**
  String noteType(String type);

  /// Confirm button on the inline add-tag dialog
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get addAction;

  /// Filter chip that clears the content-type filter
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get all;

  /// Timeline filter row: show only notes with a reminder still ahead of them
  ///
  /// In en, this message translates to:
  /// **'Has a reminder'**
  String get filterHasReminder;

  /// Swipe-action mapping row in Settings
  ///
  /// In en, this message translates to:
  /// **'Swipe a note right'**
  String get swipeLeading;

  /// Swipe-action mapping row in Settings
  ///
  /// In en, this message translates to:
  /// **'Swipe a note left'**
  String get swipeTrailing;

  /// Empty state in the tag manager
  ///
  /// In en, this message translates to:
  /// **'No tags yet'**
  String get noTagsYet;

  /// About screen attribution
  ///
  /// In en, this message translates to:
  /// **'Made by'**
  String get madeBy;

  /// About screen attribution
  ///
  /// In en, this message translates to:
  /// **'Website'**
  String get website;

  /// Detail sheet action: edit a text note's body
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get edit;

  /// Confirm button on the edit and caption dialogs
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// Title of the edit-note dialog
  ///
  /// In en, this message translates to:
  /// **'Edit note'**
  String get editNote;

  /// Tooltip of the editor button that grows the sheet to fill the screen
  ///
  /// In en, this message translates to:
  /// **'Full screen'**
  String get editorFullScreen;

  /// Tooltip of the editor button that shrinks the full-screen editor back to a sheet
  ///
  /// In en, this message translates to:
  /// **'Smaller'**
  String get editorSmaller;

  /// Heading above the row of AI editing actions
  ///
  /// In en, this message translates to:
  /// **'Edit with AI'**
  String get aiEditTools;

  /// AI action that adds headings and bold without changing the words
  ///
  /// In en, this message translates to:
  /// **'Auto style'**
  String get aiEditAutoStyle;

  /// AI action that corrects spelling, grammar and punctuation only
  ///
  /// In en, this message translates to:
  /// **'Fix writing'**
  String get aiEditFix;

  /// AI action that rewrites the note formally
  ///
  /// In en, this message translates to:
  /// **'Formal'**
  String get aiEditFormal;

  /// AI action that rewrites the note warmly and plainly
  ///
  /// In en, this message translates to:
  /// **'Friendly'**
  String get aiEditFriendly;

  /// AI action that rewrites the note in fewer words
  ///
  /// In en, this message translates to:
  /// **'Shorter'**
  String get aiEditConcise;

  /// AI action that rewrites the note in plain language
  ///
  /// In en, this message translates to:
  /// **'Plain'**
  String get aiEditSimple;

  /// Label of the bar offering to undo an AI edit
  ///
  /// In en, this message translates to:
  /// **'Edited by AI'**
  String get aiEditApplied;

  /// Button that puts the text back the way it was before the AI edit
  ///
  /// In en, this message translates to:
  /// **'Undo'**
  String get aiEditUndo;

  /// Banner shown when an AI edit fails
  ///
  /// In en, this message translates to:
  /// **'That edit did not come back. Your text is unchanged.'**
  String get aiEditFailed;

  /// Banner shown when an AI edit returns the same text
  ///
  /// In en, this message translates to:
  /// **'Nothing to change — it already reads well.'**
  String get aiEditUnchanged;

  /// Caption section heading in the detail sheet
  ///
  /// In en, this message translates to:
  /// **'Caption'**
  String get caption;

  /// Button shown when a media note has no caption yet
  ///
  /// In en, this message translates to:
  /// **'Add caption'**
  String get addCaption;

  /// Button shown when a media note already has a caption
  ///
  /// In en, this message translates to:
  /// **'Edit caption'**
  String get editCaption;

  /// Heading of the attachments strip in a note
  ///
  /// In en, this message translates to:
  /// **'Attachments'**
  String get attachmentsTitle;

  /// The count and combined storage size beside the attachment heading
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{(1 file · {size})} other{({count} files · {size})}}'**
  String attachmentsSummary(int count, String size);

  /// The chip beside Tag on a note with no attachments yet; opens the camera, photos or file choice.
  ///
  /// In en, this message translates to:
  /// **'Attach'**
  String get attach;

  /// Tooltip and label of the add-attachment tile
  ///
  /// In en, this message translates to:
  /// **'Attach a photo or file'**
  String get attachAdd;

  /// Banner when one picked item is neither a photo nor a video; File is the separate capture action for any file
  ///
  /// In en, this message translates to:
  /// **'“{name}” is not a photo or video, so it was not added. Use File for it.'**
  String mediaSkippedOne(String name);

  /// Banner when several picked items are neither photos nor videos
  ///
  /// In en, this message translates to:
  /// **'{count} picked files were not photos or videos, so they were not added. Use File for them.'**
  String mediaSkippedMany(String count);

  /// Attach sheet option
  ///
  /// In en, this message translates to:
  /// **'Camera'**
  String get attachTakePhoto;

  /// Attach menu: record a short voice clip onto the note
  ///
  /// In en, this message translates to:
  /// **'Record a voice clip'**
  String get attachRecordVoice;

  /// Attach sheet option: the system photo picker, for several photos and videos at once
  ///
  /// In en, this message translates to:
  /// **'Choose photos and videos'**
  String get attachChooseMedia;

  /// Attach sheet option
  ///
  /// In en, this message translates to:
  /// **'Choose a file'**
  String get attachChooseFile;

  /// Attachment menu: remove
  ///
  /// In en, this message translates to:
  /// **'Remove from this note'**
  String get attachRemove;

  /// Attachment menu: swap this photo with the photo note's own
  ///
  /// In en, this message translates to:
  /// **'Make it the note\'s photo'**
  String get attachMakeMain;

  /// Banner after making an attached photo the note's own
  ///
  /// In en, this message translates to:
  /// **'It is now the note\'s photo'**
  String get attachMadeMain;

  /// Attachment menu: take the file out as a separate note
  ///
  /// In en, this message translates to:
  /// **'Make it a note of its own'**
  String get attachDetach;

  /// Banner after taking an attachment out as its own note
  ///
  /// In en, this message translates to:
  /// **'Now a note of its own'**
  String get attachDetached;

  /// An attached voice recording, read by screen readers and in the add menu
  ///
  /// In en, this message translates to:
  /// **'Voice clip'**
  String get attachVoice;

  /// Attachment menu: move this file one place earlier
  ///
  /// In en, this message translates to:
  /// **'Move earlier'**
  String get attachMoveEarlier;

  /// Attachment menu: move this file one place later
  ///
  /// In en, this message translates to:
  /// **'Move later'**
  String get attachMoveLater;

  /// Banner after removing an attachment
  ///
  /// In en, this message translates to:
  /// **'Attachment removed'**
  String get attachRemoved;

  /// Attachment menu: open
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get attachOpen;

  /// Banner when attaching fails
  ///
  /// In en, this message translates to:
  /// **'Could not attach that file'**
  String get attachFailed;

  /// Screen reader: how many files a note carries after its own
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 more file} other{{count} more files}}'**
  String attachedMore(int count);

  /// Placeholder text where a caption would appear
  ///
  /// In en, this message translates to:
  /// **'No caption'**
  String get noCaption;

  /// No description provided for @captureClipboardUnreadable.
  ///
  /// In en, this message translates to:
  /// **'Could not read the clipboard.'**
  String get captureClipboardUnreadable;

  /// No description provided for @captureClipboardEmpty.
  ///
  /// In en, this message translates to:
  /// **'There is no text to paste.'**
  String get captureClipboardEmpty;

  /// No description provided for @tagRenameNameRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter a tag name.'**
  String get tagRenameNameRequired;

  /// No description provided for @tagRenameNameTaken.
  ///
  /// In en, this message translates to:
  /// **'A tag with this name already exists.'**
  String get tagRenameNameTaken;

  /// Placeholder in the tag-name field
  ///
  /// In en, this message translates to:
  /// **'Tag name'**
  String get tagName;

  /// Short label on the chip that opens the add-tag dialog
  ///
  /// In en, this message translates to:
  /// **'Tag'**
  String get tag;

  /// Detail-sheet action that pins this note to the top of the timeline
  ///
  /// In en, this message translates to:
  /// **'Pin'**
  String get pin;

  /// Detail-sheet action that releases the pinned note
  ///
  /// In en, this message translates to:
  /// **'Unpin'**
  String get unpin;

  /// Summary section heading in the detail sheet
  ///
  /// In en, this message translates to:
  /// **'Summary'**
  String get summary;

  /// Detail sheet action that requests an on-demand summary
  ///
  /// In en, this message translates to:
  /// **'Summarize'**
  String get summarize;

  /// Dismisses the tag suggestions
  ///
  /// In en, this message translates to:
  /// **'Dismiss'**
  String get dismiss;

  /// Heading above a voice note's transcript
  ///
  /// In en, this message translates to:
  /// **'Transcript'**
  String get transcript;

  /// Hint under an untranscribed voice note when transcription is available
  ///
  /// In en, this message translates to:
  /// **'To make this recording searchable, choose Transcribe audio in Nex AI.'**
  String get voiceSearchHint;

  /// Hint under a photo in the detail sheet
  ///
  /// In en, this message translates to:
  /// **'Tap the image to view it full screen'**
  String get tapToExpand;

  /// Toast after copying a note's text
  ///
  /// In en, this message translates to:
  /// **'Copied'**
  String get copied;

  /// Toast when a note has no copyable text
  ///
  /// In en, this message translates to:
  /// **'This note has no text to copy'**
  String get nothingToCopy;

  /// Opens the note's metadata panel
  ///
  /// In en, this message translates to:
  /// **'Details'**
  String get details;

  /// A span of time in the past, under a date in Details
  ///
  /// In en, this message translates to:
  /// **'{span} ago'**
  String detailsAgo(String span);

  /// Details: the note was never edited after it was made
  ///
  /// In en, this message translates to:
  /// **'Not changed since'**
  String get detailsNotEdited;

  /// Details: label for the last edit
  ///
  /// In en, this message translates to:
  /// **'Last changed'**
  String get detailsEdited;

  /// Details: how long a written note is
  ///
  /// In en, this message translates to:
  /// **'{words} words · {chars} characters'**
  String detailsWords(String words, String chars);

  /// Details: reading time of a long note
  ///
  /// In en, this message translates to:
  /// **'About {minutes} min to read'**
  String detailsReading(String minutes);

  /// Details: label for words and characters
  ///
  /// In en, this message translates to:
  /// **'Length'**
  String get detailsLength;

  /// Details: checklist progress
  ///
  /// In en, this message translates to:
  /// **'{done} of {total} ticked'**
  String detailsChecklist(String done, String total);

  /// Details: label for checklist progress
  ///
  /// In en, this message translates to:
  /// **'Progress'**
  String get detailsProgress;

  /// Details: label for a recording length
  ///
  /// In en, this message translates to:
  /// **'Duration'**
  String get detailsDuration;

  /// Details: label for the file name
  ///
  /// In en, this message translates to:
  /// **'File'**
  String get detailsFile;

  /// Details: label for a link's site
  ///
  /// In en, this message translates to:
  /// **'Address'**
  String get detailsAddress;

  /// Details: label for the storage the note takes
  ///
  /// In en, this message translates to:
  /// **'On this phone'**
  String get detailsOnPhone;

  /// Details: storage including attachments
  ///
  /// In en, this message translates to:
  /// **'{size}, with {count} attached'**
  String detailsWithAttached(String size, String count);

  /// Details: label for when the note was pinned
  ///
  /// In en, this message translates to:
  /// **'Pinned'**
  String get detailsPinned;

  /// Details: label for the note's reminder
  ///
  /// In en, this message translates to:
  /// **'Reminder'**
  String get detailsReminder;

  /// Metadata row label
  ///
  /// In en, this message translates to:
  /// **'Created'**
  String get created;

  /// Metadata row label
  ///
  /// In en, this message translates to:
  /// **'Updated'**
  String get updated;

  /// Metadata row label for a media file's size
  ///
  /// In en, this message translates to:
  /// **'Size'**
  String get size;

  /// Title of the create-tag dialog in the tag manager
  ///
  /// In en, this message translates to:
  /// **'New tag'**
  String get createTag;

  /// Settings group: tags, recently deleted, storage
  ///
  /// In en, this message translates to:
  /// **'Library'**
  String get libraryTitle;

  /// Settings group: sync, export, restore
  ///
  /// In en, this message translates to:
  /// **'Data & backup'**
  String get dataAndBackup;

  /// Shown when the database fails to open at startup
  ///
  /// In en, this message translates to:
  /// **'Nex could not open your local library. Your files were not changed.'**
  String get libraryOpenFailed;

  /// Shown instead of the open-failed message when the library was written by a newer app version (DATA-06). No restore is offered.
  ///
  /// In en, this message translates to:
  /// **'This library was saved by a newer version of Nex. Install the latest version to open it; your notes are safe and were not changed.'**
  String get libraryNewerVersion;

  /// Retries startup after a failed library open
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get tryAgain;

  /// Detail line under the startup failure message
  ///
  /// In en, this message translates to:
  /// **'What went wrong: {error}'**
  String libraryOpenDetail(String error);

  /// Offered on the startup failure screen, before the app can open
  ///
  /// In en, this message translates to:
  /// **'If you have a backup file, restoring it here may recover your library.'**
  String get restoreBackupHint;

  /// Shown when restoring a local backup does not complete
  ///
  /// In en, this message translates to:
  /// **'Restore failed: {error}'**
  String restoreFailed(String error);

  /// Screen-reader label for the small dot marking a pending update
  ///
  /// In en, this message translates to:
  /// **'Update available'**
  String get updateAvailableBadge;

  /// Tooltip for a sheet's close button
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get closeLabel;

  /// Shown when the timeline's first read fails
  ///
  /// In en, this message translates to:
  /// **'Your timeline could not be loaded.'**
  String get timelineLoadFailed;

  /// Trash row subtitle: when the note was deleted
  ///
  /// In en, this message translates to:
  /// **'Deleted {when}'**
  String deletedWhen(String when);

  /// Timeline body when a filter matches nothing
  ///
  /// In en, this message translates to:
  /// **'Notes are hiding behind your filters.'**
  String get filteredEmpty;

  /// Drops the filters that hid every note
  ///
  /// In en, this message translates to:
  /// **'Clear filters'**
  String get clearFilters;

  /// Title of the search filter sheet
  ///
  /// In en, this message translates to:
  /// **'Filters'**
  String get searchFilters;

  /// Drops every active search filter
  ///
  /// In en, this message translates to:
  /// **'Clear all ({count})'**
  String searchFiltersClear(int count);

  /// Filter section heading: tags
  ///
  /// In en, this message translates to:
  /// **'Tags'**
  String get searchFilterTags;

  /// No description provided for @searchFilterMissingTag.
  ///
  /// In en, this message translates to:
  /// **'Unavailable tag'**
  String get searchFilterMissingTag;

  /// Filter section heading: note types
  ///
  /// In en, this message translates to:
  /// **'Types'**
  String get searchFilterTypes;

  /// Filter section heading: when the note was added
  ///
  /// In en, this message translates to:
  /// **'Added'**
  String get searchFilterDates;

  /// Date filter: no date restriction
  ///
  /// In en, this message translates to:
  /// **'Any time'**
  String get searchFilterAnyTime;

  /// Date filter: added today
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get searchFilterToday;

  /// Date filter: last seven days
  ///
  /// In en, this message translates to:
  /// **'Last 7 days'**
  String get searchFilterLast7Days;

  /// Date filter: last thirty days
  ///
  /// In en, this message translates to:
  /// **'Last 30 days'**
  String get searchFilterLast30Days;

  /// Hint shown in the filter sheet before any filter is active
  ///
  /// In en, this message translates to:
  /// **'Tap to combine. Filters apply as you go.'**
  String get searchFiltersHint;

  /// Count of active filters, shown in the filter sheet
  ///
  /// In en, this message translates to:
  /// **'{count} active'**
  String searchFiltersActive(int count);

  /// Tooltip for the filter button beside the search field
  ///
  /// In en, this message translates to:
  /// **'Show filters'**
  String get showFilters;

  /// Screen-reader label for the startup splash
  ///
  /// In en, this message translates to:
  /// **'Nex is opening'**
  String get opening;

  /// Copies a media note's file path to the clipboard
  ///
  /// In en, this message translates to:
  /// **'Copy file path'**
  String get revealInFolder;

  /// Screen title for soft-deleted notes
  ///
  /// In en, this message translates to:
  /// **'Trash'**
  String get trash;

  /// Retention notice at the top of the trash
  ///
  /// In en, this message translates to:
  /// **'Notes here are removed permanently after 30 days.'**
  String get trashRetention;

  /// Hard-deletes one trashed note
  ///
  /// In en, this message translates to:
  /// **'Delete permanently'**
  String get deleteForever;

  /// Hard-deletes every trashed note
  ///
  /// In en, this message translates to:
  /// **'Empty trash'**
  String get emptyTrash;

  /// Opens a media note with the system's default app
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get open;

  /// Shown when the OS has no handler for the file
  ///
  /// In en, this message translates to:
  /// **'No app on this device can open this file.'**
  String get cannotOpen;

  /// About screen row opening the feedback sheet
  ///
  /// In en, this message translates to:
  /// **'Send feedback'**
  String get sendFeedback;

  /// About screen: subtitle under Send feedback
  ///
  /// In en, this message translates to:
  /// **'Tell us what\'s working, or what isn\'t'**
  String get sendFeedbackSubtitle;

  /// Feedback sheet: text field hint
  ///
  /// In en, this message translates to:
  /// **'What\'s on your mind?'**
  String get feedbackHint;

  /// Feedback sheet: submit button
  ///
  /// In en, this message translates to:
  /// **'Send'**
  String get feedbackSend;

  /// Toast shown once feedback is delivered
  ///
  /// In en, this message translates to:
  /// **'Feedback sent — thank you'**
  String get feedbackSent;

  /// Toast shown when feedback is saved to retry later
  ///
  /// In en, this message translates to:
  /// **'No connection — this will send once you\'re back online'**
  String get feedbackQueuedOffline;

  /// Feedback sheet: inline error when the server rejected the message
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t send that'**
  String get feedbackFailed;

  /// Feedback sheet: inline notice when no feedback server is configured
  ///
  /// In en, this message translates to:
  /// **'Feedback isn\'t available in this build yet'**
  String get feedbackUnavailable;

  /// About screen section heading
  ///
  /// In en, this message translates to:
  /// **'What Nex does'**
  String get capabilities;

  /// About screen bullet
  ///
  /// In en, this message translates to:
  /// **'Text, voice, photo and file capture with no save button'**
  String get capabilityCapture;

  /// About screen bullet
  ///
  /// In en, this message translates to:
  /// **'Full-text, tag, date and type search that runs on this device'**
  String get capabilitySearch;

  /// About screen bullet
  ///
  /// In en, this message translates to:
  /// **'Every core flow works with no network at all'**
  String get capabilityOffline;

  /// About screen bullet
  ///
  /// In en, this message translates to:
  /// **'Export everything as JSON, Markdown and the original media'**
  String get capabilityExport;

  /// About screen row label
  ///
  /// In en, this message translates to:
  /// **'Version'**
  String get version;

  /// Confirmation body for emptying the trash
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 note will be gone for good. It cannot be undone.} other{{count} notes will be gone for good. It cannot be undone.}}'**
  String emptyTrashBody(int count);

  /// Settings row and update sheet title
  ///
  /// In en, this message translates to:
  /// **'Check for update'**
  String get checkForUpdate;

  /// Update screen when the app was installed by Cafe Bazaar
  ///
  /// In en, this message translates to:
  /// **'Nex was installed from Cafe Bazaar, so its updates come from Cafe Bazaar too.'**
  String get updatesFromBazaar;

  /// No description provided for @updatesFromStore.
  ///
  /// In en, this message translates to:
  /// **'This copy of Nex is updated by the store you installed it from.'**
  String get updatesFromStore;

  /// Update screen when the app was installed by Myket
  ///
  /// In en, this message translates to:
  /// **'Nex was installed from Myket, so its updates come from Myket too.'**
  String get updatesFromMyket;

  /// Update sheet, while the check runs
  ///
  /// In en, this message translates to:
  /// **'Looking for a newer release…'**
  String get checkingForUpdate;

  /// Update sheet, nothing newer exists
  ///
  /// In en, this message translates to:
  /// **'You have the latest version.'**
  String get upToDate;

  /// Starts the update download
  ///
  /// In en, this message translates to:
  /// **'Download and install'**
  String get downloadAndInstall;

  /// Update sheet, during the download
  ///
  /// In en, this message translates to:
  /// **'Downloading…'**
  String get downloading;

  /// Update sheet, download finished
  ///
  /// In en, this message translates to:
  /// **'Downloaded. Ready to install.'**
  String get readyToInstall;

  /// Hands the downloaded package to the system installer
  ///
  /// In en, this message translates to:
  /// **'Install'**
  String get install;

  /// Sets expectations before the system installer appears
  ///
  /// In en, this message translates to:
  /// **'Android will ask you to confirm the install. Your notes are not touched.'**
  String get updateInstallNotice;

  /// Shown when the device runs out of storage mid-download
  ///
  /// In en, this message translates to:
  /// **'There is not enough free space to download the update.'**
  String get updateNoSpace;

  /// Update sheet, the check did not complete
  ///
  /// In en, this message translates to:
  /// **'Could not reach the update server. Check your connection and try again.'**
  String get updateCheckFailed;

  /// Shown when handing the package to the installer fails
  ///
  /// In en, this message translates to:
  /// **'The installer did not open. Allow Nex to install unknown apps in your device settings, then try again.'**
  String get installBlocked;

  /// Update sheet subtitle
  ///
  /// In en, this message translates to:
  /// **'Installed version {version}'**
  String installedVersion(String version);

  /// Update sheet headline when a newer release exists
  ///
  /// In en, this message translates to:
  /// **'Version {version} is available'**
  String updateAvailable(String version);

  /// Changelog panel when the bundled CHANGELOG.md has nothing to show
  ///
  /// In en, this message translates to:
  /// **'Changelog unavailable.'**
  String get changelogEmpty;

  /// Settings toggle for the daily background update check
  ///
  /// In en, this message translates to:
  /// **'Check automatically'**
  String get autoUpdateCheck;

  /// Explains what the automatic update check does
  ///
  /// In en, this message translates to:
  /// **'Once a day, quietly. A new release shows up as a dot here — never a notification.'**
  String get autoUpdateCheckHint;

  /// Settings subtitle when the installer is already on disk
  ///
  /// In en, this message translates to:
  /// **'Downloaded and ready to install'**
  String get updateReady;

  /// Settings row that stores the name the app greets you by
  ///
  /// In en, this message translates to:
  /// **'Your name'**
  String get yourName;

  /// Placeholder in the name field
  ///
  /// In en, this message translates to:
  /// **'Leave empty for no greeting'**
  String get yourNamePlaceholder;

  /// Timeline title before noon
  ///
  /// In en, this message translates to:
  /// **'Morning, {name}, hope today starts well'**
  String greetingMorning(String name);

  /// Timeline title in the afternoon
  ///
  /// In en, this message translates to:
  /// **'Hey {name}, hope your afternoon’s going well'**
  String greetingAfternoon(String name);

  /// Timeline title in the evening
  ///
  /// In en, this message translates to:
  /// **'Evening, {name}, hope you can unwind'**
  String greetingEvening(String name);

  /// Timeline title late at night
  ///
  /// In en, this message translates to:
  /// **'Hey {name}, still up?'**
  String greetingNight(String name);

  /// Toast raised when a background update download completes
  ///
  /// In en, this message translates to:
  /// **'Update downloaded — ready to install'**
  String get updateDownloadedToast;

  /// Second morning greeting variant
  ///
  /// In en, this message translates to:
  /// **'Hey {name}, ready for a fresh start?'**
  String greetingMorningB(String name);

  /// Third morning greeting variant
  ///
  /// In en, this message translates to:
  /// **'Glad you\'re here, {name}, for a fresh start'**
  String greetingMorningC(String name);

  /// Second afternoon greeting variant
  ///
  /// In en, this message translates to:
  /// **'Hey {name}, how\'s your day going?'**
  String greetingAfternoonB(String name);

  /// Third afternoon greeting variant
  ///
  /// In en, this message translates to:
  /// **'Hey {name}, time for a midday breather?'**
  String greetingAfternoonC(String name);

  /// Second evening greeting variant
  ///
  /// In en, this message translates to:
  /// **'Hey {name}, how was your day?'**
  String greetingEveningB(String name);

  /// Third evening greeting variant
  ///
  /// In en, this message translates to:
  /// **'Hey {name}, ready to slow down?'**
  String greetingEveningC(String name);

  /// Second late-night greeting variant
  ///
  /// In en, this message translates to:
  /// **'Hey {name}, hope the night’s treating you well'**
  String greetingNightB(String name);

  /// Third late-night greeting variant
  ///
  /// In en, this message translates to:
  /// **'Hey {name}, get some rest when you can'**
  String greetingNightC(String name);

  /// No description provided for @backupStatusNone.
  ///
  /// In en, this message translates to:
  /// **'No backup yet'**
  String get backupStatusNone;

  /// No description provided for @backupStatusLast.
  ///
  /// In en, this message translates to:
  /// **'Last backup {when}'**
  String backupStatusLast(String when);

  /// No description provided for @backupAutoGroup.
  ///
  /// In en, this message translates to:
  /// **'Automatic'**
  String get backupAutoGroup;

  /// No description provided for @backupOnPhone.
  ///
  /// In en, this message translates to:
  /// **'On this phone'**
  String get backupOnPhone;

  /// No description provided for @backupOnPhoneSub.
  ///
  /// In en, this message translates to:
  /// **'Every 12 hours while you use Nex · the last {count} are kept'**
  String backupOnPhoneSub(int count);

  /// No description provided for @backupFolderOff.
  ///
  /// In en, this message translates to:
  /// **'Off · a copy that survives losing the phone'**
  String get backupFolderOff;

  /// No description provided for @backupFolderChange.
  ///
  /// In en, this message translates to:
  /// **'Change folder'**
  String get backupFolderChange;

  /// No description provided for @backupPointsGroup.
  ///
  /// In en, this message translates to:
  /// **'Restore points on this phone'**
  String get backupPointsGroup;

  /// No description provided for @backupBeforeRestore.
  ///
  /// In en, this message translates to:
  /// **'Saved just before a restore'**
  String get backupBeforeRestore;

  /// No description provided for @backupShowAll.
  ///
  /// In en, this message translates to:
  /// **'Show all ({count})'**
  String backupShowAll(int count);

  /// No description provided for @backupManualGroup.
  ///
  /// In en, this message translates to:
  /// **'Keep a copy or move to a new phone'**
  String get backupManualGroup;

  /// No description provided for @fullBackupSub.
  ///
  /// In en, this message translates to:
  /// **'One file for a new phone: everything encrypted with a recovery code'**
  String get fullBackupSub;

  /// No description provided for @exportNotes.
  ///
  /// In en, this message translates to:
  /// **'Export notes'**
  String get exportNotes;

  /// No description provided for @exportSub.
  ///
  /// In en, this message translates to:
  /// **'Notes as Markdown and JSON in a ZIP, readable without Nex. Cycle and module data are only in backups.'**
  String get exportSub;

  /// No description provided for @restoreFromFile.
  ///
  /// In en, this message translates to:
  /// **'Restore or import from a file'**
  String get restoreFromFile;

  /// No description provided for @restoreFromFileSub.
  ///
  /// In en, this message translates to:
  /// **'A complete backup, a backup, or a Nex export (.zip)'**
  String get restoreFromFileSub;

  /// No description provided for @fullBackupAndroidSub.
  ///
  /// In en, this message translates to:
  /// **'Save an encrypted copy on this phone or in Google Drive'**
  String get fullBackupAndroidSub;

  /// No description provided for @fullBackupAndroidHint.
  ///
  /// In en, this message translates to:
  /// **'This encrypts your library, app settings, assistant history and service keys. Keep the recovery code separately to restore this file. In Android’s file picker, choose a folder on your phone or select Drive if it appears there.'**
  String get fullBackupAndroidHint;

  /// No description provided for @backupChooseLocation.
  ///
  /// In en, this message translates to:
  /// **'Choose where to save'**
  String get backupChooseLocation;

  /// No description provided for @backupSavedEncrypted.
  ///
  /// In en, this message translates to:
  /// **'Encrypted backup saved. Keep your recovery code somewhere safe.'**
  String get backupSavedEncrypted;

  /// No description provided for @backupWrongRecoveryCode.
  ///
  /// In en, this message translates to:
  /// **'Wrong recovery code, or this backup file is damaged. Check the code and try again.'**
  String get backupWrongRecoveryCode;

  /// No description provided for @backupRecoveryKeyHint.
  ///
  /// In en, this message translates to:
  /// **'Enter the recovery code saved when this backup was created.'**
  String get backupRecoveryKeyHint;

  /// No description provided for @backupShowCode.
  ///
  /// In en, this message translates to:
  /// **'Show code'**
  String get backupShowCode;

  /// No description provided for @backupHideCode.
  ///
  /// In en, this message translates to:
  /// **'Hide code'**
  String get backupHideCode;

  /// No description provided for @backupDisconnectSyncTitle.
  ///
  /// In en, this message translates to:
  /// **'Disconnect device sync first'**
  String get backupDisconnectSyncTitle;

  /// No description provided for @backupDisconnectSyncBody.
  ///
  /// In en, this message translates to:
  /// **'Restoring replaces the library on this phone. Disconnect device sync first so libraries don’t mix.'**
  String get backupDisconnectSyncBody;

  /// No description provided for @backupOpenDeviceSync.
  ///
  /// In en, this message translates to:
  /// **'Open device sync'**
  String get backupOpenDeviceSync;

  /// No description provided for @restoreAndroidSub.
  ///
  /// In en, this message translates to:
  /// **'Choose a Nex backup or export from this phone or Google Drive'**
  String get restoreAndroidSub;

  /// No description provided for @restoreFullBody.
  ///
  /// In en, this message translates to:
  /// **'Replace the current library and settings with this backup? Nex keeps a safety copy of the current library on this device. If the file includes a private vault, Nex asks you to unlock the vault before replacing it.'**
  String get restoreFullBody;

  /// No description provided for @backupReadFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t read the selected file. Check your connection if the file is in Google Drive and try again.'**
  String get backupReadFailed;

  /// No description provided for @backupReadStorage.
  ///
  /// In en, this message translates to:
  /// **'Free up space on this phone to open the backup, then try again.'**
  String get backupReadStorage;

  /// Heading above export and import
  ///
  /// In en, this message translates to:
  /// **'Backup & restore'**
  String get exportTitle;

  /// Result of an import
  ///
  /// In en, this message translates to:
  /// **'{added, plural, =0{Nothing new to add} =1{1 note added} other{{added} notes added}} · {skipped, plural, =0{} =1{1 already here} other{{skipped} already here}}'**
  String importDone(int added, int skipped);

  /// Import error
  ///
  /// In en, this message translates to:
  /// **'That file could not be read as a Nex export. Your notes were not changed.'**
  String get importFailed;

  /// Takes a backup outside the daily schedule
  ///
  /// In en, this message translates to:
  /// **'Back up now'**
  String get backupNow;

  /// Confirmation after a manual backup
  ///
  /// In en, this message translates to:
  /// **'Backed up'**
  String get backupDone;

  /// Heading of the revealed intelligence panel
  ///
  /// In en, this message translates to:
  /// **'Nex AI'**
  String get aiSection;

  /// Shown when Suggest tags finds nothing new for a note
  ///
  /// In en, this message translates to:
  /// **'No new tags to suggest for this note right now.'**
  String get aiNoTagSuggestions;

  /// Collapses the intelligence panel
  ///
  /// In en, this message translates to:
  /// **'Hide'**
  String get hide;

  /// Heading above the backfill control
  ///
  /// In en, this message translates to:
  /// **'Complete the search index'**
  String get catchUpTitle;

  /// Explains what the backfill does and why it is needed
  ///
  /// In en, this message translates to:
  /// **'Builds missing or outdated search vectors from text already saved in your notes, up to 25 notes per pass. Enable semantic search or related notes first. Audio transcription, image reading, summaries and tag suggestions are not run.'**
  String get catchUpBody;

  /// Starts a backfill pass
  ///
  /// In en, this message translates to:
  /// **'Index existing notes'**
  String get catchUpAction;

  /// Result of a backfill pass
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No notes indexed in this pass} =1{1 note indexed} other{{count} notes indexed}}'**
  String catchUpDone(int count);

  /// Screen-reader label naming a note's type
  ///
  /// In en, this message translates to:
  /// **'{type} note'**
  String noteOfType(String type);

  /// Screen-reader label listing a note's tags
  ///
  /// In en, this message translates to:
  /// **'Tags: {tags}'**
  String tagListLabel(String tags);

  /// Screen-reader label for a tag's colour swatch
  ///
  /// In en, this message translates to:
  /// **'Accent color'**
  String get accentColorLabel;

  /// Card timestamp: updated under a minute ago
  ///
  /// In en, this message translates to:
  /// **'now'**
  String get timeNow;

  /// Card timestamp: updated N minutes ago
  ///
  /// In en, this message translates to:
  /// **'{count}m'**
  String timeMinutesAgo(int count);

  /// Card timestamp: updated N hours ago
  ///
  /// In en, this message translates to:
  /// **'{count}h'**
  String timeHoursAgo(int count);

  /// Card timestamp: updated N days ago
  ///
  /// In en, this message translates to:
  /// **'{count}d'**
  String timeDaysAgo(int count);

  /// Card timestamp: updated N weeks ago
  ///
  /// In en, this message translates to:
  /// **'{count}w'**
  String timeWeeksAgo(int count);

  /// Card timestamp: updated N months ago
  ///
  /// In en, this message translates to:
  /// **'{count}mo'**
  String timeMonthsAgo(int count);

  /// Card timestamp: updated N years ago
  ///
  /// In en, this message translates to:
  /// **'{count}y'**
  String timeYearsAgo(int count);

  /// Capture failed because the OS refused access
  ///
  /// In en, this message translates to:
  /// **'Nex was not allowed to use the camera or your photos. You can grant it in your device settings.'**
  String get captureFailedPermission;

  /// Capture failed because the device is out of space
  ///
  /// In en, this message translates to:
  /// **'There is no room left on this device for the file. Your existing notes were not changed.'**
  String get captureFailedStorage;

  /// Capture failed because the picked file could not be read
  ///
  /// In en, this message translates to:
  /// **'That file could not be read. If it lives in a cloud folder, open it once so the device has a copy.'**
  String get captureFailedUnreadable;

  /// A crop or annotation change did not go through; the photo is untouched
  ///
  /// In en, this message translates to:
  /// **'The photo could not be edited. Nothing was changed — please try again.'**
  String get photoEditFailed;

  /// Action on a failure message that repeats what failed
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get retry;

  /// Title of the crop screen shown right after taking or picking a photo
  ///
  /// In en, this message translates to:
  /// **'Crop photo'**
  String get cropPhotoTitle;

  /// Confirms the crop and saves the photo
  ///
  /// In en, this message translates to:
  /// **'Use photo'**
  String get cropConfirm;

  /// Crop screen: rotates the photo 90° clockwise
  ///
  /// In en, this message translates to:
  /// **'Rotate'**
  String get cropRotate;

  /// Tool under the photo editor that mirrors the photo left to right
  ///
  /// In en, this message translates to:
  /// **'Flip'**
  String get cropFlip;

  /// Accessible name of the slider that sets the size of a brush stroke or of new text in the photo editor
  ///
  /// In en, this message translates to:
  /// **'Size'**
  String get annotateSize;

  /// Photo editor button that brings back the mark last undone
  ///
  /// In en, this message translates to:
  /// **'Redo'**
  String get annotateRedo;

  /// Hint under the photo while adding text labels
  ///
  /// In en, this message translates to:
  /// **'Hold a label to change or remove it'**
  String get annotateEditTextHint;

  /// Button in the text dialog that removes a text label from the photo
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get annotateDelete;

  /// No description provided for @cropFree.
  ///
  /// In en, this message translates to:
  /// **'Free'**
  String get cropFree;

  /// No description provided for @cropReset.
  ///
  /// In en, this message translates to:
  /// **'Reset'**
  String get cropReset;

  /// No description provided for @moreActions.
  ///
  /// In en, this message translates to:
  /// **'More actions'**
  String get moreActions;

  /// No description provided for @editPhotoFailed.
  ///
  /// In en, this message translates to:
  /// **'The photo could not be opened or saved.'**
  String get editPhotoFailed;

  /// Crop screen: opens the optional annotate step
  ///
  /// In en, this message translates to:
  /// **'Draw or add text'**
  String get cropAnnotate;

  /// Cancels the whole photo capture, not just the crop
  ///
  /// In en, this message translates to:
  /// **'Discard photo'**
  String get cropCancel;

  /// Title of the annotate screen, reached from the crop screen
  ///
  /// In en, this message translates to:
  /// **'Draw or add text'**
  String get annotateTitle;

  /// Annotate screen: switches to freehand drawing mode
  ///
  /// In en, this message translates to:
  /// **'Draw'**
  String get annotateDraw;

  /// Annotate screen: switches to text-placement mode
  ///
  /// In en, this message translates to:
  /// **'Text'**
  String get annotateText;

  /// Annotate screen: placeholder in the text-entry dialog
  ///
  /// In en, this message translates to:
  /// **'Type something…'**
  String get annotateTextHint;

  /// Annotate screen: removes the last stroke or text label
  ///
  /// In en, this message translates to:
  /// **'Undo'**
  String get annotateUndo;

  /// Annotate screen: removes every stroke and text label
  ///
  /// In en, this message translates to:
  /// **'Clear all'**
  String get annotateClear;

  /// No description provided for @annotateClearConfirm.
  ///
  /// In en, this message translates to:
  /// **'Clear all drawings and text from this photo? This cannot be undone.'**
  String get annotateClearConfirm;

  /// Annotate screen: bakes the annotations into the photo and returns
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get annotateDone;

  /// Annotate screen: hint shown while in text-placement mode
  ///
  /// In en, this message translates to:
  /// **'Tap anywhere on the photo to place text'**
  String get annotateTapToPlaceText;

  /// Title of the tag color picker
  ///
  /// In en, this message translates to:
  /// **'Tag color'**
  String get tagColor;

  /// Heading above the free color sliders
  ///
  /// In en, this message translates to:
  /// **'Custom'**
  String get customColor;

  /// Color picker slider label
  ///
  /// In en, this message translates to:
  /// **'Brightness'**
  String get brightness;

  /// The tag carries no accent
  ///
  /// In en, this message translates to:
  /// **'No color'**
  String get noColor;

  /// The colour picker's escape hatch when the thing being coloured always has one — choosing it restores the shipped accent
  ///
  /// In en, this message translates to:
  /// **'Default'**
  String get defaultColor;

  /// Heading above the row of colours picked before
  ///
  /// In en, this message translates to:
  /// **'Recently used'**
  String get recentColors;

  /// Tag manager menu entry that opens the color picker
  ///
  /// In en, this message translates to:
  /// **'Color'**
  String get color;

  /// Screen title and dropdown label
  ///
  /// In en, this message translates to:
  /// **'AI provider'**
  String get aiProvider;

  /// Explains what the screen is for
  ///
  /// In en, this message translates to:
  /// **'Choose where AI requests go. Test connection saves the exact settings you tested and finds out what the model can do. On-device features depend on the models downloaded to this phone.'**
  String get aiProviderIntro;

  /// Field label
  ///
  /// In en, this message translates to:
  /// **'API key'**
  String get apiKey;

  /// Field label
  ///
  /// In en, this message translates to:
  /// **'Base URL'**
  String get baseUrl;

  /// Field label
  ///
  /// In en, this message translates to:
  /// **'Model'**
  String get model;

  /// That a weak cloud model gives weak results
  ///
  /// In en, this message translates to:
  /// **'How good the assistant, the summary and everything else are depends entirely on the model you choose. Larger models are more accurate; small or free ones are cheaper and faster, but weaker — they summarise poorly and follow instructions loosely.'**
  String get modelChoiceHint;

  /// Button that verifies the configuration
  ///
  /// In en, this message translates to:
  /// **'Test connection'**
  String get testConnection;

  /// Subtitle for the on-device option once a local model is installed.
  ///
  /// In en, this message translates to:
  /// **'Answers on this phone, from the model you downloaded.'**
  String get aiProviderNoneSubtitleLocal;

  /// Explains what the local model does and does not cover.
  ///
  /// In en, this message translates to:
  /// **'The model on your phone writes and reads text, so it covers the assistant, the daily recap and translation. It cannot hear a recording or read a photo — those still need a provider.'**
  String get aiProviderLocalNote;

  /// Second line on the "no provider" row of the provider list
  ///
  /// In en, this message translates to:
  /// **'Runs on this device. No key needed.'**
  String get aiProviderNoneSubtitle;

  /// Confirmation shown after the AI provider settings are stored
  ///
  /// In en, this message translates to:
  /// **'Provider saved.'**
  String get aiProviderSaved;

  /// Honest note about how the key is kept
  ///
  /// In en, this message translates to:
  /// **'The key is kept in this device\'s own secure storage, not in the app\'s ordinary settings, and it is never sent anywhere except to the provider you chose.'**
  String get aiKeyStorage;

  /// Successful connection test
  ///
  /// In en, this message translates to:
  /// **'Connected. Model {model} answered.'**
  String connectionOk(String model);

  /// Swipe edge bound to no action at all
  ///
  /// In en, this message translates to:
  /// **'Nothing'**
  String get swipeNone;

  /// Settings row subtitle when the AI master switch is off
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get intelligenceOff;

  /// The master switch's own explanation
  ///
  /// In en, this message translates to:
  /// **'Let a provider read your notes to transcribe, summarise and suggest tags.'**
  String get intelligenceMasterSubtitle;

  /// Shown while the master switch is off
  ///
  /// In en, this message translates to:
  /// **'Everything stays on this device. No note is sent to any AI service, and no note leaves the app.'**
  String get intelligenceOffBody;

  /// Consent dialog title
  ///
  /// In en, this message translates to:
  /// **'Turn on intelligence?'**
  String get intelligenceConsentTitle;

  /// Consent dialog body
  ///
  /// In en, this message translates to:
  /// **'Nex works fully offline. Turning this on is the one exception: the notes covered by the capabilities you enable are sent to the provider you choose, so it can answer.\n\nNothing is sent until you also choose a provider and enter its key. You can turn this off again at any time, and nothing already saved is affected.'**
  String get intelligenceConsentBody;

  /// Consent dialog confirm
  ///
  /// In en, this message translates to:
  /// **'Turn on'**
  String get intelligenceConsentAccept;

  /// Explains the quiet, on-demand behaviour
  ///
  /// In en, this message translates to:
  /// **'Results are worked out quietly in the background and kept with the note. Nothing interrupts you — a summary or a suggested tag appears only when you open the note and ask for it.'**
  String get intelligenceQuietNote;

  /// Chat screen title and its Settings row title
  ///
  /// In en, this message translates to:
  /// **'Chat'**
  String get chat;

  /// Shown when no ChatAdapter is bound (Phase 1)
  ///
  /// In en, this message translates to:
  /// **'Local chat isn\'t available on this build yet.'**
  String get chatUnavailable;

  /// Capability explanation
  ///
  /// In en, this message translates to:
  /// **'Turn audio into searchable text when you ask'**
  String get transcriptionSubtitle;

  /// Capability explanation
  ///
  /// In en, this message translates to:
  /// **'Describe a picture and read useful text when you ask'**
  String get ocrSubtitle;

  /// Capability explanation
  ///
  /// In en, this message translates to:
  /// **'Condense a long note into one line'**
  String get summarizationSubtitle;

  /// Capability explanation
  ///
  /// In en, this message translates to:
  /// **'Propose tags — never applies them for you'**
  String get tagSuggestionsSubtitle;

  /// Capability explanation
  ///
  /// In en, this message translates to:
  /// **'Find notes by meaning, not just words'**
  String get semanticSearchSubtitle;

  /// Capability explanation
  ///
  /// In en, this message translates to:
  /// **'Show other notes that touch on the same thing'**
  String get relatedNotesSubtitle;

  /// Settings row that opens the intelligence screen
  ///
  /// In en, this message translates to:
  /// **'Transcription, summaries, tags'**
  String get intelligenceOpen;

  /// Header of the AI day summary card on the timeline
  ///
  /// In en, this message translates to:
  /// **'Recap'**
  String get aiDaySummaryTitle;

  /// Screen-reader description of the AI badge on the smart summary
  ///
  /// In en, this message translates to:
  /// **'Written by AI from your notes'**
  String get aiDaySummaryByModel;

  /// Screen-reader label for the AI-generated day summary panel on the timeline
  ///
  /// In en, this message translates to:
  /// **'Today\'s summary'**
  String get aiDaySummarySemanticLabel;

  /// Shown in the day summary card when no summary could be generated
  ///
  /// In en, this message translates to:
  /// **'Nothing to sum up yet.'**
  String get aiDaySummaryEmpty;

  /// No description provided for @aiDaySummaryPrevious.
  ///
  /// In en, this message translates to:
  /// **'Previous recap'**
  String get aiDaySummaryPrevious;

  /// No description provided for @aiDaySummaryPreparing.
  ///
  /// In en, this message translates to:
  /// **'Preparing your recap…'**
  String get aiDaySummaryPreparing;

  /// Tooltip on the day summary card's chevron while the card is open
  ///
  /// In en, this message translates to:
  /// **'Hide the summary'**
  String get aiDaySummaryCollapse;

  /// Tooltip on the day summary card's chevron while the card is collapsed
  ///
  /// In en, this message translates to:
  /// **'Show the summary'**
  String get aiDaySummaryExpand;

  /// Screen-reader label for the tappable AI-generated headline at the top of the timeline
  ///
  /// In en, this message translates to:
  /// **'Hold for a new greeting'**
  String get aiHeadlineRefresh;

  /// Settings row choosing which language the AI writes in
  ///
  /// In en, this message translates to:
  /// **'AI output language'**
  String get aiOutputLanguage;

  /// AI output language option: follow whatever language the note is written in
  ///
  /// In en, this message translates to:
  /// **'Match my notes'**
  String get aiOutputLanguageAuto;

  /// AI output language option: always English
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get aiOutputLanguageEnglish;

  /// AI output language option: always Persian
  ///
  /// In en, this message translates to:
  /// **'Persian'**
  String get aiOutputLanguagePersian;

  /// Onboarding button that advances to the next page
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get onboardingNext;

  /// Onboarding button that jumps ahead to the setup page
  ///
  /// In en, this message translates to:
  /// **'Skip'**
  String get onboardingSkip;

  /// Onboarding button that returns to the previous page
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get onboardingBack;

  /// Onboarding button on the last page that finishes setup
  ///
  /// In en, this message translates to:
  /// **'Start using Nex'**
  String get onboardingStart;

  /// Onboarding page 1 heading
  ///
  /// In en, this message translates to:
  /// **'Welcome to Nex'**
  String get onboardingWelcomeTitle;

  /// Onboarding page 1 body
  ///
  /// In en, this message translates to:
  /// **'One calm place for everything on your mind — written, spoken, photographed or shared from any app. No account, and nothing to set up first.'**
  String get onboardingWelcomeBody;

  /// Onboarding page 2 heading
  ///
  /// In en, this message translates to:
  /// **'There is no Save button'**
  String get onboardingCaptureTitle;

  /// Onboarding page 2 body
  ///
  /// In en, this message translates to:
  /// **'Type it, say it, photograph it or share it from another app. A note exists the moment it has something in it and lands on your timeline — as a list or a grid, by time, type or tag. Give it a reminder and it comes back when it matters.'**
  String get onboardingCaptureBody;

  /// Onboarding page 5 heading
  ///
  /// In en, this message translates to:
  /// **'A few quick choices'**
  String get onboardingSetupTitle;

  /// Onboarding page 5 body
  ///
  /// In en, this message translates to:
  /// **'All of these live in Settings afterwards, and none of them are permanent.'**
  String get onboardingSetupBody;

  /// Capture type: a list of tickable items
  ///
  /// In en, this message translates to:
  /// **'Checklist'**
  String get checklist;

  /// Capture type: a saved web address
  ///
  /// In en, this message translates to:
  /// **'Link'**
  String get link;

  /// Placeholder in the checklist capture field
  ///
  /// In en, this message translates to:
  /// **'An item, one per line'**
  String get checklistHint;

  /// Placeholder in the link capture field
  ///
  /// In en, this message translates to:
  /// **'Paste a link — a line about it is welcome'**
  String get linkHint;

  /// No description provided for @duplicateLinkTitle.
  ///
  /// In en, this message translates to:
  /// **'Link already saved'**
  String get duplicateLinkTitle;

  /// No description provided for @duplicateLinkBody.
  ///
  /// In en, this message translates to:
  /// **'This exact link is already in your library.'**
  String get duplicateLinkBody;

  /// No description provided for @duplicateLinkLater.
  ///
  /// In en, this message translates to:
  /// **'Later'**
  String get duplicateLinkLater;

  /// No description provided for @duplicateLinkDetailsBody.
  ///
  /// In en, this message translates to:
  /// **'This link is already in your library. Save another copy to keep your new caption or reminder. Opening the existing note leaves that note unchanged and clears this capture.'**
  String get duplicateLinkDetailsBody;

  /// No description provided for @duplicateLinkDiscardShare.
  ///
  /// In en, this message translates to:
  /// **'Discard share'**
  String get duplicateLinkDiscardShare;

  /// No description provided for @captureDiscardBody.
  ///
  /// In en, this message translates to:
  /// **'This removes the draft and any unsaved attachments, then returns you Home.'**
  String get captureDiscardBody;

  /// No description provided for @captureDiscardBoth.
  ///
  /// In en, this message translates to:
  /// **'Discard the recording and the text you typed, or just the recording?'**
  String get captureDiscardBoth;

  /// No description provided for @captureDiscardVoiceOnly.
  ///
  /// In en, this message translates to:
  /// **'Recording only'**
  String get captureDiscardVoiceOnly;

  /// No description provided for @duplicateLinkDiscardDraft.
  ///
  /// In en, this message translates to:
  /// **'Discard draft'**
  String get duplicateLinkDiscardDraft;

  /// No description provided for @duplicateLinkOpen.
  ///
  /// In en, this message translates to:
  /// **'Open existing'**
  String get duplicateLinkOpen;

  /// No description provided for @duplicateLinkCopy.
  ///
  /// In en, this message translates to:
  /// **'Save another copy'**
  String get duplicateLinkCopy;

  /// No description provided for @onlineLinkPreviews.
  ///
  /// In en, this message translates to:
  /// **'Online link previews'**
  String get onlineLinkPreviews;

  /// No description provided for @onlineLinkPreviewsHint.
  ///
  /// In en, this message translates to:
  /// **'Fetch titles and pictures from linked sites. Enabled by default. AI summaries use your Intelligence settings.'**
  String get onlineLinkPreviewsHint;

  /// Shown when pasted text cannot be read as a URL
  ///
  /// In en, this message translates to:
  /// **'That does not look like a link.'**
  String get linkNotValid;

  /// No description provided for @captureKindNote.
  ///
  /// In en, this message translates to:
  /// **'Note'**
  String get captureKindNote;

  /// No description provided for @captureKinds.
  ///
  /// In en, this message translates to:
  /// **'What you are capturing'**
  String get captureKinds;

  /// No description provided for @captureRecording.
  ///
  /// In en, this message translates to:
  /// **'Recording'**
  String get captureRecording;

  /// No description provided for @linkKeptAsNote.
  ///
  /// In en, this message translates to:
  /// **'That is not a link, so it stays a note.'**
  String get linkKeptAsNote;

  /// No description provided for @captureFlickTitle.
  ///
  /// In en, this message translates to:
  /// **'Flick the + button'**
  String get captureFlickTitle;

  /// No description provided for @captureFlickSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Flick + to one side to start something straight away, without the capture sheet. A tap still writes a note; holding still opens the assistant.'**
  String get captureFlickSubtitle;

  /// No description provided for @captureFlickLeft.
  ///
  /// In en, this message translates to:
  /// **'Flick left'**
  String get captureFlickLeft;

  /// No description provided for @captureFlickRight.
  ///
  /// In en, this message translates to:
  /// **'Flick right'**
  String get captureFlickRight;

  /// No description provided for @captureFlickOff.
  ///
  /// In en, this message translates to:
  /// **'Nothing'**
  String get captureFlickOff;

  /// Action that opens a link note in the browser
  ///
  /// In en, this message translates to:
  /// **'Open link'**
  String get openLink;

  /// No description provided for @copyLink.
  ///
  /// In en, this message translates to:
  /// **'Copy link'**
  String get copyLink;

  /// How many checklist items are ticked
  ///
  /// In en, this message translates to:
  /// **'{done} of {total}'**
  String checklistProgress(int done, int total);

  /// Progress line of a checklist with every line ticked
  ///
  /// In en, this message translates to:
  /// **'All done'**
  String get checklistAllDone;

  /// What the assistant sheet says before anything is typed — a description of the box, not a greeting
  ///
  /// In en, this message translates to:
  /// **'Ask about your notes'**
  String get chatGreeting;

  /// Placeholder in the assistant's input field
  ///
  /// In en, this message translates to:
  /// **'Enter a prompt here'**
  String get chatHint;

  /// Settings row that imports another app's export
  ///
  /// In en, this message translates to:
  /// **'Import notes'**
  String get foreignImportTitle;

  /// Explains what the import row accepts
  ///
  /// In en, this message translates to:
  /// **'From Google Keep, or any folder of .md and .txt files'**
  String get foreignImportSubtitle;

  /// Shown while an import is running
  ///
  /// In en, this message translates to:
  /// **'Reading your export…'**
  String get foreignImportWorking;

  /// How many notes an import brought in
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No notes found in that file.} =1{1 note imported.} other{{count} notes imported.}}'**
  String foreignImportDone(int count);

  /// Shown when a picked file held nothing importable
  ///
  /// In en, this message translates to:
  /// **'Nex could not read that file. Pick the .zip you downloaded, or a .json, .md or .txt file.'**
  String get foreignImportUnreadable;

  /// Pauses the download, keeping what has arrived
  ///
  /// In en, this message translates to:
  /// **'Pause'**
  String get localModelPause;

  /// Continues a paused download
  ///
  /// In en, this message translates to:
  /// **'Resume'**
  String get localModelResume;

  /// Stops the download and discards what has arrived
  ///
  /// In en, this message translates to:
  /// **'Stop'**
  String get localModelStop;

  /// Paused state with byte counts
  ///
  /// In en, this message translates to:
  /// **'Paused · {done} of {total}'**
  String localModelPaused(String done, String total);

  /// Downloaded so far against the whole model
  ///
  /// In en, this message translates to:
  /// **'{done} of {total}'**
  String localModelBytes(String done, String total);

  /// Shown while the runtime loads the weights
  ///
  /// In en, this message translates to:
  /// **'Starting the model up…'**
  String get localModelLoading;

  /// Confirm discarding a partial download
  ///
  /// In en, this message translates to:
  /// **'Stop the download?'**
  String get localModelStopTitle;

  /// Explains the cost of stopping rather than pausing
  ///
  /// In en, this message translates to:
  /// **'What has downloaded so far is thrown away, and starting again begins from the beginning. Pause keeps it instead.'**
  String get localModelStopBody;

  /// Model row state when installed
  ///
  /// In en, this message translates to:
  /// **'Downloaded and ready on this phone'**
  String get localModelManageInstalled;

  /// Model row state when not installed
  ///
  /// In en, this message translates to:
  /// **'Not downloaded yet — the assistant needs it to work offline'**
  String get localModelManageMissing;

  /// Shown when the runtime cannot load the weights
  ///
  /// In en, this message translates to:
  /// **'The model is downloaded but would not start on this phone.'**
  String get localModelLoadFailed;

  /// Label above the verbatim runtime error
  ///
  /// In en, this message translates to:
  /// **'What the runtime reported:'**
  String get localModelLoadFailedDetail;

  /// Screen for downloading the local AI model
  ///
  /// In en, this message translates to:
  /// **'On-device model'**
  String get localModelTitle;

  /// What the on-device model is
  ///
  /// In en, this message translates to:
  /// **'Nex can run a language model on this phone, so chat works with no internet and nothing you type leaves the device. It is a large download and it stays on your phone until you remove it.'**
  String get localModelExplained;

  /// That the on-device chat model is weaker than a cloud model
  ///
  /// In en, this message translates to:
  /// **'A model on the phone is small, and it never reaches the quality of a cloud model: it does well with simple requests, but with complex questions or many notes it can get things wrong or leave things out.'**
  String get localModelQualityCaveat;

  /// That the on-device model's speed depends on the phone
  ///
  /// In en, this message translates to:
  /// **'It runs on this phone\'s own processor, so how well it works depends on the phone. On an older or slower device the replies come slowly, and on one short of memory the model may not start at all.'**
  String get localModelDeviceCaveat;

  /// Button that starts the model download
  ///
  /// In en, this message translates to:
  /// **'Download · {size} GB'**
  String localModelDownload(String size);

  /// Generic download progress label
  ///
  /// In en, this message translates to:
  /// **'Downloading…'**
  String get localModelDownloading;

  /// Which piece of the model is downloading
  ///
  /// In en, this message translates to:
  /// **'Downloading part {index} of {count}'**
  String localModelDownloadingPart(int index, int count);

  /// Shown while parts are joined and verified
  ///
  /// In en, this message translates to:
  /// **'Putting the pieces together and checking them…'**
  String get localModelJoining;

  /// What happens if the user navigates away
  ///
  /// In en, this message translates to:
  /// **'You can leave this screen — the download keeps going. Closing the app stops it, and it picks up where it left off.'**
  String get localModelKeepOpen;

  /// Install finished
  ///
  /// In en, this message translates to:
  /// **'The model is ready. Chat works offline now.'**
  String get localModelReady;

  /// Install failed and is resumable
  ///
  /// In en, this message translates to:
  /// **'That download did not finish. Try again — it carries on from where it stopped.'**
  String get localModelFailed;

  /// The model is present
  ///
  /// In en, this message translates to:
  /// **'Installed · {size} GB on this phone'**
  String localModelInstalled(String size);

  /// Button that deletes the model
  ///
  /// In en, this message translates to:
  /// **'Remove the model'**
  String get localModelDelete;

  /// Delete confirmation title
  ///
  /// In en, this message translates to:
  /// **'Remove the model?'**
  String get localModelDeleteTitle;

  /// Delete confirmation body
  ///
  /// In en, this message translates to:
  /// **'Offline chat stops working until you download it again. Your notes are not affected.'**
  String get localModelDeleteBody;

  /// Delete finished
  ///
  /// In en, this message translates to:
  /// **'The model was removed.'**
  String get localModelDeleted;

  /// Heading above the model licence
  ///
  /// In en, this message translates to:
  /// **'Before you download'**
  String get localModelLicenseTitle;

  /// Opens the model licence in a browser
  ///
  /// In en, this message translates to:
  /// **'Read the full terms'**
  String get localModelLicenseRead;

  /// Licence acceptance checkbox
  ///
  /// In en, this message translates to:
  /// **'I have read and accept these terms'**
  String get localModelLicenseAccept;

  /// Unsupported platform
  ///
  /// In en, this message translates to:
  /// **'On-device chat runs on Android and iPhone. This build cannot use it.'**
  String get localModelBlockedPlatform;

  /// Unsupported CPU architecture
  ///
  /// In en, this message translates to:
  /// **'This phone\'s processor is not one the model runs on. It needs a 64-bit ARM device.'**
  String get localModelBlockedArchitecture;

  /// Not enough storage
  ///
  /// In en, this message translates to:
  /// **'There is not enough free space. The download needs about {size} GB free while it installs.'**
  String localModelBlockedStorage(String size);

  /// Model not published yet
  ///
  /// In en, this message translates to:
  /// **'No model is available to download in this version yet.'**
  String get localModelBlockedUnpublished;

  /// Advances the first-run tour
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get tourNext;

  /// Finishes the first-run tour
  ///
  /// In en, this message translates to:
  /// **'Got it'**
  String get tourDone;

  /// Leaves the first-run tour early
  ///
  /// In en, this message translates to:
  /// **'Skip'**
  String get tourSkip;

  /// Tour step pointing at the capture button
  ///
  /// In en, this message translates to:
  /// **'Everything starts here'**
  String get tourCaptureTitle;

  /// Tour step body for the capture button
  ///
  /// In en, this message translates to:
  /// **'Tap to write a note, or record, photograph and attach one. Hold it to ask the assistant instead.'**
  String get tourCaptureBody;

  /// Tour step pointing at the search field
  ///
  /// In en, this message translates to:
  /// **'Find anything'**
  String get tourSearchTitle;

  /// Tour step body for the search field
  ///
  /// In en, this message translates to:
  /// **'Search by word, or by what a note meant. Try tag:work or type:link to narrow it down.'**
  String get tourSearchBody;

  /// Tour step pointing at the library button
  ///
  /// In en, this message translates to:
  /// **'Tags and deleted notes'**
  String get tourLibraryTitle;

  /// Tour step body for the library button
  ///
  /// In en, this message translates to:
  /// **'Your tags live here, and so does anything you deleted — for a while.'**
  String get tourLibraryBody;

  /// Tour step pointing at the settings button
  ///
  /// In en, this message translates to:
  /// **'Make it yours'**
  String get tourSettingsTitle;

  /// Tour step body for the settings button
  ///
  /// In en, this message translates to:
  /// **'Your name, theme, language, backups, and the AI provider that writes your summaries.'**
  String get tourSettingsBody;

  /// Note action that translates the note's text
  ///
  /// In en, this message translates to:
  /// **'Translate'**
  String get translate;

  /// Button that saves the translation as a new note
  ///
  /// In en, this message translates to:
  /// **'Keep as a note'**
  String get translateSaveAsNote;

  /// Confirmation after a translation is kept
  ///
  /// In en, this message translates to:
  /// **'Saved as a new note.'**
  String get translateSaved;

  /// Tooltip on the chat's microphone button
  ///
  /// In en, this message translates to:
  /// **'Speak'**
  String get chatSpeak;

  /// Shown while a chat recording is being turned into text
  ///
  /// In en, this message translates to:
  /// **'Reading your recording…'**
  String get chatTranscribing;

  /// No description provided for @chatVoiceDone.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get chatVoiceDone;

  /// Shown when a chat recording produced no text
  ///
  /// In en, this message translates to:
  /// **'Nothing came back from that recording.'**
  String get chatTranscribeFailed;

  /// Tooltip on the assistant's send button
  ///
  /// In en, this message translates to:
  /// **'Send'**
  String get chatSend;

  /// No description provided for @chatIncompleteReply.
  ///
  /// In en, this message translates to:
  /// **'The response was interrupted. Your message is kept; try again.'**
  String get chatIncompleteReply;

  /// Shown in the assistant thread when a reply does not arrive
  ///
  /// In en, this message translates to:
  /// **'No answer came back. Your message is kept; try again.'**
  String get chatFailed;

  /// Suggested opening prompt
  ///
  /// In en, this message translates to:
  /// **'Summarise what I captured this week'**
  String get chatPromptSummarise;

  /// Suggested opening prompt
  ///
  /// In en, this message translates to:
  /// **'Turn my notes into a to-do list'**
  String get chatPromptPlan;

  /// Suggested opening prompt
  ///
  /// In en, this message translates to:
  /// **'Suggest what I might be forgetting'**
  String get chatPromptIdeas;

  /// Shown after the assistant's confirmed action succeeds
  ///
  /// In en, this message translates to:
  /// **'Done.'**
  String get assistantActionDone;

  /// No description provided for @assistantActionPartlyDone.
  ///
  /// In en, this message translates to:
  /// **'{done} of {total} changes were made before one failed. Check the notes before asking again.'**
  String assistantActionPartlyDone(int done, int total);

  /// Shown when the assistant's confirmed action fails
  ///
  /// In en, this message translates to:
  /// **'That didn\'t work.'**
  String get assistantActionFailed;

  /// Confirmation for an assistant-proposed new note
  ///
  /// In en, this message translates to:
  /// **'Save this as a new note?'**
  String get assistantConfirmCreate;

  /// Confirmation for an assistant-proposed edit
  ///
  /// In en, this message translates to:
  /// **'Replace this note\'s text?'**
  String get assistantConfirmEdit;

  /// Confirmation for an assistant-proposed delete
  ///
  /// In en, this message translates to:
  /// **'Move this note to Recently Deleted?'**
  String get assistantConfirmDelete;

  /// Confirmation for an assistant-proposed tag change
  ///
  /// In en, this message translates to:
  /// **'Change this note\'s tags?'**
  String get assistantConfirmTags;

  /// Button that carries out the assistant's proposed action
  ///
  /// In en, this message translates to:
  /// **'Do it'**
  String get assistantApply;

  /// Header line when the chat is scoped to one note
  ///
  /// In en, this message translates to:
  /// **'About: {note}'**
  String chatAboutNote(String note);

  /// Title of the saved assistant conversations list
  ///
  /// In en, this message translates to:
  /// **'Conversations'**
  String get chatHistory;

  /// Empty state for the conversation list
  ///
  /// In en, this message translates to:
  /// **'No saved conversations yet.'**
  String get chatHistoryEmpty;

  /// Starts a fresh assistant conversation
  ///
  /// In en, this message translates to:
  /// **'New conversation'**
  String get chatNewConversation;

  /// No description provided for @chatClearHistoryBody.
  ///
  /// In en, this message translates to:
  /// **'Delete every conversation? They cannot be brought back; your notes are not touched.'**
  String get chatClearHistoryBody;

  /// Clears the assistant's saved history
  ///
  /// In en, this message translates to:
  /// **'Delete all conversations'**
  String get chatClearHistory;

  /// Settings row opening the assistant's own settings
  ///
  /// In en, this message translates to:
  /// **'Assistant'**
  String get assistant;

  /// Shown when the assistant button is tapped while no provider is configured to answer.
  ///
  /// In en, this message translates to:
  /// **'The assistant needs intelligence turned on.'**
  String get assistantNeedsIntelligence;

  /// Action on that notice: opens the intelligence settings.
  ///
  /// In en, this message translates to:
  /// **'Turn on'**
  String get assistantTurnOnIntelligence;

  /// Subtitle of the assistant settings row
  ///
  /// In en, this message translates to:
  /// **'Your profile, response style, and what it can see'**
  String get assistantSubtitle;

  /// How far the assistant may wander from the plainest answer
  ///
  /// In en, this message translates to:
  /// **'Creativity'**
  String get assistantCreativity;

  /// Lowest creativity setting
  ///
  /// In en, this message translates to:
  /// **'Precise'**
  String get assistantCreativityPrecise;

  /// Middle creativity setting
  ///
  /// In en, this message translates to:
  /// **'Balanced'**
  String get assistantCreativityBalanced;

  /// Highest creativity setting
  ///
  /// In en, this message translates to:
  /// **'Inventive'**
  String get assistantCreativityInventive;

  /// How long the assistant's answers may be
  ///
  /// In en, this message translates to:
  /// **'Answer length'**
  String get assistantLength;

  /// Shortest answer length
  ///
  /// In en, this message translates to:
  /// **'Brief'**
  String get assistantLengthBrief;

  /// Middle answer length
  ///
  /// In en, this message translates to:
  /// **'Standard'**
  String get assistantLengthStandard;

  /// Longest answer length
  ///
  /// In en, this message translates to:
  /// **'Full'**
  String get assistantLengthFull;

  /// Assistant settings switch: the assistant reads a summary of the modules.
  ///
  /// In en, this message translates to:
  /// **'Let it see my tools'**
  String get assistantUseTools;

  /// Under assistantUseTools.
  ///
  /// In en, this message translates to:
  /// **'What your tools have coming up in the next two weeks goes with each question, so it can answer \"what\'s due this week?\". Money and health tools only as a count.'**
  String get assistantUseToolsSubtitle;

  /// Switch limiting the assistant to the notes and the app
  ///
  /// In en, this message translates to:
  /// **'Stay in my notes'**
  String get assistantScope;

  /// Explains the notes-only switch
  ///
  /// In en, this message translates to:
  /// **'Off, it will answer anything — including things it is bad at.'**
  String get assistantScopeSubtitle;

  /// Placeholder example for the assistant instruction field
  ///
  /// In en, this message translates to:
  /// **'Answer with a bit of humour'**
  String get assistantInstructionHint;

  /// Explains the assistant instruction field
  ///
  /// In en, this message translates to:
  /// **'Your own note to the assistant, sent with every question. It changes the tone, not what it is allowed to do.'**
  String get assistantInstructionSubtitle;

  /// How many recent notes are sent with each question
  ///
  /// In en, this message translates to:
  /// **'Notes it can see'**
  String get assistantContext;

  /// Warning under the assistant's context-size choice
  ///
  /// In en, this message translates to:
  /// **'Sending 100 notes or more makes every question slower — the model reads all of them before it answers. On the on-device model it is very noticeable.'**
  String get assistantContextSlow;

  /// Zero notes shared with the assistant
  ///
  /// In en, this message translates to:
  /// **'None'**
  String get assistantContextNone;

  /// How many recent notes are shared
  ///
  /// In en, this message translates to:
  /// **'Last {count}'**
  String assistantContextCount(int count);

  /// Opens the assistant with this one note as its subject
  ///
  /// In en, this message translates to:
  /// **'Ask'**
  String get askAboutNote;

  /// Keeps the current search for later
  ///
  /// In en, this message translates to:
  /// **'Save this search'**
  String get saveSearch;

  /// Heading above the list of kept searches
  ///
  /// In en, this message translates to:
  /// **'Saved'**
  String get savedSearches;

  /// Heading above saved search and filter views
  ///
  /// In en, this message translates to:
  /// **'Saved views'**
  String get savedViews;

  /// Button to save the current search and active filters as a named view
  ///
  /// In en, this message translates to:
  /// **'Save view'**
  String get saveView;

  /// Placeholder for naming a saved filter view
  ///
  /// In en, this message translates to:
  /// **'View name'**
  String get saveViewNameHint;

  /// Dialog title for renaming a saved filter view
  ///
  /// In en, this message translates to:
  /// **'Rename view'**
  String get renameViewTitle;

  /// Banner shown after saving a filter view
  ///
  /// In en, this message translates to:
  /// **'Saved “{name}”'**
  String viewSaved(String name);

  /// Banner shown after deleting a saved filter view
  ///
  /// In en, this message translates to:
  /// **'Removed “{name}”'**
  String viewDeleted(String name);

  /// Tooltip for the menu button on a saved filter view
  ///
  /// In en, this message translates to:
  /// **'View options'**
  String get viewOptions;

  /// Banner shown when trying to save a new view at the saved-views limit
  ///
  /// In en, this message translates to:
  /// **'You already have {limit} saved views. Delete one to save another.'**
  String savedViewsLimitReached(String limit);

  /// Heading above the last few searches used
  ///
  /// In en, this message translates to:
  /// **'Recent'**
  String get recentSearches;

  /// Tooltip of the button that forgets the recent searches
  ///
  /// In en, this message translates to:
  /// **'Clear recent searches'**
  String get clearRecentSearches;

  /// Long-press action on a Tools tile: put it at the top of the timeline
  ///
  /// In en, this message translates to:
  /// **'Pin to home'**
  String get pinToHome;

  /// Long-press action on a pinned tool: take it off the timeline
  ///
  /// In en, this message translates to:
  /// **'Unpin from home'**
  String get unpinFromHome;

  /// Banner after a tool is pinned to the home screen
  ///
  /// In en, this message translates to:
  /// **'Pinned to the home screen'**
  String get toolPinned;

  /// Banner after a tool is taken off the home screen
  ///
  /// In en, this message translates to:
  /// **'Removed from the home screen'**
  String get toolUnpinned;

  /// Note under the Tools page heading
  ///
  /// In en, this message translates to:
  /// **'Hold a tool to pin it to the home screen.'**
  String get toolsPinHint;

  /// The private messages tool, on the Tools page and pinned
  ///
  /// In en, this message translates to:
  /// **'Private saved messages'**
  String get toolsMessages;

  /// Line under the private messages tool
  ///
  /// In en, this message translates to:
  /// **'A private space for your words'**
  String get toolsMessagesHint;

  /// Confirmation for merging notes
  ///
  /// In en, this message translates to:
  /// **'Combine these notes into one?'**
  String get assistantConfirmMerge;

  /// Confirmation for the assistant adding notes to a thread, which it starts when there is none of that name
  ///
  /// In en, this message translates to:
  /// **'Add these notes to a thread?'**
  String get assistantConfirmThread;

  /// Confirmation for converting a note to a checklist
  ///
  /// In en, this message translates to:
  /// **'Turn this into a checklist?'**
  String get assistantConfirmChecklist;

  /// Confirmation for ticking a checklist item
  ///
  /// In en, this message translates to:
  /// **'Tick this item off?'**
  String get assistantConfirmCheck;

  /// The confirmation for the assistant removing the tick from a checklist item.
  ///
  /// In en, this message translates to:
  /// **'Untick this item?'**
  String get assistantConfirmUncheck;

  /// Confirmation for an assistant-proposed recurring item
  ///
  /// In en, this message translates to:
  /// **'Set up this recurring item?'**
  String get assistantConfirmCommitment;

  /// Confirmation for ticking a recurring item off
  ///
  /// In en, this message translates to:
  /// **'Mark this done and roll it forward?'**
  String get assistantConfirmCommitmentMet;

  /// Confirmation for deleting a recurring item
  ///
  /// In en, this message translates to:
  /// **'Remove this recurring item?'**
  String get assistantConfirmCommitmentDelete;

  /// Switch: whether a recurring item sends a notification
  ///
  /// In en, this message translates to:
  /// **'Remind me'**
  String get commitmentNotify;

  /// Notification switch, on
  ///
  /// In en, this message translates to:
  /// **'A notification when it falls due'**
  String get commitmentNotifyOn;

  /// Notification switch, off
  ///
  /// In en, this message translates to:
  /// **'Only in the digest and on this screen'**
  String get commitmentNotifyOff;

  /// Title of the recurring-obligations screen
  ///
  /// In en, this message translates to:
  /// **'Recurring'**
  String get commitmentsTitle;

  /// Empty state
  ///
  /// In en, this message translates to:
  /// **'Nothing recurring yet.\nInsurance, rent, a tablet every eight hours.'**
  String get commitmentsEmpty;

  /// Add button
  ///
  /// In en, this message translates to:
  /// **'Add a recurring item'**
  String get commitmentAdd;

  /// Editor title
  ///
  /// In en, this message translates to:
  /// **'Edit recurring item'**
  String get commitmentEdit;

  /// Delete confirmation
  ///
  /// In en, this message translates to:
  /// **'Delete this recurring item?'**
  String get commitmentDeleteTitle;

  /// Paused state
  ///
  /// In en, this message translates to:
  /// **'paused'**
  String get commitmentPaused;

  /// Title field label
  ///
  /// In en, this message translates to:
  /// **'What'**
  String get commitmentTitleLabel;

  /// Title field hint
  ///
  /// In en, this message translates to:
  /// **'Car insurance'**
  String get commitmentTitleHint;

  /// Cadence field label
  ///
  /// In en, this message translates to:
  /// **'How often'**
  String get commitmentEvery;

  /// Cadence count label
  ///
  /// In en, this message translates to:
  /// **'Every'**
  String get commitmentCount;

  /// Due date row
  ///
  /// In en, this message translates to:
  /// **'Next time'**
  String get commitmentNextDue;

  /// Lead time row
  ///
  /// In en, this message translates to:
  /// **'Tell me ahead of time'**
  String get commitmentLead;

  /// Lead time: follow the cadence
  ///
  /// In en, this message translates to:
  /// **'Automatic'**
  String get commitmentAuto;

  /// Lead time: zero
  ///
  /// In en, this message translates to:
  /// **'When it is due'**
  String get commitmentLeadNone;

  /// Waking window switch
  ///
  /// In en, this message translates to:
  /// **'Only during these hours'**
  String get commitmentWindow;

  /// Waking window off
  ///
  /// In en, this message translates to:
  /// **'Any hour, including while you sleep'**
  String get commitmentWindowOff;

  /// Window start
  ///
  /// In en, this message translates to:
  /// **'From'**
  String get commitmentWindowFrom;

  /// Window end
  ///
  /// In en, this message translates to:
  /// **'Until'**
  String get commitmentWindowTo;

  /// How many times an hourly item has been done today
  ///
  /// In en, this message translates to:
  /// **'{done} of {total} today'**
  String commitmentTally(int done, int total);

  /// Time until due
  ///
  /// In en, this message translates to:
  /// **'due in {span}'**
  String commitmentDueIn(String span);

  /// No description provided for @commitmentDueNow.
  ///
  /// In en, this message translates to:
  /// **'Due now'**
  String get commitmentDueNow;

  /// No description provided for @commitmentSnoozed.
  ///
  /// In en, this message translates to:
  /// **'Snoozed'**
  String get commitmentSnoozed;

  /// Time past due
  ///
  /// In en, this message translates to:
  /// **'{span} overdue'**
  String commitmentOverdue(String span);

  /// Lead time following the cadence
  ///
  /// In en, this message translates to:
  /// **'Automatic ({span})'**
  String commitmentLeadAuto(String span);

  /// Hourly cadence
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{every hour} other{every {count} hours}}'**
  String cadenceHours(int count);

  /// Daily cadence
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{every day} other{every {count} days}}'**
  String cadenceDays(int count);

  /// Weekly cadence
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{every week} other{every {count} weeks}}'**
  String cadenceWeeks(int count);

  /// Monthly cadence
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{every month} other{every {count} months}}'**
  String cadenceMonths(int count);

  /// Yearly cadence
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{every year} other{every {count} years}}'**
  String cadenceYears(int count);

  /// A span in minutes
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 minute} other{{count} minutes}}'**
  String spanMinutes(int count);

  /// A span in hours
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 hour} other{{count} hours}}'**
  String spanHours(int count);

  /// A span in days
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 day} other{{count} days}}'**
  String spanDays(int count);

  /// Confirmation for an assistant-proposed settings change
  ///
  /// In en, this message translates to:
  /// **'Change this setting?'**
  String get assistantConfirmSetting;

  /// No description provided for @briefEnabled.
  ///
  /// In en, this message translates to:
  /// **'Show the recap'**
  String get briefEnabled;

  /// No description provided for @briefEnabledOn.
  ///
  /// In en, this message translates to:
  /// **'Written for you each day on the timeline.'**
  String get briefEnabledOn;

  /// No description provided for @briefEnabledOff.
  ///
  /// In en, this message translates to:
  /// **'Off: no summary is written and nothing is sent to a provider for it.'**
  String get briefEnabledOff;

  /// Title of the sheet that configures the card at the top of the timeline.
  ///
  /// In en, this message translates to:
  /// **'Recap'**
  String get briefTitle;

  /// Subtitle under the daily-brief sheet's title.
  ///
  /// In en, this message translates to:
  /// **'The card above your notes. You choose what it is for.'**
  String get briefSubtitle;

  /// Label above the five brief presets.
  ///
  /// In en, this message translates to:
  /// **'What it writes'**
  String get briefStyleLabel;

  /// Brief preset: the model writes the whole thing.
  ///
  /// In en, this message translates to:
  /// **'Assistant'**
  String get briefStyleAssistant;

  /// What the assistant brief preset does.
  ///
  /// In en, this message translates to:
  /// **'The model reads your notes and writes the brief.'**
  String get briefStyleAssistantAbout;

  /// Brief preset: app states facts, model adds one line.
  ///
  /// In en, this message translates to:
  /// **'Facts, plus one observation'**
  String get briefStyleBlended;

  /// What the blended brief preset does.
  ///
  /// In en, this message translates to:
  /// **'Nex states what is due, exactly. The model adds the one thing only the whole set shows.'**
  String get briefStyleBlendedAbout;

  /// Brief preset: no model at all.
  ///
  /// In en, this message translates to:
  /// **'Plain report'**
  String get briefStyleReport;

  /// What the plain-report brief preset does.
  ///
  /// In en, this message translates to:
  /// **'What has slipped, what is due, what is half-done. Nothing is sent anywhere.'**
  String get briefStyleReportAbout;

  /// Brief preset: app states facts, model suggests a next step.
  ///
  /// In en, this message translates to:
  /// **'Planner'**
  String get briefStylePlanner;

  /// What the planner brief preset does.
  ///
  /// In en, this message translates to:
  /// **'The same facts, and one suggestion for what to do next — a suggestion only, nothing is changed.'**
  String get briefStylePlannerAbout;

  /// Brief preset: the user writes the instruction.
  ///
  /// In en, this message translates to:
  /// **'My own brief'**
  String get briefStyleCustom;

  /// What the custom brief preset does.
  ///
  /// In en, this message translates to:
  /// **'You describe what you want it to tell you.'**
  String get briefStyleCustomAbout;

  /// Note shown when the plain-report preset is selected.
  ///
  /// In en, this message translates to:
  /// **'Works with no provider, no key and no signal.'**
  String get briefOffline;

  /// Note shown when a preset that needs a model is selected while AI is off.
  ///
  /// In en, this message translates to:
  /// **'This one needs intelligence switched on. Plain report is the one that works without it.'**
  String get briefNeedsAi;

  /// Label for the custom brief instruction field.
  ///
  /// In en, this message translates to:
  /// **'What you want it to say'**
  String get briefInstructionLabel;

  /// Placeholder for the custom brief instruction field.
  ///
  /// In en, this message translates to:
  /// **'Only what is overdue. No greeting.'**
  String get briefInstructionHint;

  /// Note under the brief's language picker saying the setting is not the brief's alone.
  ///
  /// In en, this message translates to:
  /// **'One setting, shared: it is also what the assistant answers in and what transcriptions and summaries come back in.'**
  String get briefLanguageShared;

  /// Label above the brief's length presets.
  ///
  /// In en, this message translates to:
  /// **'How much of it'**
  String get briefLengthLabel;

  /// A brief line for something past its date.
  ///
  /// In en, this message translates to:
  /// **'{title} — {span} overdue'**
  String briefLineOverdue(String title, String span);

  /// A brief line for something falling due.
  ///
  /// In en, this message translates to:
  /// **'{title} — due in {span}'**
  String briefLineDue(String title, String span);

  /// A brief line for a reminder coming up, said by its day and time.
  ///
  /// In en, this message translates to:
  /// **'{title} — {when}'**
  String briefLineAt(String title, String when);

  /// When a reminder in the brief is: later today.
  ///
  /// In en, this message translates to:
  /// **'today at {time}'**
  String briefWhenToday(String time);

  /// When a reminder in the brief is: tomorrow.
  ///
  /// In en, this message translates to:
  /// **'tomorrow at {time}'**
  String briefWhenTomorrow(String time);

  /// When a reminder in the brief is: a weekday this week, e.g. Wednesday at 09:00.
  ///
  /// In en, this message translates to:
  /// **'{day} at {time}'**
  String briefWhenOn(String day, String time);

  /// A brief line for a checklist with items unticked.
  ///
  /// In en, this message translates to:
  /// **'{title} — {remaining} of {total} left'**
  String briefLineChecklist(String title, int remaining, int total);

  /// The paragraph under the title on the recurring sheet, explaining what a recurring item actually does.
  ///
  /// In en, this message translates to:
  /// **'Nex keeps the next date for each one, brings it up in the daily brief, and can send a notification before it falls due.'**
  String get commitmentsAbout;

  /// Heading above the recurring items whose date has passed.
  ///
  /// In en, this message translates to:
  /// **'Overdue'**
  String get commitmentsOverdue;

  /// Heading above the recurring items still ahead of their date.
  ///
  /// In en, this message translates to:
  /// **'Coming up'**
  String get commitmentsComingUp;

  /// Heading above the recurring items that are paused.
  ///
  /// In en, this message translates to:
  /// **'Paused'**
  String get commitmentsRested;

  /// How many recurring items there are, shown beside the title.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 recurring item} other{{count} recurring items}}'**
  String commitmentsCount(int count);

  /// Confirmation for an assistant-proposed reminder
  ///
  /// In en, this message translates to:
  /// **'Set this reminder?'**
  String get assistantConfirmRemind;

  /// Confirmation for clearing a reminder
  ///
  /// In en, this message translates to:
  /// **'Stop this note reminding you?'**
  String get assistantConfirmRemindClear;

  /// Confirmation for pinning a note
  ///
  /// In en, this message translates to:
  /// **'Pin this note to the top?'**
  String get assistantConfirmPin;

  /// Confirmation for unpinning a note
  ///
  /// In en, this message translates to:
  /// **'Unpin this note?'**
  String get assistantConfirmUnpin;

  /// Confirmation for setting a note's title
  ///
  /// In en, this message translates to:
  /// **'Give this note a title?'**
  String get assistantConfirmTitle;

  /// Confirmation for clearing a note's title
  ///
  /// In en, this message translates to:
  /// **'Remove this note\'s title?'**
  String get assistantConfirmTitleClear;

  /// Confirmation for restoring a deleted note
  ///
  /// In en, this message translates to:
  /// **'Bring this note back from Recently Deleted?'**
  String get assistantConfirmRestore;

  /// Confirmation for renaming a tag
  ///
  /// In en, this message translates to:
  /// **'Rename this tag everywhere it is used?'**
  String get assistantConfirmRenameTag;

  /// Confirmation for changing a tag's colour
  ///
  /// In en, this message translates to:
  /// **'Change this tag\'s colour?'**
  String get assistantConfirmTagColor;

  /// Note action that sets a reminder
  ///
  /// In en, this message translates to:
  /// **'Remind'**
  String get remind;

  /// Reminder in one hour
  ///
  /// In en, this message translates to:
  /// **'In an hour'**
  String get remindLater;

  /// Reminder at 8pm today
  ///
  /// In en, this message translates to:
  /// **'This evening'**
  String get remindEvening;

  /// Reminder at 9am tomorrow
  ///
  /// In en, this message translates to:
  /// **'Tomorrow morning'**
  String get remindTomorrow;

  /// Reminder in seven days
  ///
  /// In en, this message translates to:
  /// **'Next week'**
  String get remindNextWeek;

  /// Opens a date and time picker
  ///
  /// In en, this message translates to:
  /// **'Pick a time…'**
  String get remindPick;

  /// Clears the note's reminder
  ///
  /// In en, this message translates to:
  /// **'Remove reminder'**
  String get remindClear;

  /// Title of the sheet that delivers the note being written at a later time
  ///
  /// In en, this message translates to:
  /// **'Schedule note'**
  String get scheduleTitle;

  /// No description provided for @scheduleInMonth.
  ///
  /// In en, this message translates to:
  /// **'In a month'**
  String get scheduleInMonth;

  /// No description provided for @scheduleInYear.
  ///
  /// In en, this message translates to:
  /// **'In a year'**
  String get scheduleInYear;

  /// No description provided for @scheduleActionToday.
  ///
  /// In en, this message translates to:
  /// **'Arrives today at {time}'**
  String scheduleActionToday(String time);

  /// No description provided for @scheduleActionTomorrow.
  ///
  /// In en, this message translates to:
  /// **'Arrives tomorrow at {time}'**
  String scheduleActionTomorrow(String time);

  /// No description provided for @scheduleActionOn.
  ///
  /// In en, this message translates to:
  /// **'Arrives on {date} at {time}'**
  String scheduleActionOn(String date, String time);

  /// No description provided for @scheduleSet.
  ///
  /// In en, this message translates to:
  /// **'Scheduled — arrives {when}'**
  String scheduleSet(String when);

  /// No description provided for @scheduleFailed.
  ///
  /// In en, this message translates to:
  /// **'This note could not be scheduled'**
  String get scheduleFailed;

  /// No description provided for @scheduleHint.
  ///
  /// In en, this message translates to:
  /// **'Hold ↑ to schedule it for later'**
  String get scheduleHint;

  /// No description provided for @scheduledInDays.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Tomorrow} other{In {count} days}}'**
  String scheduledInDays(int count);

  /// No description provided for @libraryScheduledCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{Notes on their way} =1{1 note on its way} other{{count} notes on their way}}'**
  String libraryScheduledCount(int count);

  /// No description provided for @scheduledTitle.
  ///
  /// In en, this message translates to:
  /// **'Scheduled'**
  String get scheduledTitle;

  /// No description provided for @scheduledSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Notes on their way'**
  String get scheduledSubtitle;

  /// No description provided for @scheduledEmpty.
  ///
  /// In en, this message translates to:
  /// **'Nothing scheduled. While writing a note, hold the send button to have it arrive later.'**
  String get scheduledEmpty;

  /// No description provided for @scheduledArrives.
  ///
  /// In en, this message translates to:
  /// **'Arrives {when}'**
  String scheduledArrives(String when);

  /// No description provided for @scheduledWritten.
  ///
  /// In en, this message translates to:
  /// **'Written {when}'**
  String scheduledWritten(String when);

  /// No description provided for @scheduledSendNow.
  ///
  /// In en, this message translates to:
  /// **'Deliver now'**
  String get scheduledSendNow;

  /// No description provided for @scheduledChangeTime.
  ///
  /// In en, this message translates to:
  /// **'Change time'**
  String get scheduledChangeTime;

  /// No description provided for @scheduledDiscard.
  ///
  /// In en, this message translates to:
  /// **'Discard'**
  String get scheduledDiscard;

  /// No description provided for @scheduledDiscardConfirm.
  ///
  /// In en, this message translates to:
  /// **'Discard this waiting note? It moves to Recently deleted, where it stays until the trash is emptied.'**
  String get scheduledDiscardConfirm;

  /// No description provided for @cycleStagePeriod.
  ///
  /// In en, this message translates to:
  /// **'Period'**
  String get cycleStagePeriod;

  /// No description provided for @cycleStageFollicular.
  ///
  /// In en, this message translates to:
  /// **'Follicular phase'**
  String get cycleStageFollicular;

  /// No description provided for @cycleStageFertile.
  ///
  /// In en, this message translates to:
  /// **'Fertile window'**
  String get cycleStageFertile;

  /// No description provided for @cycleStageLuteal.
  ///
  /// In en, this message translates to:
  /// **'Luteal phase'**
  String get cycleStageLuteal;

  /// No description provided for @cycleStageAbout.
  ///
  /// In en, this message translates to:
  /// **'{stage} · day {day}'**
  String cycleStageAbout(String stage, String day);

  /// No description provided for @cycleRingHint.
  ///
  /// In en, this message translates to:
  /// **'Touch the ring to look at any day; touch the middle to come back to today.'**
  String get cycleRingHint;

  /// No description provided for @cycleRingBack.
  ///
  /// In en, this message translates to:
  /// **'Back to today'**
  String get cycleRingBack;

  /// No description provided for @cycleTipTitle.
  ///
  /// In en, this message translates to:
  /// **'For today'**
  String get cycleTipTitle;

  /// No description provided for @cycleTipPeriod1.
  ///
  /// In en, this message translates to:
  /// **'Warmth helps: a hot-water bottle on your lower belly or back can ease cramps.'**
  String get cycleTipPeriod1;

  /// No description provided for @cycleTipPeriod2.
  ///
  /// In en, this message translates to:
  /// **'Drink a little more water than usual and go easy on salt — it helps with bloating.'**
  String get cycleTipPeriod2;

  /// No description provided for @cycleTipPeriod3.
  ///
  /// In en, this message translates to:
  /// **'Iron-rich food — lentils, spinach, dates — makes up for what the period takes.'**
  String get cycleTipPeriod3;

  /// No description provided for @cycleTipPeriod4.
  ///
  /// In en, this message translates to:
  /// **'Rest is not a luxury these days. A slower day is a fine day.'**
  String get cycleTipPeriod4;

  /// No description provided for @cycleTipFollicular1.
  ///
  /// In en, this message translates to:
  /// **'Energy often climbs now — a good time to start something new.'**
  String get cycleTipFollicular1;

  /// No description provided for @cycleTipFollicular2.
  ///
  /// In en, this message translates to:
  /// **'Many feel sharper and more social in these days. Plan the busy things now.'**
  String get cycleTipFollicular2;

  /// No description provided for @cycleTipFollicular3.
  ///
  /// In en, this message translates to:
  /// **'A harder workout tends to feel easier in this phase.'**
  String get cycleTipFollicular3;

  /// No description provided for @cycleTipFollicular4.
  ///
  /// In en, this message translates to:
  /// **'Fresh vegetables and protein help the body build up again after the period.'**
  String get cycleTipFollicular4;

  /// No description provided for @cycleTipFertile1.
  ///
  /// In en, this message translates to:
  /// **'This is the most fertile part of the cycle, by the estimate.'**
  String get cycleTipFertile1;

  /// No description provided for @cycleTipFertile2.
  ///
  /// In en, this message translates to:
  /// **'Some notice clearer, stretchy discharge or a slight ache on one side — both are common now.'**
  String get cycleTipFertile2;

  /// No description provided for @cycleTipFertile3.
  ///
  /// In en, this message translates to:
  /// **'Confidence and energy often peak around ovulation. Enjoy it.'**
  String get cycleTipFertile3;

  /// No description provided for @cycleTipFertile4.
  ///
  /// In en, this message translates to:
  /// **'Trying to conceive? These are the days that count most.'**
  String get cycleTipFertile4;

  /// No description provided for @cycleTipLuteal1.
  ///
  /// In en, this message translates to:
  /// **'Cravings are common now. Complex carbs and a little dark chocolate are fine friends.'**
  String get cycleTipLuteal1;

  /// No description provided for @cycleTipLuteal2.
  ///
  /// In en, this message translates to:
  /// **'Feeling more sensitive is normal in these days. Be kind to yourself.'**
  String get cycleTipLuteal2;

  /// No description provided for @cycleTipLuteal3.
  ///
  /// In en, this message translates to:
  /// **'Magnesium-rich food — nuts, seeds, bananas — may ease tension before the period.'**
  String get cycleTipLuteal3;

  /// No description provided for @cycleTipLuteal4.
  ///
  /// In en, this message translates to:
  /// **'Lighter exercise — a walk, stretching, yoga — often feels best now.'**
  String get cycleTipLuteal4;

  /// No description provided for @cycleEndCheck.
  ///
  /// In en, this message translates to:
  /// **'Has your period ended? It started {days} days ago.'**
  String cycleEndCheck(String days);

  /// No description provided for @cycleEndCheckYes.
  ///
  /// In en, this message translates to:
  /// **'Yes, it ended'**
  String get cycleEndCheckYes;

  /// No description provided for @cycleEndCheckNo.
  ///
  /// In en, this message translates to:
  /// **'Still going'**
  String get cycleEndCheckNo;

  /// No description provided for @cycleQuickMood.
  ///
  /// In en, this message translates to:
  /// **'How do you feel today?'**
  String get cycleQuickMood;

  /// No description provided for @cycleTitle.
  ///
  /// In en, this message translates to:
  /// **'Cycle'**
  String get cycleTitle;

  /// No description provided for @cycleSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Your cycle, kept on this phone'**
  String get cycleSubtitle;

  /// No description provided for @cycleWelcome.
  ///
  /// In en, this message translates to:
  /// **'A few questions to begin'**
  String get cycleWelcome;

  /// No description provided for @cycleWelcomeBody.
  ///
  /// In en, this message translates to:
  /// **'Answer what you know; Nex learns the rest from what you log. Everything stays on this phone.'**
  String get cycleWelcomeBody;

  /// No description provided for @cycleAskLastStart.
  ///
  /// In en, this message translates to:
  /// **'When did your last period start?'**
  String get cycleAskLastStart;

  /// No description provided for @cycleAskPeriodLength.
  ///
  /// In en, this message translates to:
  /// **'How many days does it usually last?'**
  String get cycleAskPeriodLength;

  /// No description provided for @cycleAskCycleLength.
  ///
  /// In en, this message translates to:
  /// **'How many days from one period to the next?'**
  String get cycleAskCycleLength;

  /// No description provided for @cycleDontKnow.
  ///
  /// In en, this message translates to:
  /// **'I don\'t know'**
  String get cycleDontKnow;

  /// No description provided for @cyclePickDate.
  ///
  /// In en, this message translates to:
  /// **'Pick a date'**
  String get cyclePickDate;

  /// No description provided for @cycleDays.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 day} other{{count} days}}'**
  String cycleDays(int count);

  /// No description provided for @cycleBegin.
  ///
  /// In en, this message translates to:
  /// **'Begin'**
  String get cycleBegin;

  /// No description provided for @cycleDayOfPeriod.
  ///
  /// In en, this message translates to:
  /// **'Period, day {day}'**
  String cycleDayOfPeriod(String day);

  /// No description provided for @cyclePeriodDay.
  ///
  /// In en, this message translates to:
  /// **'Day {day} of this period'**
  String cyclePeriodDay(String day);

  /// No description provided for @cycleDaysUntil.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 day until your period} other{{count} days until your period}}'**
  String cycleDaysUntil(int count);

  /// No description provided for @cycleDueToday.
  ///
  /// In en, this message translates to:
  /// **'Your period may start today'**
  String get cycleDueToday;

  /// No description provided for @cycleLate.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 day late} other{{count} days late}}'**
  String cycleLate(int count);

  /// No description provided for @cycleDayOfCycle.
  ///
  /// In en, this message translates to:
  /// **'Day {day} of your cycle'**
  String cycleDayOfCycle(String day);

  /// No description provided for @cycleLikelyBetween.
  ///
  /// In en, this message translates to:
  /// **'Likely between {from} and {to}'**
  String cycleLikelyBetween(String from, String to);

  /// No description provided for @cycleForecastPaused.
  ///
  /// In en, this message translates to:
  /// **'The expected range has passed. Calendar estimates will resume after you log the next start.'**
  String get cycleForecastPaused;

  /// No description provided for @cycleStageUnknown.
  ///
  /// In en, this message translates to:
  /// **'Timing uncertain'**
  String get cycleStageUnknown;

  /// No description provided for @cycleConfidenceLow.
  ///
  /// In en, this message translates to:
  /// **'Still learning your cycle'**
  String get cycleConfidenceLow;

  /// No description provided for @cycleConfidenceMedium.
  ///
  /// In en, this message translates to:
  /// **'Getting to know your cycle'**
  String get cycleConfidenceMedium;

  /// No description provided for @cycleConfidenceHigh.
  ///
  /// In en, this message translates to:
  /// **'Based on your regular cycles'**
  String get cycleConfidenceHigh;

  /// No description provided for @cycleFertileNow.
  ///
  /// In en, this message translates to:
  /// **'Likely fertile days'**
  String get cycleFertileNow;

  /// No description provided for @cyclePeriodStarted.
  ///
  /// In en, this message translates to:
  /// **'Period started'**
  String get cyclePeriodStarted;

  /// No description provided for @cyclePeriodEnded.
  ///
  /// In en, this message translates to:
  /// **'Period ended'**
  String get cyclePeriodEnded;

  /// No description provided for @cycleAnotherDay.
  ///
  /// In en, this message translates to:
  /// **'On another day?'**
  String get cycleAnotherDay;

  /// No description provided for @cycleLogToday.
  ///
  /// In en, this message translates to:
  /// **'Log today'**
  String get cycleLogToday;

  /// No description provided for @cycleNothingLogged.
  ///
  /// In en, this message translates to:
  /// **'Nothing noted yet'**
  String get cycleNothingLogged;

  /// No description provided for @cycleDayToday.
  ///
  /// In en, this message translates to:
  /// **'today'**
  String get cycleDayToday;

  /// No description provided for @cycleDayOvulation.
  ///
  /// In en, this message translates to:
  /// **'likely ovulation'**
  String get cycleDayOvulation;

  /// No description provided for @cycleDayLogged.
  ///
  /// In en, this message translates to:
  /// **'logged'**
  String get cycleDayLogged;

  /// No description provided for @cycleWriteFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t save your changes. Try again.'**
  String get cycleWriteFailed;

  /// No description provided for @cyclePeriodOverlap.
  ///
  /// In en, this message translates to:
  /// **'Those dates overlap another period. Change them, or delete the other period first.'**
  String get cyclePeriodOverlap;

  /// No description provided for @cycleLegendOvulation.
  ///
  /// In en, this message translates to:
  /// **'Likely ovulation'**
  String get cycleLegendOvulation;

  /// No description provided for @cycleLegendPeriod.
  ///
  /// In en, this message translates to:
  /// **'Period'**
  String get cycleLegendPeriod;

  /// No description provided for @cycleLegendPredicted.
  ///
  /// In en, this message translates to:
  /// **'Expected'**
  String get cycleLegendPredicted;

  /// No description provided for @cycleLegendFertile.
  ///
  /// In en, this message translates to:
  /// **'Fertile window'**
  String get cycleLegendFertile;

  /// No description provided for @cycleInsights.
  ///
  /// In en, this message translates to:
  /// **'Your averages'**
  String get cycleInsights;

  /// No description provided for @cycleLengthHistory.
  ///
  /// In en, this message translates to:
  /// **'Recent cycle lengths'**
  String get cycleLengthHistory;

  /// No description provided for @cycleAverageCycle.
  ///
  /// In en, this message translates to:
  /// **'Cycle'**
  String get cycleAverageCycle;

  /// No description provided for @cycleCyclesCounted.
  ///
  /// In en, this message translates to:
  /// **'Cycles counted'**
  String get cycleCyclesCounted;

  /// No description provided for @cycleHistory.
  ///
  /// In en, this message translates to:
  /// **'Past periods'**
  String get cycleHistory;

  /// No description provided for @cycleOngoing.
  ///
  /// In en, this message translates to:
  /// **'ongoing'**
  String get cycleOngoing;

  /// No description provided for @cycleEditPeriod.
  ///
  /// In en, this message translates to:
  /// **'Edit period'**
  String get cycleEditPeriod;

  /// No description provided for @cycleStart.
  ///
  /// In en, this message translates to:
  /// **'Start'**
  String get cycleStart;

  /// No description provided for @cycleEnd.
  ///
  /// In en, this message translates to:
  /// **'End'**
  String get cycleEnd;

  /// No description provided for @cycleDeletePeriod.
  ///
  /// In en, this message translates to:
  /// **'Delete this period'**
  String get cycleDeletePeriod;

  /// No description provided for @cycleDeletePeriodConfirm.
  ///
  /// In en, this message translates to:
  /// **'This period will be removed from your history. This cannot be undone.'**
  String get cycleDeletePeriodConfirm;

  /// No description provided for @cycleDisclaimer.
  ///
  /// In en, this message translates to:
  /// **'Predictions are estimates from your own history. Cycle is not a method of contraception and does not replace a doctor.'**
  String get cycleDisclaimer;

  /// No description provided for @cyclePrivacy.
  ///
  /// In en, this message translates to:
  /// **'Kept only on this phone and in your backups. Sent to an AI service only if you let the assistant read it.'**
  String get cyclePrivacy;

  /// No description provided for @cycleAlertLate.
  ///
  /// In en, this message translates to:
  /// **'Your period is later than usual. Stress, travel and illness can all do this; if it goes on, or you might be pregnant, it is worth checking.'**
  String get cycleAlertLate;

  /// No description provided for @cycleAlertLongPeriod.
  ///
  /// In en, this message translates to:
  /// **'This period has gone on for more than eight days. If it keeps on, or is very heavy, talk to a doctor.'**
  String get cycleAlertLongPeriod;

  /// No description provided for @cycleAlertShortCycle.
  ///
  /// In en, this message translates to:
  /// **'Your last cycle was shorter than 21 days. One short cycle is common; if it happens often, mention it to a doctor.'**
  String get cycleAlertShortCycle;

  /// No description provided for @cycleAlertLongCycle.
  ///
  /// In en, this message translates to:
  /// **'Your last cycle was longer than 38 days. If your cycles stay this long, mention it to a doctor.'**
  String get cycleAlertLongCycle;

  /// No description provided for @cycleAlertIrregular.
  ///
  /// In en, this message translates to:
  /// **'Your cycles vary by more than a week, so predictions are wide. If this is new for you, a doctor can help.'**
  String get cycleAlertIrregular;

  /// No description provided for @cycleNotAdvice.
  ///
  /// In en, this message translates to:
  /// **'This is not medical advice.'**
  String get cycleNotAdvice;

  /// No description provided for @cycleFlow.
  ///
  /// In en, this message translates to:
  /// **'Flow'**
  String get cycleFlow;

  /// No description provided for @cycleFlowNone.
  ///
  /// In en, this message translates to:
  /// **'None'**
  String get cycleFlowNone;

  /// No description provided for @cycleFlowSpotting.
  ///
  /// In en, this message translates to:
  /// **'Spotting'**
  String get cycleFlowSpotting;

  /// No description provided for @cycleFlowLight.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get cycleFlowLight;

  /// No description provided for @cycleFlowMedium.
  ///
  /// In en, this message translates to:
  /// **'Medium'**
  String get cycleFlowMedium;

  /// No description provided for @cycleFlowHeavy.
  ///
  /// In en, this message translates to:
  /// **'Heavy'**
  String get cycleFlowHeavy;

  /// No description provided for @cycleMood.
  ///
  /// In en, this message translates to:
  /// **'Mood'**
  String get cycleMood;

  /// No description provided for @cycleMoodLow.
  ///
  /// In en, this message translates to:
  /// **'Low'**
  String get cycleMoodLow;

  /// No description provided for @cycleMoodSensitive.
  ///
  /// In en, this message translates to:
  /// **'Sensitive'**
  String get cycleMoodSensitive;

  /// No description provided for @cycleMoodCalm.
  ///
  /// In en, this message translates to:
  /// **'Calm'**
  String get cycleMoodCalm;

  /// No description provided for @cycleMoodGood.
  ///
  /// In en, this message translates to:
  /// **'Good'**
  String get cycleMoodGood;

  /// No description provided for @cycleMoodGreat.
  ///
  /// In en, this message translates to:
  /// **'Great'**
  String get cycleMoodGreat;

  /// No description provided for @cycleEnergy.
  ///
  /// In en, this message translates to:
  /// **'Energy'**
  String get cycleEnergy;

  /// No description provided for @cycleSymptoms.
  ///
  /// In en, this message translates to:
  /// **'Symptoms'**
  String get cycleSymptoms;

  /// No description provided for @cycleSymptomCramps.
  ///
  /// In en, this message translates to:
  /// **'Cramps'**
  String get cycleSymptomCramps;

  /// No description provided for @cycleSymptomHeadache.
  ///
  /// In en, this message translates to:
  /// **'Headache'**
  String get cycleSymptomHeadache;

  /// No description provided for @cycleSymptomBackPain.
  ///
  /// In en, this message translates to:
  /// **'Back pain'**
  String get cycleSymptomBackPain;

  /// No description provided for @cycleSymptomBloating.
  ///
  /// In en, this message translates to:
  /// **'Bloating'**
  String get cycleSymptomBloating;

  /// No description provided for @cycleSymptomBreastTenderness.
  ///
  /// In en, this message translates to:
  /// **'Tender breasts'**
  String get cycleSymptomBreastTenderness;

  /// No description provided for @cycleSymptomAcne.
  ///
  /// In en, this message translates to:
  /// **'Acne'**
  String get cycleSymptomAcne;

  /// No description provided for @cycleSymptomNausea.
  ///
  /// In en, this message translates to:
  /// **'Nausea'**
  String get cycleSymptomNausea;

  /// No description provided for @cycleSymptomFatigue.
  ///
  /// In en, this message translates to:
  /// **'Tiredness'**
  String get cycleSymptomFatigue;

  /// No description provided for @cycleSymptomCravings.
  ///
  /// In en, this message translates to:
  /// **'Cravings'**
  String get cycleSymptomCravings;

  /// No description provided for @cycleSymptomInsomnia.
  ///
  /// In en, this message translates to:
  /// **'Poor sleep'**
  String get cycleSymptomInsomnia;

  /// No description provided for @cycleSymptomDizziness.
  ///
  /// In en, this message translates to:
  /// **'Dizziness'**
  String get cycleSymptomDizziness;

  /// No description provided for @cycleSymptomDischarge.
  ///
  /// In en, this message translates to:
  /// **'Discharge'**
  String get cycleSymptomDischarge;

  /// No description provided for @cyclePainRelief.
  ///
  /// In en, this message translates to:
  /// **'Took pain relief'**
  String get cyclePainRelief;

  /// No description provided for @cycleIntimacy.
  ///
  /// In en, this message translates to:
  /// **'Intimacy'**
  String get cycleIntimacy;

  /// No description provided for @cyclePillTaken.
  ///
  /// In en, this message translates to:
  /// **'Took my pill'**
  String get cyclePillTaken;

  /// No description provided for @cycleNote.
  ///
  /// In en, this message translates to:
  /// **'Note'**
  String get cycleNote;

  /// No description provided for @cycleStartHere.
  ///
  /// In en, this message translates to:
  /// **'Period started this day'**
  String get cycleStartHere;

  /// No description provided for @cycleEndHere.
  ///
  /// In en, this message translates to:
  /// **'Period ended this day'**
  String get cycleEndHere;

  /// No description provided for @cycleSettings.
  ///
  /// In en, this message translates to:
  /// **'Cycle settings'**
  String get cycleSettings;

  /// No description provided for @cycleReminders.
  ///
  /// In en, this message translates to:
  /// **'Reminders'**
  String get cycleReminders;

  /// No description provided for @cycleRemindSoon.
  ///
  /// In en, this message translates to:
  /// **'Two days before my period'**
  String get cycleRemindSoon;

  /// No description provided for @cycleRemindLog.
  ///
  /// In en, this message translates to:
  /// **'Each evening of my period, to log the day'**
  String get cycleRemindLog;

  /// No description provided for @cycleRemindPill.
  ///
  /// In en, this message translates to:
  /// **'Daily pill'**
  String get cycleRemindPill;

  /// No description provided for @cycleRemindersHint.
  ///
  /// In en, this message translates to:
  /// **'Notifications only say “Nex reminder”, never what they are about.'**
  String get cycleRemindersHint;

  /// No description provided for @cycleTypicalLengths.
  ///
  /// In en, this message translates to:
  /// **'Typical lengths'**
  String get cycleTypicalLengths;

  /// No description provided for @cycleDeleteAll.
  ///
  /// In en, this message translates to:
  /// **'Delete all cycle data'**
  String get cycleDeleteAll;

  /// No description provided for @cycleDeleteAllConfirm.
  ///
  /// In en, this message translates to:
  /// **'Every period, every logged day and these settings are deleted from this phone, and the backups on this phone are replaced with one that does not hold them. Your notes are not touched. Copies you saved to a folder or shared are not changed. This cannot be undone.'**
  String get cycleDeleteAllConfirm;

  /// No description provided for @cycleDeleted.
  ///
  /// In en, this message translates to:
  /// **'Cycle data deleted'**
  String get cycleDeleted;

  /// No description provided for @cycleNotifyTitle.
  ///
  /// In en, this message translates to:
  /// **'Nex reminder'**
  String get cycleNotifyTitle;

  /// No description provided for @cycleNotifySoon.
  ///
  /// In en, this message translates to:
  /// **'A reminder for the coming days'**
  String get cycleNotifySoon;

  /// No description provided for @cycleNotifyLog.
  ///
  /// In en, this message translates to:
  /// **'Time for today\'s check-in'**
  String get cycleNotifyLog;

  /// No description provided for @cycleNotifyPill.
  ///
  /// In en, this message translates to:
  /// **'Your daily reminder'**
  String get cycleNotifyPill;

  /// No description provided for @cycleTurnOffTitle.
  ///
  /// In en, this message translates to:
  /// **'Turn off Cycle?'**
  String get cycleTurnOffTitle;

  /// No description provided for @cycleTurnOffBody.
  ///
  /// In en, this message translates to:
  /// **'Its page and reminders will be gone. Keep your cycle data for when you turn it back on, or delete it now?'**
  String get cycleTurnOffBody;

  /// No description provided for @cycleTurnOffKeep.
  ///
  /// In en, this message translates to:
  /// **'Keep data'**
  String get cycleTurnOffKeep;

  /// No description provided for @cycleTurnOffDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete data'**
  String get cycleTurnOffDelete;

  /// No description provided for @cycleMode.
  ///
  /// In en, this message translates to:
  /// **'Mode'**
  String get cycleMode;

  /// No description provided for @cycleModeNormal.
  ///
  /// In en, this message translates to:
  /// **'Tracking my cycle'**
  String get cycleModeNormal;

  /// No description provided for @cycleModeConceive.
  ///
  /// In en, this message translates to:
  /// **'Trying to conceive'**
  String get cycleModeConceive;

  /// No description provided for @cycleModePregnant.
  ///
  /// In en, this message translates to:
  /// **'Pregnant'**
  String get cycleModePregnant;

  /// No description provided for @cycleModeBreastfeeding.
  ///
  /// In en, this message translates to:
  /// **'Breastfeeding'**
  String get cycleModeBreastfeeding;

  /// No description provided for @cycleModeMenopause.
  ///
  /// In en, this message translates to:
  /// **'Perimenopause or menopause'**
  String get cycleModeMenopause;

  /// No description provided for @cycleModeNormalHint.
  ///
  /// In en, this message translates to:
  /// **'Predictions, the fertile window and gentle alerts.'**
  String get cycleModeNormalHint;

  /// No description provided for @cycleModeConceiveHint.
  ///
  /// In en, this message translates to:
  /// **'The fertile window and likely ovulation, front and centre.'**
  String get cycleModeConceiveHint;

  /// No description provided for @cycleModePregnantHint.
  ///
  /// In en, this message translates to:
  /// **'Weeks of pregnancy and the due date instead of predictions.'**
  String get cycleModePregnantHint;

  /// No description provided for @cycleModeOffHint.
  ///
  /// In en, this message translates to:
  /// **'Predictions are off; you can still log periods and days.'**
  String get cycleModeOffHint;

  /// No description provided for @cyclePredictionsOff.
  ///
  /// In en, this message translates to:
  /// **'Predictions are off in this mode. Logging works as always.'**
  String get cyclePredictionsOff;

  /// No description provided for @cycleFertileToday.
  ///
  /// In en, this message translates to:
  /// **'A likely fertile day'**
  String get cycleFertileToday;

  /// No description provided for @cycleUntilFertile.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 day to your fertile window} other{{count} days to your fertile window}}'**
  String cycleUntilFertile(int count);

  /// No description provided for @cycleOvulationOn.
  ///
  /// In en, this message translates to:
  /// **'Likely ovulation: {date}'**
  String cycleOvulationOn(String date);

  /// No description provided for @cyclePregnancyWeek.
  ///
  /// In en, this message translates to:
  /// **'Week {weeks}, day {days}'**
  String cyclePregnancyWeek(String weeks, String days);

  /// No description provided for @cycleDueDate.
  ///
  /// In en, this message translates to:
  /// **'Due date: {date}'**
  String cycleDueDate(String date);

  /// No description provided for @cycleTrimester.
  ///
  /// In en, this message translates to:
  /// **'Trimester {n}'**
  String cycleTrimester(String n);

  /// No description provided for @cycleDaysToGo.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 day to go} other{{count} days to go}}'**
  String cycleDaysToGo(int count);

  /// No description provided for @cyclePregnancyStart.
  ///
  /// In en, this message translates to:
  /// **'First day of the last period'**
  String get cyclePregnancyStart;

  /// No description provided for @cycleKnowDueDate.
  ///
  /// In en, this message translates to:
  /// **'I know my due date'**
  String get cycleKnowDueDate;

  /// No description provided for @cyclePregnancyNote.
  ///
  /// In en, this message translates to:
  /// **'Weeks are counted from the first day of your last period, the way doctors count them.'**
  String get cyclePregnancyNote;

  /// No description provided for @cyclePatterns.
  ///
  /// In en, this message translates to:
  /// **'Patterns'**
  String get cyclePatterns;

  /// No description provided for @cyclePatternsEmpty.
  ///
  /// In en, this message translates to:
  /// **'Patterns appear here after a couple of cycles with symptoms logged.'**
  String get cyclePatternsEmpty;

  /// No description provided for @cyclePatternBefore.
  ///
  /// In en, this message translates to:
  /// **'{symptom}: usually about {days} before your period'**
  String cyclePatternBefore(String symptom, String days);

  /// No description provided for @cyclePatternDuring.
  ///
  /// In en, this message translates to:
  /// **'{symptom}: usually during your period'**
  String cyclePatternDuring(String symptom);

  /// No description provided for @cyclePatternOvulation.
  ///
  /// In en, this message translates to:
  /// **'{symptom}: usually around ovulation'**
  String cyclePatternOvulation(String symptom);

  /// No description provided for @cycleReport.
  ///
  /// In en, this message translates to:
  /// **'Report for a doctor'**
  String get cycleReport;

  /// No description provided for @cycleReportTitle.
  ///
  /// In en, this message translates to:
  /// **'Cycle report'**
  String get cycleReportTitle;

  /// No description provided for @cycleReportMade.
  ///
  /// In en, this message translates to:
  /// **'Made with Nex on {date}'**
  String cycleReportMade(String date);

  /// No description provided for @cycleReportLmp.
  ///
  /// In en, this message translates to:
  /// **'Last period started'**
  String get cycleReportLmp;

  /// No description provided for @cycleReportNext.
  ///
  /// In en, this message translates to:
  /// **'Next period, likely'**
  String get cycleReportNext;

  /// No description provided for @cycleReportPeriods.
  ///
  /// In en, this message translates to:
  /// **'Recent periods'**
  String get cycleReportPeriods;

  /// No description provided for @cycleReportCycleLength.
  ///
  /// In en, this message translates to:
  /// **'Cycle length'**
  String get cycleReportCycleLength;

  /// No description provided for @cycleReportVariation.
  ///
  /// In en, this message translates to:
  /// **'Variation'**
  String get cycleReportVariation;

  /// No description provided for @cycleReportSymptoms.
  ///
  /// In en, this message translates to:
  /// **'Symptoms, last six months'**
  String get cycleReportSymptoms;

  /// No description provided for @cycleReportSave.
  ///
  /// In en, this message translates to:
  /// **'Save PDF'**
  String get cycleReportSave;

  /// No description provided for @cycleReportSaved.
  ///
  /// In en, this message translates to:
  /// **'Report saved'**
  String get cycleReportSaved;

  /// No description provided for @cycleAssistantAccess.
  ///
  /// In en, this message translates to:
  /// **'Let the assistant read Cycle'**
  String get cycleAssistantAccess;

  /// No description provided for @cycleAssistantAccessHint.
  ///
  /// In en, this message translates to:
  /// **'When on, a summary of your cycle is sent to your AI provider only when you ask the assistant about it. Off by default.'**
  String get cycleAssistantAccessHint;

  /// No description provided for @cycleFertilitySigns.
  ///
  /// In en, this message translates to:
  /// **'Fertility signs'**
  String get cycleFertilitySigns;

  /// No description provided for @cycleTemperature.
  ///
  /// In en, this message translates to:
  /// **'Temperature on waking (°C)'**
  String get cycleTemperature;

  /// No description provided for @cycleTemperatureHint.
  ///
  /// In en, this message translates to:
  /// **'On waking, between 34 and 43 °C'**
  String get cycleTemperatureHint;

  /// No description provided for @cycleTemperatureInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a temperature between 34 and 43.'**
  String get cycleTemperatureInvalid;

  /// No description provided for @cycleOvulationTest.
  ///
  /// In en, this message translates to:
  /// **'Ovulation test'**
  String get cycleOvulationTest;

  /// No description provided for @cycleTestNegative.
  ///
  /// In en, this message translates to:
  /// **'Negative'**
  String get cycleTestNegative;

  /// No description provided for @cycleTestPositive.
  ///
  /// In en, this message translates to:
  /// **'Positive'**
  String get cycleTestPositive;

  /// No description provided for @cycleMucus.
  ///
  /// In en, this message translates to:
  /// **'Cervical mucus'**
  String get cycleMucus;

  /// No description provided for @cycleMucusDry.
  ///
  /// In en, this message translates to:
  /// **'Dry'**
  String get cycleMucusDry;

  /// No description provided for @cycleMucusSticky.
  ///
  /// In en, this message translates to:
  /// **'Sticky'**
  String get cycleMucusSticky;

  /// No description provided for @cycleMucusCreamy.
  ///
  /// In en, this message translates to:
  /// **'Creamy'**
  String get cycleMucusCreamy;

  /// No description provided for @cycleMucusWatery.
  ///
  /// In en, this message translates to:
  /// **'Watery'**
  String get cycleMucusWatery;

  /// No description provided for @cycleMucusEggWhite.
  ///
  /// In en, this message translates to:
  /// **'Egg white'**
  String get cycleMucusEggWhite;

  /// No description provided for @cyclePositiveTest.
  ///
  /// In en, this message translates to:
  /// **'Positive ovulation test on {date}: ovulation is likely within a day or two.'**
  String cyclePositiveTest(String date);

  /// No description provided for @cycleBabyArrived.
  ///
  /// In en, this message translates to:
  /// **'Has your baby arrived?'**
  String get cycleBabyArrived;

  /// No description provided for @cycleBabyArrivedBody.
  ///
  /// In en, this message translates to:
  /// **'Congratulations. Breastfeeding keeps logging without predictions; or go back to tracking your cycle.'**
  String get cycleBabyArrivedBody;

  /// No description provided for @cycleGreetingMorning.
  ///
  /// In en, this message translates to:
  /// **'Good morning'**
  String get cycleGreetingMorning;

  /// No description provided for @cycleGreetingAfternoon.
  ///
  /// In en, this message translates to:
  /// **'Good afternoon'**
  String get cycleGreetingAfternoon;

  /// No description provided for @cycleGreetingEvening.
  ///
  /// In en, this message translates to:
  /// **'Good evening'**
  String get cycleGreetingEvening;

  /// No description provided for @cycleGreetingNight.
  ///
  /// In en, this message translates to:
  /// **'A quiet night'**
  String get cycleGreetingNight;

  /// No description provided for @cycleWhisperPeriod.
  ///
  /// In en, this message translates to:
  /// **'Be gentle with yourself today.'**
  String get cycleWhisperPeriod;

  /// No description provided for @cycleWhisperSoon.
  ///
  /// In en, this message translates to:
  /// **'Your period is near; a little extra rest is a kindness.'**
  String get cycleWhisperSoon;

  /// No description provided for @cycleWhisperFertile.
  ///
  /// In en, this message translates to:
  /// **'These are often the days your energy shines brightest.'**
  String get cycleWhisperFertile;

  /// No description provided for @cycleWhisperCalm.
  ///
  /// In en, this message translates to:
  /// **'Every day of your cycle is part of your own rhythm.'**
  String get cycleWhisperCalm;

  /// No description provided for @cycleWhisperPregnant.
  ///
  /// In en, this message translates to:
  /// **'Two heartbeats, one gentle rhythm.'**
  String get cycleWhisperPregnant;

  /// No description provided for @cycleGentle.
  ///
  /// In en, this message translates to:
  /// **'Gentle companion'**
  String get cycleGentle;

  /// No description provided for @cycleGentleHint.
  ///
  /// In en, this message translates to:
  /// **'On the days that are often harder — just before and at the start of a period, or when you log feeling low, sensitive or in pain — the assistant answers more softly and patiently. It never brings up your cycle. Only a line about tone is sent to your AI provider, never your cycle data. Off by default.'**
  String get cycleGentleHint;

  /// No description provided for @cycleProfileAbout.
  ///
  /// In en, this message translates to:
  /// **'Follows your menstrual cycle and predicts your next period and fertile days from your own history.\nLog how you feel and what you notice, and it shows you your body\'s patterns — and, if you like, the assistant becomes a gentler companion on harder days.\nEverything stays on this phone.'**
  String get cycleProfileAbout;

  /// No description provided for @localModelChoose.
  ///
  /// In en, this message translates to:
  /// **'Model'**
  String get localModelChoose;

  /// No description provided for @localModelOnPhone.
  ///
  /// In en, this message translates to:
  /// **'On this phone'**
  String get localModelOnPhone;

  /// No description provided for @localModelPartial.
  ///
  /// In en, this message translates to:
  /// **'{size} downloaded so far'**
  String localModelPartial(String size);

  /// No description provided for @localModelNoticeTitle.
  ///
  /// In en, this message translates to:
  /// **'Downloading {model}'**
  String localModelNoticeTitle(String model);

  /// No description provided for @chatLookedSearch.
  ///
  /// In en, this message translates to:
  /// **'Searched your notes'**
  String get chatLookedSearch;

  /// No description provided for @chatLookedCycle.
  ///
  /// In en, this message translates to:
  /// **'Read your Cycle summary'**
  String get chatLookedCycle;

  /// No description provided for @chatLookedThreads.
  ///
  /// In en, this message translates to:
  /// **'Looked at your threads'**
  String get chatLookedThreads;

  /// No description provided for @chatLookedNotes.
  ///
  /// In en, this message translates to:
  /// **'Read the notes asked about'**
  String get chatLookedNotes;

  /// No description provided for @chatLookedTags.
  ///
  /// In en, this message translates to:
  /// **'Looked at your tags'**
  String get chatLookedTags;

  /// No description provided for @chatLookedCommitments.
  ///
  /// In en, this message translates to:
  /// **'Looked at your recurring items'**
  String get chatLookedCommitments;

  /// No description provided for @chatLookedDeleted.
  ///
  /// In en, this message translates to:
  /// **'Looked in Recently Deleted'**
  String get chatLookedDeleted;

  /// Title of the on-device search model screen and its row in the intelligence settings.
  ///
  /// In en, this message translates to:
  /// **'On-device search'**
  String get searchModelTitle;

  /// What the on-device search model is and is not, at the top of its screen.
  ///
  /// In en, this message translates to:
  /// **'EmbeddingGemma 2 lets Nex find notes by what they mean, right on this phone — in search, in related notes, and when the assistant looks something up. It does not chat or write anything; it only finds. Nothing you write is sent anywhere for it, and it works with no internet.'**
  String get searchModelExplained;

  /// Banner after the search model installed and ran.
  ///
  /// In en, this message translates to:
  /// **'On-device search is ready. Your notes are being prepared for it in the background.'**
  String get searchModelReady;

  /// Body of the dialog confirming removal of the search model.
  ///
  /// In en, this message translates to:
  /// **'Search by meaning goes back to your AI provider, if it offers it. Your notes are not affected.'**
  String get searchModelDeleteBody;

  /// Subtitle of the on-device search row when the model is in use.
  ///
  /// In en, this message translates to:
  /// **'On — finds notes by meaning on this phone'**
  String get searchModelRowOn;

  /// Subtitle of the on-device search row when the model is not installed.
  ///
  /// In en, this message translates to:
  /// **'Find notes by meaning with no internet'**
  String get searchModelRowOff;

  /// Button on the on-device model screen: load the installed model again, retrying every backend.
  ///
  /// In en, this message translates to:
  /// **'Try loading it again'**
  String get localModelRetry;

  /// Heading of the reminder sheet
  ///
  /// In en, this message translates to:
  /// **'Set a reminder'**
  String get remindTitle;

  /// First row of the reminder sheet's day wheel
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get remindDayToday;

  /// Second row of the reminder sheet's day wheel
  ///
  /// In en, this message translates to:
  /// **'Tomorrow'**
  String get remindDayTomorrow;

  /// Primary button of the reminder sheet when the chosen day is today
  ///
  /// In en, this message translates to:
  /// **'Remind today at {time}'**
  String remindActionToday(String time);

  /// Primary button of the reminder sheet when the chosen day is tomorrow
  ///
  /// In en, this message translates to:
  /// **'Remind tomorrow at {time}'**
  String remindActionTomorrow(String time);

  /// Primary button of the reminder sheet for any other day
  ///
  /// In en, this message translates to:
  /// **'Remind on {date} at {time}'**
  String remindActionOn(String date, String time);

  /// Shown in place of the reminder sheet's button when the chosen time is in the past
  ///
  /// In en, this message translates to:
  /// **'That moment has already gone by'**
  String get remindPast;

  /// Settings row for the once-a-day notification
  ///
  /// In en, this message translates to:
  /// **'Daily nudge'**
  String get nudgeTitle;

  /// Explains the daily nudge
  ///
  /// In en, this message translates to:
  /// **'One notification a day, at a time you choose'**
  String get nudgeSubtitle;

  /// Settings switch under the daily nudge: allow it to quote a note written on the same date in an earlier year
  ///
  /// In en, this message translates to:
  /// **'On this day'**
  String get nudgeMemoriesTitle;

  /// Explains the On this day switch of the daily nudge
  ///
  /// In en, this message translates to:
  /// **'On a day with nothing due, bring back a note you wrote on this date in an earlier year'**
  String get nudgeMemoriesSubtitle;

  /// The row that opens the daily nudge's time picker
  ///
  /// In en, this message translates to:
  /// **'Time'**
  String get nudgeTime;

  /// Notification title before noon
  ///
  /// In en, this message translates to:
  /// **'Good morning, {name}'**
  String nudgeGreetingMorning(String name);

  /// Notification title the rest of the day
  ///
  /// In en, this message translates to:
  /// **'Hello, {name}'**
  String nudgeGreetingDay(String name);

  /// Notification title when there is no name
  ///
  /// In en, this message translates to:
  /// **'Nex'**
  String get nudgeGreetingPlain;

  /// Plain-language gloss under the model's verbatim licence notice
  ///
  /// In en, this message translates to:
  /// **'In short: the model belongs to its maker, it comes with its own terms, and downloading it means accepting them.'**
  String get localModelLicenseGloss;

  /// Reminder countdown on a card, minutes
  ///
  /// In en, this message translates to:
  /// **'{count}m'**
  String timeMinutesShort(int count);

  /// Reminder countdown on a card, hours
  ///
  /// In en, this message translates to:
  /// **'{count}h'**
  String timeHoursShort(int count);

  /// Reminder countdown on a card, days
  ///
  /// In en, this message translates to:
  /// **'{count}d'**
  String timeDaysShort(int count);

  /// A reminder whose time has passed
  ///
  /// In en, this message translates to:
  /// **'Overdue'**
  String get remindOverdue;

  /// A reminder due later today
  ///
  /// In en, this message translates to:
  /// **'Today at {time}'**
  String remindWhenToday(String time);

  /// A reminder due tomorrow
  ///
  /// In en, this message translates to:
  /// **'Tomorrow at {time}'**
  String remindWhenTomorrow(String time);

  /// A reminder due on a named date
  ///
  /// In en, this message translates to:
  /// **'{date} at {time}'**
  String remindWhenOn(String date, String time);

  /// Header of the reminder picker when one is already set
  ///
  /// In en, this message translates to:
  /// **'Set for {when}'**
  String remindCurrent(String when);

  /// Hint under the no-op swipe action
  ///
  /// In en, this message translates to:
  /// **'This edge does nothing'**
  String get swipeNoneHint;

  /// Hint under the delete swipe action
  ///
  /// In en, this message translates to:
  /// **'Move the note to Recently Deleted'**
  String get swipeDeleteHint;

  /// Hint under the add-tag swipe action
  ///
  /// In en, this message translates to:
  /// **'Pick a tag for the note'**
  String get swipeAddTagHint;

  /// Hint under the pin swipe action
  ///
  /// In en, this message translates to:
  /// **'Keep the note at the top of the timeline'**
  String get swipePinHint;

  /// Hint under the reminder swipe action
  ///
  /// In en, this message translates to:
  /// **'Choose when it should come back'**
  String get swipeRemindHint;

  /// Hint under the share swipe action
  ///
  /// In en, this message translates to:
  /// **'Send the note to another app'**
  String get swipeShareHint;

  /// Hint under the ask-the-assistant swipe action
  ///
  /// In en, this message translates to:
  /// **'Open the assistant on this note'**
  String get swipeAskHint;

  /// A file past the in-app preview size limit
  ///
  /// In en, this message translates to:
  /// **'Too large to show here — open it in another app.'**
  String get filePreviewTooLarge;

  /// A file that failed to open, with the runtime's own message
  ///
  /// In en, this message translates to:
  /// **'This file could not be read — {error}'**
  String filePreviewUnreadable(String error);

  /// A CSV or TSV file with more rows than the preview draws
  ///
  /// In en, this message translates to:
  /// **'Showing the first {count} rows.'**
  String tableTruncated(int count);

  /// Selection menu: make the selected text bold
  ///
  /// In en, this message translates to:
  /// **'Bold'**
  String get formatBold;

  /// Selection menu: make the selected text italic
  ///
  /// In en, this message translates to:
  /// **'Italic'**
  String get formatItalic;

  /// Selection menu: set the selected text in a monospace face
  ///
  /// In en, this message translates to:
  /// **'Mono'**
  String get formatMono;

  /// Selection menu: strike the selected text through
  ///
  /// In en, this message translates to:
  /// **'Strikethrough'**
  String get formatStrikethrough;

  /// Selection menu: mark the selected lines as a quotation
  ///
  /// In en, this message translates to:
  /// **'Quote'**
  String get formatQuote;

  /// Selection menu: turn the selected text into a link
  ///
  /// In en, this message translates to:
  /// **'Link'**
  String get formatLink;

  /// Selection menu: remove formatting from the selection
  ///
  /// In en, this message translates to:
  /// **'Regular'**
  String get formatClear;

  /// A .docx longer than the in-app preview reads
  ///
  /// In en, this message translates to:
  /// **'Only the start of this document is shown — open it in another app for the rest.'**
  String get documentTruncated;

  /// A .docx the in-app reader could not open at all
  ///
  /// In en, this message translates to:
  /// **'This document could not be shown here.'**
  String get documentUnreadable;

  /// Shown under the progress bar when a download is interrupted
  ///
  /// In en, this message translates to:
  /// **'Download stopped'**
  String get downloadStopped;

  /// Button that picks a stopped download up where it left off
  ///
  /// In en, this message translates to:
  /// **'Resume'**
  String get resumeDownload;

  /// Notification title while the update downloads
  ///
  /// In en, this message translates to:
  /// **'Downloading update'**
  String get updateDownloadingTitle;

  /// Notification title once the installer has landed
  ///
  /// In en, this message translates to:
  /// **'Update ready'**
  String get updateReadyTitle;

  /// Notification body once the installer has landed
  ///
  /// In en, this message translates to:
  /// **'Tap to install'**
  String get updateReadyBody;

  /// Action that makes a note’s timeline card show all of it
  ///
  /// In en, this message translates to:
  /// **'Show in full'**
  String get expandCard;

  /// Action that puts an expanded timeline card back to its normal height
  ///
  /// In en, this message translates to:
  /// **'Show two lines'**
  String get collapseCard;

  /// Title of the user guide screen
  ///
  /// In en, this message translates to:
  /// **'How Nex works'**
  String get guideTitle;

  /// Settings row subtitle for the user guide
  ///
  /// In en, this message translates to:
  /// **'Everything the app does, in one place'**
  String get guideSubtitle;

  /// Shown if the bundled guide file is missing
  ///
  /// In en, this message translates to:
  /// **'The guide could not be opened.'**
  String get guideUnavailable;

  /// Onboarding page title about privacy
  ///
  /// In en, this message translates to:
  /// **'It stays yours'**
  String get onboardingYoursTitle;

  /// Onboarding page body about privacy
  ///
  /// In en, this message translates to:
  /// **'No account and no server: your notes live on this phone and work offline. Lock the app with your fingerprint, keep passwords and cards in a private vault, and back up to a folder you choose — your keys and settings encrypted, your notes in files you can always open. No streaks, no nagging.'**
  String get onboardingYoursBody;

  /// Heading above the guide link on the last onboarding step
  ///
  /// In en, this message translates to:
  /// **'Not sure where something is?'**
  String get onboardingGuideTitle;

  /// Text above the guide link on the last onboarding step
  ///
  /// In en, this message translates to:
  /// **'The guide walks through everything, and it is always in Settings.'**
  String get onboardingGuideBody;

  /// Button that opens the user guide from onboarding
  ///
  /// In en, this message translates to:
  /// **'Read the guide'**
  String get onboardingGuideOpen;

  /// Onboarding page heading about search
  ///
  /// In en, this message translates to:
  /// **'Find it again'**
  String get onboardingFindTitle;

  /// Onboarding page body about search
  ///
  /// In en, this message translates to:
  /// **'Search reads Persian the way it is typed — either form of a letter, the half-space, Persian or Latin digits — and offers the closest note when nothing matches. Tags, threads and pins are there for later, if you want them.'**
  String get onboardingFindBody;

  /// What the search field types in the onboarding illustration. Persian uses the Arabic spelling on purpose, to show it still matches.
  ///
  /// In en, this message translates to:
  /// **'book'**
  String get onboardingFindQuery;

  /// The word highlighted in the onboarding illustration results; must appear in both results.
  ///
  /// In en, this message translates to:
  /// **'book'**
  String get onboardingFindMatch;

  /// First search result in the onboarding illustration
  ///
  /// In en, this message translates to:
  /// **'Borrow a book from the library on Saturday'**
  String get onboardingFindResultA;

  /// Second search result in the onboarding illustration
  ///
  /// In en, this message translates to:
  /// **'Books to read this year'**
  String get onboardingFindResultB;

  /// Chip under the search illustration in onboarding
  ///
  /// In en, this message translates to:
  /// **'AI is optional, and off by default'**
  String get onboardingFindAi;

  /// Point on the onboarding privacy page
  ///
  /// In en, this message translates to:
  /// **'Works offline'**
  String get onboardingYoursOffline;

  /// Point on the onboarding privacy page
  ///
  /// In en, this message translates to:
  /// **'Fingerprint lock'**
  String get onboardingYoursLock;

  /// Point on the onboarding privacy page
  ///
  /// In en, this message translates to:
  /// **'Private vault'**
  String get onboardingYoursVault;

  /// Point on the onboarding privacy page
  ///
  /// In en, this message translates to:
  /// **'Your own backups'**
  String get onboardingYoursBackup;

  /// Caption over the live greeting preview on the last onboarding step
  ///
  /// In en, this message translates to:
  /// **'How Nex will greet you'**
  String get onboardingSetupPreview;

  /// Screen-reader label for the onboarding progress bar
  ///
  /// In en, this message translates to:
  /// **'Step {step} of {total}'**
  String onboardingStep(int step, int total);

  /// No description provided for @modulesSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search modules…'**
  String get modulesSearchHint;

  /// No description provided for @modulesSearchEmpty.
  ///
  /// In en, this message translates to:
  /// **'No matching modules. Try another name or keyword.'**
  String get modulesSearchEmpty;

  /// Modules destination and page title
  ///
  /// In en, this message translates to:
  /// **'Modules'**
  String get modulesTitle;

  /// Intro on the Modules page
  ///
  /// In en, this message translates to:
  /// **'Tap a module for details. Add only what you need.'**
  String get modulesIntro;

  /// No description provided for @modulesWorkspace.
  ///
  /// In en, this message translates to:
  /// **'Nex workspace'**
  String get modulesWorkspace;

  /// No description provided for @modulesTagline.
  ///
  /// In en, this message translates to:
  /// **'Keep what you use close. Find the rest when you need it.'**
  String get modulesTagline;

  /// No description provided for @modulesMine.
  ///
  /// In en, this message translates to:
  /// **'My modules'**
  String get modulesMine;

  /// No description provided for @modulesExplore.
  ///
  /// In en, this message translates to:
  /// **'Explore'**
  String get modulesExplore;

  /// No description provided for @modulesShelfTitle.
  ///
  /// In en, this message translates to:
  /// **'Your shelf'**
  String get modulesShelfTitle;

  /// No description provided for @modulesDetailMode.
  ///
  /// In en, this message translates to:
  /// **'My details'**
  String get modulesDetailMode;

  /// No description provided for @modulesCompactMode.
  ///
  /// In en, this message translates to:
  /// **'Compact'**
  String get modulesCompactMode;

  /// No description provided for @modulesDetailIntro.
  ///
  /// In en, this message translates to:
  /// **'A snapshot of what’s in your modules.'**
  String get modulesDetailIntro;

  /// No description provided for @modulesShelfHint.
  ///
  /// In en, this message translates to:
  /// **'Tap a module to open its preview.'**
  String get modulesShelfHint;

  /// No description provided for @modulesLocalFacts.
  ///
  /// In en, this message translates to:
  /// **'These details come from your device.'**
  String get modulesLocalFacts;

  /// No description provided for @modulesMoreTools.
  ///
  /// In en, this message translates to:
  /// **'Find more tools'**
  String get modulesMoreTools;

  /// No description provided for @modulesBrowse.
  ///
  /// In en, this message translates to:
  /// **'Browse the collection'**
  String get modulesBrowse;

  /// No description provided for @modulesDiscover.
  ///
  /// In en, this message translates to:
  /// **'Discover modules'**
  String get modulesDiscover;

  /// No description provided for @modulesDiscoverHint.
  ///
  /// In en, this message translates to:
  /// **'Add only the tools you want in your workspace.'**
  String get modulesDiscoverHint;

  /// No description provided for @chatDeleteOne.
  ///
  /// In en, this message translates to:
  /// **'Delete this conversation?'**
  String get chatDeleteOne;

  /// No description provided for @chatDeleteWarning.
  ///
  /// In en, this message translates to:
  /// **'This cannot be undone.'**
  String get chatDeleteWarning;

  /// No description provided for @modulesResults.
  ///
  /// In en, this message translates to:
  /// **'Results across all modules'**
  String get modulesResults;

  /// No description provided for @replaceValuesTitle.
  ///
  /// In en, this message translates to:
  /// **'Replace current values?'**
  String get replaceValuesTitle;

  /// No description provided for @replaceValuesAction.
  ///
  /// In en, this message translates to:
  /// **'Replace'**
  String get replaceValuesAction;

  /// No description provided for @enterName.
  ///
  /// In en, this message translates to:
  /// **'Enter a name.'**
  String get enterName;

  /// Remove a typed tag before committing the selection
  ///
  /// In en, this message translates to:
  /// **'Remove {name} from the selection'**
  String removePendingTag(String name);

  /// No description provided for @modulesSettingsIntro.
  ///
  /// In en, this message translates to:
  /// **'Manage your shelf and the shortcuts above your notes.'**
  String get modulesSettingsIntro;

  /// No description provided for @modulesSettingsLabel.
  ///
  /// In en, this message translates to:
  /// **'Module settings'**
  String get modulesSettingsLabel;

  /// No description provided for @modulesArrangePin.
  ///
  /// In en, this message translates to:
  /// **'Arrange & pin'**
  String get modulesArrangePin;

  /// No description provided for @modulesNoPins.
  ///
  /// In en, this message translates to:
  /// **'No pinned module shortcuts yet.'**
  String get modulesNoPins;

  /// No description provided for @modulesRecordLabel.
  ///
  /// In en, this message translates to:
  /// **'{module, select, parking{Parking sessions} maintenance{Assets tracked} occasions{Saved occasions} warranty{Saved warranties} expenses{Transactions recorded} cycle{Periods recorded} other{Saved records}}'**
  String modulesRecordLabel(String module);

  /// No description provided for @modulesGripHelp.
  ///
  /// In en, this message translates to:
  /// **'Drag by the grip. With a keyboard, use the up and down arrow keys.'**
  String get modulesGripHelp;

  /// Section of modules that are on
  ///
  /// In en, this message translates to:
  /// **'Added'**
  String get modulesAdded;

  /// Section of modules that can be added
  ///
  /// In en, this message translates to:
  /// **'Available'**
  String get modulesAvailable;

  /// Button that adds a module
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get moduleAdd;

  /// Button that opens a module
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get moduleOpen;

  /// Button that removes a module
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get moduleRemove;

  /// Tools tile that opens the Modules page
  ///
  /// In en, this message translates to:
  /// **'Add modules'**
  String get modulesManage;

  /// Subtitle of the Tools tile that opens the Modules page
  ///
  /// In en, this message translates to:
  /// **'Extra features, only if you want them'**
  String get modulesManageHint;

  /// Footnote on the Modules page
  ///
  /// In en, this message translates to:
  /// **'Each one stays out of the app until you add it, and leaves when you remove it.'**
  String get modulesMore;

  /// Shown under Added when no module is on
  ///
  /// In en, this message translates to:
  /// **'Nothing added yet'**
  String get modulesEmpty;

  /// Chip on the Cycle module card
  ///
  /// In en, this message translates to:
  /// **'Predicts your next period'**
  String get moduleCyclePointPredict;

  /// Chip on the Cycle module card
  ///
  /// In en, this message translates to:
  /// **'Daily log and patterns'**
  String get moduleCyclePointLog;

  /// Chip on the Cycle module card
  ///
  /// In en, this message translates to:
  /// **'Pregnancy and more'**
  String get moduleCyclePointModes;

  /// Chip on the Cycle module card
  ///
  /// In en, this message translates to:
  /// **'Only on this phone'**
  String get moduleCyclePointPrivate;

  /// Settings search result for Cycle, saying where it lives
  ///
  /// In en, this message translates to:
  /// **'In Modules'**
  String get cycleInModules;

  /// Title of the remove-module question
  ///
  /// In en, this message translates to:
  /// **'Remove {name}?'**
  String moduleRemoveTitle(String name);

  /// Body of the remove-module question
  ///
  /// In en, this message translates to:
  /// **'Its records can stay on this phone, ready if you add it again, or be deleted now.'**
  String get moduleRemoveBody;

  /// Remove a module but keep its data
  ///
  /// In en, this message translates to:
  /// **'Remove, keep data'**
  String get moduleRemoveKeep;

  /// Remove a module and delete its data
  ///
  /// In en, this message translates to:
  /// **'Remove and delete'**
  String get moduleRemoveDelete;

  /// Install step
  ///
  /// In en, this message translates to:
  /// **'Preparing'**
  String get moduleStepPrepare;

  /// Install step
  ///
  /// In en, this message translates to:
  /// **'Setting up'**
  String get moduleStepSetUp;

  /// Install step
  ///
  /// In en, this message translates to:
  /// **'Adding to Modules'**
  String get moduleStepAddToTools;

  /// Remove step
  ///
  /// In en, this message translates to:
  /// **'Removing from Modules'**
  String get moduleStepRemoveFromTools;

  /// Remove step
  ///
  /// In en, this message translates to:
  /// **'Tidying up'**
  String get moduleStepTidy;

  /// Banner after a module is added
  ///
  /// In en, this message translates to:
  /// **'{name} is in Modules now'**
  String moduleAddedBanner(String name);

  /// Notification destination fallback message
  ///
  /// In en, this message translates to:
  /// **'This module is currently unavailable or switched off.'**
  String get moduleNotificationUnavailable;

  /// Notification destination fallback message
  ///
  /// In en, this message translates to:
  /// **'This item was removed or archived. Opening its module.'**
  String get moduleNotificationItemMissing;

  /// Banner after a module is removed
  ///
  /// In en, this message translates to:
  /// **'{name} removed'**
  String moduleRemovedBanner(String name);

  /// Heading of the coming-soon modules on the Modules page
  ///
  /// In en, this message translates to:
  /// **'On the way'**
  String get modulesComing;

  /// Badge: a module coming soon
  ///
  /// In en, this message translates to:
  /// **'Soon'**
  String get moduleStageSoon;

  /// Badge: a module that is planned
  ///
  /// In en, this message translates to:
  /// **'Planned'**
  String get moduleStagePlanned;

  /// Row at the foot of the Modules page that opens feedback
  ///
  /// In en, this message translates to:
  /// **'Have an idea for a module? Tell us'**
  String get modulesSuggest;

  /// Title of the module-idea sheet opened from the Modules page
  ///
  /// In en, this message translates to:
  /// **'An idea for a module'**
  String get moduleIdeaTitle;

  /// Lead under the module-idea title
  ///
  /// In en, this message translates to:
  /// **'What would you add to Nex? A sentence or two is enough: what it is for, and who it would help.'**
  String get moduleIdeaLead;

  /// Hint in the module-idea text box
  ///
  /// In en, this message translates to:
  /// **'For example: a shelf for warranty cards, with a reminder a month before each one runs out'**
  String get moduleIdeaHint;

  /// Send button of the module-idea sheet
  ///
  /// In en, this message translates to:
  /// **'Send the idea'**
  String get moduleIdeaSend;

  /// Planned module title: quitting smoking
  ///
  /// In en, this message translates to:
  /// **'Smoke-free'**
  String get planSmokeFreeTitle;

  /// Planned module: quitting smoking
  ///
  /// In en, this message translates to:
  /// **'Counts the days, the cigarettes not smoked and the money kept. A craving logged in one tap, what sets them off, and what your body gets back along the way.'**
  String get planSmokeFreeAbout;

  /// Planned module title: gold buying helper
  ///
  /// In en, this message translates to:
  /// **'Gold check'**
  String get planGoldTitle;

  /// Planned module: gold buying helper
  ///
  /// In en, this message translates to:
  /// **'Before you pay, what the piece should cost: weight, karat and the day\'s price, with the making charge, the seller\'s profit and the tax worked out the way the invoice should show them. Each piece\'s receipt kept for the day you sell.'**
  String get planGoldAbout;

  /// Planned module title: parking spot
  ///
  /// In en, this message translates to:
  /// **'Where I parked'**
  String get planParkingTitle;

  /// Planned module: parking spot
  ///
  /// In en, this message translates to:
  /// **'One tap saves where the car is: the spot on a map, the floor and pillar, a photo and a note. A reminder before the parking time runs out.'**
  String get planParkingAbout;

  /// Planned module title: Telegram connection
  ///
  /// In en, this message translates to:
  /// **'Telegram bridge'**
  String get planTelegramTitle;

  /// No description provided for @planDeviceInfoTitle.
  ///
  /// In en, this message translates to:
  /// **'My Device'**
  String get planDeviceInfoTitle;

  /// No description provided for @planDeviceInfoAbout.
  ///
  /// In en, this message translates to:
  /// **'See your phone’s model, Android version, battery level, and available storage in one place.'**
  String get planDeviceInfoAbout;

  /// No description provided for @planExerciseAbout.
  ///
  /// In en, this message translates to:
  /// **'Desk movement breaks for long workdays, with gentle shoulder and wrist stretches and short walks.'**
  String get planExerciseAbout;

  /// No description provided for @planExerciseTitle.
  ///
  /// In en, this message translates to:
  /// **'Exercise'**
  String get planExerciseTitle;

  /// No description provided for @planMeditationAbout.
  ///
  /// In en, this message translates to:
  /// **'Short guided sessions for taking a quiet break or resetting your focus.'**
  String get planMeditationAbout;

  /// No description provided for @planMeditationTitle.
  ///
  /// In en, this message translates to:
  /// **'Meditation'**
  String get planMeditationTitle;

  /// Planned module: Telegram connection
  ///
  /// In en, this message translates to:
  /// **'Forward a message to your own Telegram bot and it lands in Nex as a note. Your bot and your token, read straight from this phone, with no server of ours in between.'**
  String get planTelegramAbout;

  /// Coming-soon module: Iranian cheque management
  ///
  /// In en, this message translates to:
  /// **'Cheque manager'**
  String get planChequeManagerTitle;

  /// Coming-soon module: Iranian cheque management
  ///
  /// In en, this message translates to:
  /// **'Track incoming and outgoing cheques, due dates and collection status, with Persian-calendar dates and reminders tailored to the Iranian market.'**
  String get planChequeManagerAbout;

  /// Coming-soon module: advanced language learning
  ///
  /// In en, this message translates to:
  /// **'Language learning'**
  String get planLanguageLearningTitle;

  /// Coming-soon module: advanced language learning
  ///
  /// In en, this message translates to:
  /// **'Learn and review a language through short lessons and exercises, learning cards on the home screen and interactive notification reminders.'**
  String get planLanguageLearningAbout;

  /// Planned module title: turns a plain request into a well-made AI prompt
  ///
  /// In en, this message translates to:
  /// **'Prompt Studio'**
  String get planPromptStudioTitle;

  /// Planned module: turns a plain request into a well-made AI prompt
  ///
  /// In en, this message translates to:
  /// **'Write what you want in plain words, and Nex turns it into a clear, complete prompt for any AI: the role, the context, the steps and the shape of the answer. Keep the ones that work as notes. It uses your own AI provider.'**
  String get planPromptStudioAbout;

  /// Planned module title: language learning
  ///
  /// In en, this message translates to:
  /// **'Word by word'**
  String get planWordsTitle;

  /// Planned module: language learning
  ///
  /// In en, this message translates to:
  /// **'Save words and phrases from whatever you read, then review a few at a time, spaced so they stay. Your own notes become the lesson.'**
  String get planWordsAbout;

  /// Planned module title: medicines
  ///
  /// In en, this message translates to:
  /// **'Medicine cabinet'**
  String get planMedicineTitle;

  /// Planned module: medicines
  ///
  /// In en, this message translates to:
  /// **'What you take and when, a gentle reminder for each dose, and the boxes in the cupboard with their expiry dates.'**
  String get planMedicineAbout;

  /// Planned module title: warranties and receipts
  ///
  /// In en, this message translates to:
  /// **'Warranties'**
  String get planWarrantyTitle;

  /// Planned module: warranties
  ///
  /// In en, this message translates to:
  /// **'The receipt and the warranty card of everything you buy, in a photo, and a reminder before the warranty ends, while a call still costs nothing.'**
  String get planWarrantyAbout;

  /// Planned module title: lending
  ///
  /// In en, this message translates to:
  /// **'Lent & borrowed'**
  String get planLentTitle;

  /// Planned module: lending
  ///
  /// In en, this message translates to:
  /// **'Who owes you and whom you owe, money or things, with a quiet reminder on the day it was due back.'**
  String get planLentAbout;

  /// Planned module title: habits
  ///
  /// In en, this message translates to:
  /// **'Habits'**
  String get planHabitsTitle;

  /// Planned module: habits
  ///
  /// In en, this message translates to:
  /// **'The small things you want to keep doing, ticked off in a tap, with streaks that forgive a missed day.'**
  String get planHabitsAbout;

  /// Title of the dialog asking where a link should point
  ///
  /// In en, this message translates to:
  /// **'Add link'**
  String get addLink;

  /// Label of the field holding a link’s URL
  ///
  /// In en, this message translates to:
  /// **'Address'**
  String get linkAddress;

  /// Confirms a reminder and says how far off it is
  ///
  /// In en, this message translates to:
  /// **'Reminder set — {when} from now'**
  String remindSetIn(String when);

  /// No description provided for @remindInDays.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 day} other{{count} days}}'**
  String remindInDays(int count);

  /// No description provided for @remindInHours.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 hour} other{{count} hours}}'**
  String remindInHours(int count);

  /// No description provided for @remindInMinutes.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 minute} other{{count} minutes}}'**
  String remindInMinutes(int count);

  /// Scheduling failed even though the due date was stored
  ///
  /// In en, this message translates to:
  /// **'That time was saved on the note, but this phone would not take the alarm.'**
  String get remindNotScheduled;

  /// Shown when notification permission is refused
  ///
  /// In en, this message translates to:
  /// **'Nex needs permission to send notifications.'**
  String get remindDenied;

  /// Shown when microphone permission is refused and a recording cannot start
  ///
  /// In en, this message translates to:
  /// **'Nex needs permission to use the microphone. You can grant it in your device\'s app settings.'**
  String get micDenied;

  /// Shown in the results area when a search throws
  ///
  /// In en, this message translates to:
  /// **'That search could not be run.'**
  String get searchFailed;

  /// Tooltip on the minus button of a Cycle length stepper.
  ///
  /// In en, this message translates to:
  /// **'One day fewer'**
  String get cycleStepFewer;

  /// Tooltip on the plus button of a Cycle length stepper.
  ///
  /// In en, this message translates to:
  /// **'One day more'**
  String get cycleStepMore;

  /// One-time capsule over the + button; tapping it dismisses it.
  ///
  /// In en, this message translates to:
  /// **'Hold + for the assistant'**
  String get assistantHoldHint;

  /// No description provided for @gotIt.
  ///
  /// In en, this message translates to:
  /// **'Got it'**
  String get gotIt;

  /// AI tool on a YouTube link: watch the video and summarise what is in it.
  ///
  /// In en, this message translates to:
  /// **'Analyze video'**
  String get aiAnalyzeVideo;

  /// Shown when a YouTube video analysis returns nothing.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t reach Gemini to analyze this video. Check the connection and try again.'**
  String get aiVideoFailed;

  /// Shown when an on-demand summary produces nothing
  ///
  /// In en, this message translates to:
  /// **'No summary came back for this note.'**
  String get summarizeFailed;

  /// No description provided for @unsavedChanges.
  ///
  /// In en, this message translates to:
  /// **'Discard unsaved changes?'**
  String get unsavedChanges;

  /// No description provided for @keepEditing.
  ///
  /// In en, this message translates to:
  /// **'Keep editing'**
  String get keepEditing;

  /// No description provided for @checklistItemCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{1 item} other{{count} items}}'**
  String checklistItemCount(int count);

  /// No description provided for @annotateColor.
  ///
  /// In en, this message translates to:
  /// **'{color, select, white{White} black{Black} red{Red} yellow{Yellow} green{Green} blue{Blue} other{Color}}'**
  String annotateColor(String color);

  /// No description provided for @annotateStrokeWidth.
  ///
  /// In en, this message translates to:
  /// **'Stroke width'**
  String get annotateStrokeWidth;

  /// No description provided for @playAudio.
  ///
  /// In en, this message translates to:
  /// **'Play audio'**
  String get playAudio;

  /// No description provided for @pauseAudio.
  ///
  /// In en, this message translates to:
  /// **'Pause audio'**
  String get pauseAudio;

  /// No description provided for @convertToMarkdown.
  ///
  /// In en, this message translates to:
  /// **'Convert to MD'**
  String get convertToMarkdown;

  /// No description provided for @convertToNote.
  ///
  /// In en, this message translates to:
  /// **'Convert to note'**
  String get convertToNote;

  /// No description provided for @markdownConvertFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not convert this file. The original is still safe. Markdown files must be UTF-8 and at most 16 MB.'**
  String get markdownConvertFailed;

  /// No description provided for @fullBackupTitle.
  ///
  /// In en, this message translates to:
  /// **'Complete device backup'**
  String get fullBackupTitle;

  /// No description provided for @fullBackupPrivateHint.
  ///
  /// In en, this message translates to:
  /// **'Encrypts your library, settings and API keys with this recovery code. Save the code separately: without it this backup cannot be restored. This backup can replace your current library.'**
  String get fullBackupPrivateHint;

  /// No description provided for @backupKeySaved.
  ///
  /// In en, this message translates to:
  /// **'I saved the recovery code somewhere safe'**
  String get backupKeySaved;

  /// No description provided for @backupIncludeModel.
  ///
  /// In en, this message translates to:
  /// **'Include downloaded offline model (about 2.6 GB)'**
  String get backupIncludeModel;

  /// No description provided for @backupRecoveryKey.
  ///
  /// In en, this message translates to:
  /// **'Enter the recovery code'**
  String get backupRecoveryKey;

  /// No description provided for @toolsTitle.
  ///
  /// In en, this message translates to:
  /// **'Private vault'**
  String get toolsTitle;

  /// No description provided for @vaultDockLabel.
  ///
  /// In en, this message translates to:
  /// **'Vault'**
  String get vaultDockLabel;

  /// No description provided for @toolsPrivateHint.
  ///
  /// In en, this message translates to:
  /// **'Separate from notes, search and AI.'**
  String get toolsPrivateHint;

  /// No description provided for @vaultPasswords.
  ///
  /// In en, this message translates to:
  /// **'Passwords'**
  String get vaultPasswords;

  /// No description provided for @vaultPasswordsHint.
  ///
  /// In en, this message translates to:
  /// **'Accounts, passwords and Chrome CSV import.'**
  String get vaultPasswordsHint;

  /// No description provided for @vaultCards.
  ///
  /// In en, this message translates to:
  /// **'Bank cards'**
  String get vaultCards;

  /// No description provided for @vaultCardsHint.
  ///
  /// In en, this message translates to:
  /// **'Card details and IBAN, ready to copy.'**
  String get vaultCardsHint;

  /// No description provided for @vaultLocked.
  ///
  /// In en, this message translates to:
  /// **'Your vault is locked'**
  String get vaultLocked;

  /// No description provided for @vaultUnlockHint.
  ///
  /// In en, this message translates to:
  /// **'Use your device fingerprint or screen lock to open this private space.'**
  String get vaultUnlockHint;

  /// No description provided for @vaultUnlock.
  ///
  /// In en, this message translates to:
  /// **'Unlock vault'**
  String get vaultUnlock;

  /// No description provided for @vaultAuthReason.
  ///
  /// In en, this message translates to:
  /// **'Verify your identity to open the Nex vault'**
  String get vaultAuthReason;

  /// No description provided for @vaultUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Unlock was not completed. Set up a screen lock if needed, then try again.'**
  String get vaultUnavailable;

  /// No description provided for @vaultError.
  ///
  /// In en, this message translates to:
  /// **'Could not access the vault. Your stored data has not been reset.'**
  String get vaultError;

  /// No description provided for @vaultLock.
  ///
  /// In en, this message translates to:
  /// **'Lock vault'**
  String get vaultLock;

  /// No description provided for @vaultSearch.
  ///
  /// In en, this message translates to:
  /// **'Find in this vault'**
  String get vaultSearch;

  /// No description provided for @vaultEmpty.
  ///
  /// In en, this message translates to:
  /// **'Keep your first item here'**
  String get vaultEmpty;

  /// No description provided for @vaultEmptyHint.
  ///
  /// In en, this message translates to:
  /// **'Add an item to keep its details private and easy to copy.'**
  String get vaultEmptyHint;

  /// No description provided for @vaultAddPassword.
  ///
  /// In en, this message translates to:
  /// **'Add password'**
  String get vaultAddPassword;

  /// No description provided for @vaultAddCard.
  ///
  /// In en, this message translates to:
  /// **'Add bank card'**
  String get vaultAddCard;

  /// No description provided for @vaultFavorites.
  ///
  /// In en, this message translates to:
  /// **'Favorites'**
  String get vaultFavorites;

  /// No description provided for @vaultFavorite.
  ///
  /// In en, this message translates to:
  /// **'Favorite'**
  String get vaultFavorite;

  /// No description provided for @vaultNoResults.
  ///
  /// In en, this message translates to:
  /// **'No matching items'**
  String get vaultNoResults;

  /// No description provided for @vaultTitleField.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get vaultTitleField;

  /// No description provided for @vaultLogin.
  ///
  /// In en, this message translates to:
  /// **'Username or email'**
  String get vaultLogin;

  /// No description provided for @vaultPassword.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get vaultPassword;

  /// No description provided for @vaultWebsite.
  ///
  /// In en, this message translates to:
  /// **'Website'**
  String get vaultWebsite;

  /// No description provided for @vaultNotes.
  ///
  /// In en, this message translates to:
  /// **'Private notes'**
  String get vaultNotes;

  /// No description provided for @vaultBank.
  ///
  /// In en, this message translates to:
  /// **'Bank'**
  String get vaultBank;

  /// No description provided for @vaultHolder.
  ///
  /// In en, this message translates to:
  /// **'Cardholder'**
  String get vaultHolder;

  /// No description provided for @vaultNumber.
  ///
  /// In en, this message translates to:
  /// **'Card number'**
  String get vaultNumber;

  /// No description provided for @vaultExpiry.
  ///
  /// In en, this message translates to:
  /// **'Expiry as printed (MM/YY)'**
  String get vaultExpiry;

  /// No description provided for @vaultCvv2.
  ///
  /// In en, this message translates to:
  /// **'CVV2'**
  String get vaultCvv2;

  /// No description provided for @vaultInvalidCvv2.
  ///
  /// In en, this message translates to:
  /// **'CVV2 is 3 or 4 digits'**
  String get vaultInvalidCvv2;

  /// No description provided for @vaultIban.
  ///
  /// In en, this message translates to:
  /// **'IBAN'**
  String get vaultIban;

  /// No description provided for @vaultAccount.
  ///
  /// In en, this message translates to:
  /// **'Account number'**
  String get vaultAccount;

  /// No description provided for @vaultRequired.
  ///
  /// In en, this message translates to:
  /// **'This field is required'**
  String get vaultRequired;

  /// No description provided for @vaultInvalidCard.
  ///
  /// In en, this message translates to:
  /// **'A card number has 12 to 19 digits'**
  String get vaultInvalidCard;

  /// No description provided for @vaultInvalidIban.
  ///
  /// In en, this message translates to:
  /// **'Check the IBAN'**
  String get vaultInvalidIban;

  /// No description provided for @vaultInvalidExpiry.
  ///
  /// In en, this message translates to:
  /// **'Use a month from 01 to 12 and a 2- or 4-digit year'**
  String get vaultInvalidExpiry;

  /// No description provided for @vaultShow.
  ///
  /// In en, this message translates to:
  /// **'Reveal'**
  String get vaultShow;

  /// No description provided for @vaultHide.
  ///
  /// In en, this message translates to:
  /// **'Hide'**
  String get vaultHide;

  /// No description provided for @vaultCopied.
  ///
  /// In en, this message translates to:
  /// **'Copied'**
  String get vaultCopied;

  /// No description provided for @vaultCopyFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not copy. Try again.'**
  String get vaultCopyFailed;

  /// No description provided for @vaultGenerate.
  ///
  /// In en, this message translates to:
  /// **'Generate a new password'**
  String get vaultGenerate;

  /// No description provided for @vaultSymbols.
  ///
  /// In en, this message translates to:
  /// **'Include symbols'**
  String get vaultSymbols;

  /// No description provided for @vaultLength.
  ///
  /// In en, this message translates to:
  /// **'Length'**
  String get vaultLength;

  /// No description provided for @vaultEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit item'**
  String get vaultEdit;

  /// No description provided for @vaultSave.
  ///
  /// In en, this message translates to:
  /// **'Save securely'**
  String get vaultSave;

  /// No description provided for @vaultDiscard.
  ///
  /// In en, this message translates to:
  /// **'Discard draft'**
  String get vaultDiscard;

  /// No description provided for @vaultResume.
  ///
  /// In en, this message translates to:
  /// **'Continue unfinished edit'**
  String get vaultResume;

  /// No description provided for @vaultDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete item'**
  String get vaultDelete;

  /// No description provided for @vaultDeleteHint.
  ///
  /// In en, this message translates to:
  /// **'This removes the item from this vault.'**
  String get vaultDeleteHint;

  /// No description provided for @vaultDeleteConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete permanently'**
  String get vaultDeleteConfirm;

  /// No description provided for @vaultBackupHint.
  ///
  /// In en, this message translates to:
  /// **'For a transferable copy, select Include vault in Complete app backup and keep its recovery code separately.'**
  String get vaultBackupHint;

  /// Hint under the cards on the Private Vault screen for pinning private tool shortcuts to Nex Home.
  ///
  /// In en, this message translates to:
  /// **'Touch and hold a card to add a shortcut to the Nex home screen.'**
  String get vaultPinShortcutHint;

  /// No description provided for @vaultPrivacyHint.
  ///
  /// In en, this message translates to:
  /// **'Vaults are encrypted on this device. One unlock opens every private tool; they lock after 2 minutes without activity, even while you are in another app. Leaving the app always hides their contents.'**
  String get vaultPrivacyHint;

  /// No description provided for @vaultEditHint.
  ///
  /// In en, this message translates to:
  /// **'Unfinished edits are kept as an encrypted draft.'**
  String get vaultEditHint;

  /// No description provided for @backupIncludeVault.
  ///
  /// In en, this message translates to:
  /// **'Include private vault (requires device authentication)'**
  String get backupIncludeVault;

  /// No description provided for @vaultRestoreAuth.
  ///
  /// In en, this message translates to:
  /// **'Verify your identity before restoring this complete backup'**
  String get vaultRestoreAuth;

  /// No description provided for @assistantGeneralKnowledge.
  ///
  /// In en, this message translates to:
  /// **'From general knowledge, not your notes'**
  String get assistantGeneralKnowledge;

  /// No description provided for @assistantOpenSource.
  ///
  /// In en, this message translates to:
  /// **'Open this note'**
  String get assistantOpenSource;

  /// No description provided for @threads.
  ///
  /// In en, this message translates to:
  /// **'Threads'**
  String get threads;

  /// No description provided for @threadsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Notes about the same thing, gathered without moving them'**
  String get threadsSubtitle;

  /// No description provided for @threadsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No threads yet. When a new note clearly continues an earlier one, Nex offers to gather them — or add a note to a thread from its details.'**
  String get threadsEmpty;

  /// No description provided for @threadNew.
  ///
  /// In en, this message translates to:
  /// **'New thread'**
  String get threadNew;

  /// No description provided for @threadName.
  ///
  /// In en, this message translates to:
  /// **'Thread name'**
  String get threadName;

  /// No description provided for @threadRename.
  ///
  /// In en, this message translates to:
  /// **'Rename'**
  String get threadRename;

  /// No description provided for @threadDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete thread'**
  String get threadDelete;

  /// No description provided for @threadDeleteBody.
  ///
  /// In en, this message translates to:
  /// **'The thread goes; its notes stay exactly where they are.'**
  String get threadDeleteBody;

  /// No description provided for @threadRemoveNote.
  ///
  /// In en, this message translates to:
  /// **'Remove from thread'**
  String get threadRemoveNote;

  /// No description provided for @threadNoteCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 note} other{{count} notes}}'**
  String threadNoteCount(int count);

  /// No description provided for @threadEmpty.
  ///
  /// In en, this message translates to:
  /// **'No notes in this thread any more.'**
  String get threadEmpty;

  /// No description provided for @threadSuggestJoin.
  ///
  /// In en, this message translates to:
  /// **'Continues “{name}”?'**
  String threadSuggestJoin(String name);

  /// No description provided for @threadSuggestStart.
  ///
  /// In en, this message translates to:
  /// **'Start a thread “{name}”?'**
  String threadSuggestStart(String name);

  /// No description provided for @threadSuggestAdd.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get threadSuggestAdd;

  /// No description provided for @threadSuggestStartAction.
  ///
  /// In en, this message translates to:
  /// **'Start'**
  String get threadSuggestStartAction;

  /// No description provided for @threadAdded.
  ///
  /// In en, this message translates to:
  /// **'Added to “{name}”'**
  String threadAdded(String name);

  /// No description provided for @threadSuggestions.
  ///
  /// In en, this message translates to:
  /// **'Suggest threads after a capture'**
  String get threadSuggestions;

  /// No description provided for @threadSuggestionsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Only when a new note clearly continues an earlier one. Nothing is added without a tap.'**
  String get threadSuggestionsSubtitle;

  /// No description provided for @searchByMeaning.
  ///
  /// In en, this message translates to:
  /// **'Found by meaning'**
  String get searchByMeaning;

  /// The line under the Nex wordmark on the opening screen: the octopus mark, one mind with many arms, joining the pieces of a life.
  ///
  /// In en, this message translates to:
  /// **'One mind. A thousand connections.'**
  String get splashTagline;

  /// No description provided for @cameraClose.
  ///
  /// In en, this message translates to:
  /// **'Close camera'**
  String get cameraClose;

  /// No description provided for @cameraShutter.
  ///
  /// In en, this message translates to:
  /// **'Take photo'**
  String get cameraShutter;

  /// No description provided for @cameraOptions.
  ///
  /// In en, this message translates to:
  /// **'Camera options'**
  String get cameraOptions;

  /// No description provided for @cameraSwitch.
  ///
  /// In en, this message translates to:
  /// **'Switch camera'**
  String get cameraSwitch;

  /// No description provided for @cameraFlashOff.
  ///
  /// In en, this message translates to:
  /// **'Flash off'**
  String get cameraFlashOff;

  /// No description provided for @cameraFlashAuto.
  ///
  /// In en, this message translates to:
  /// **'Flash auto'**
  String get cameraFlashAuto;

  /// No description provided for @cameraFlashOn.
  ///
  /// In en, this message translates to:
  /// **'Flash on'**
  String get cameraFlashOn;

  /// No description provided for @cameraUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Nex can\'t open the camera. Allow camera access for Nex in Android settings, or use the phone\'s camera app.'**
  String get cameraUnavailable;

  /// No description provided for @cameraUseSystem.
  ///
  /// In en, this message translates to:
  /// **'Use the camera app'**
  String get cameraUseSystem;

  /// No description provided for @cameraStarting.
  ///
  /// In en, this message translates to:
  /// **'Turning the camera on…'**
  String get cameraStarting;

  /// Below the shutter in the camera panel; describes the press-and-hold gesture.
  ///
  /// In en, this message translates to:
  /// **'Hold the shutter to record a video'**
  String get cameraHoldForVideo;

  /// Camera options menu: starts recording without the hold gesture, for switch access.
  ///
  /// In en, this message translates to:
  /// **'Record a video'**
  String get cameraRecordVideo;

  /// Camera options menu: picks an existing photo or video from the phone instead of taking a new one.
  ///
  /// In en, this message translates to:
  /// **'Photos and videos'**
  String get cameraGallery;

  /// Tooltip on the shutter and the stop button while a video is being recorded.
  ///
  /// In en, this message translates to:
  /// **'Stop recording'**
  String get cameraStopRecording;

  /// Screen reader announcement while a video records; elapsed is mm:ss.
  ///
  /// In en, this message translates to:
  /// **'Recording, {elapsed}'**
  String cameraRecordingElapsed(Object elapsed);

  /// Shown in the camera panel when the microphone was refused but video still records.
  ///
  /// In en, this message translates to:
  /// **'Recording without sound — the microphone is off'**
  String get cameraSilentVideo;

  /// Shown when the shutter was held too briefly for a video; the clip was discarded.
  ///
  /// In en, this message translates to:
  /// **'Hold a little longer to record'**
  String get cameraVideoTooShort;

  /// Shown when a recording came out larger than the attachment limit; the clip was discarded.
  ///
  /// In en, this message translates to:
  /// **'That clip is too large to keep'**
  String get cameraVideoTooLarge;

  /// No description provided for @disclosuresTitle.
  ///
  /// In en, this message translates to:
  /// **'What left this device'**
  String get disclosuresTitle;

  /// No description provided for @disclosuresRow.
  ///
  /// In en, this message translates to:
  /// **'Every request Nex made to an AI provider'**
  String get disclosuresRow;

  /// No description provided for @disclosuresIntro.
  ///
  /// In en, this message translates to:
  /// **'Each time Nex sent something to an AI provider: which one, what for, what kind of content and from which notes. This record stays on this phone, is never uploaded and is not part of any backup. An offline model sends nothing and never appears here.'**
  String get disclosuresIntro;

  /// No description provided for @disclosuresEmpty.
  ///
  /// In en, this message translates to:
  /// **'Nothing has left this device.'**
  String get disclosuresEmpty;

  /// No description provided for @disclosuresClear.
  ///
  /// In en, this message translates to:
  /// **'Clear record'**
  String get disclosuresClear;

  /// No description provided for @disclosuresClearBody.
  ///
  /// In en, this message translates to:
  /// **'Delete this record of what was sent? What was already sent is not affected.'**
  String get disclosuresClearBody;

  /// No description provided for @disclosuresFromNotes.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{From 1 note} other{From {count} notes}}'**
  String disclosuresFromNotes(int count);

  /// No description provided for @disclosuresNotesGone.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 note has since been deleted.} other{{count} notes have since been deleted.}}'**
  String disclosuresNotesGone(int count);

  /// No description provided for @disclosureChat.
  ///
  /// In en, this message translates to:
  /// **'Assistant question'**
  String get disclosureChat;

  /// No description provided for @disclosureTags.
  ///
  /// In en, this message translates to:
  /// **'Tag suggestions'**
  String get disclosureTags;

  /// No description provided for @disclosureSummary.
  ///
  /// In en, this message translates to:
  /// **'Note summary'**
  String get disclosureSummary;

  /// No description provided for @disclosureDailySummary.
  ///
  /// In en, this message translates to:
  /// **'Recap'**
  String get disclosureDailySummary;

  /// No description provided for @disclosureGreeting.
  ///
  /// In en, this message translates to:
  /// **'Greeting'**
  String get disclosureGreeting;

  /// No description provided for @disclosureTranslation.
  ///
  /// In en, this message translates to:
  /// **'Translation'**
  String get disclosureTranslation;

  /// No description provided for @disclosureRewrite.
  ///
  /// In en, this message translates to:
  /// **'Rewrite'**
  String get disclosureRewrite;

  /// No description provided for @disclosureTranscription.
  ///
  /// In en, this message translates to:
  /// **'Voice transcription'**
  String get disclosureTranscription;

  /// No description provided for @disclosurePhotoText.
  ///
  /// In en, this message translates to:
  /// **'Text in a photo'**
  String get disclosurePhotoText;

  /// No description provided for @disclosureSearchIndex.
  ///
  /// In en, this message translates to:
  /// **'Search by meaning'**
  String get disclosureSearchIndex;

  /// No description provided for @disclosureConnectionTest.
  ///
  /// In en, this message translates to:
  /// **'Connection test'**
  String get disclosureConnectionTest;

  /// No description provided for @disclosureOther.
  ///
  /// In en, this message translates to:
  /// **'Other request'**
  String get disclosureOther;

  /// No description provided for @disclosureText.
  ///
  /// In en, this message translates to:
  /// **'text'**
  String get disclosureText;

  /// No description provided for @disclosureFileText.
  ///
  /// In en, this message translates to:
  /// **'file'**
  String get disclosureFileText;

  /// No description provided for @disclosureImage.
  ///
  /// In en, this message translates to:
  /// **'image'**
  String get disclosureImage;

  /// No description provided for @disclosureAudio.
  ///
  /// In en, this message translates to:
  /// **'audio'**
  String get disclosureAudio;

  /// No description provided for @backupFolderTitle.
  ///
  /// In en, this message translates to:
  /// **'Automatic copy to a folder'**
  String get backupFolderTitle;

  /// No description provided for @backupFolderExplained.
  ///
  /// In en, this message translates to:
  /// **'Once a day while Nex is open, an encrypted complete backup — notes, media, settings and service keys, never the private vault — goes into a folder you choose: on this phone, or one that Google Drive, Nextcloud or Syncthing offers in the picker. The newest three are kept. Everything in it is locked with your recovery code.'**
  String get backupFolderExplained;

  /// No description provided for @backupFolderChoose.
  ///
  /// In en, this message translates to:
  /// **'Choose folder'**
  String get backupFolderChoose;

  /// No description provided for @backupFolderKeyHint.
  ///
  /// In en, this message translates to:
  /// **'Every automatic copy is encrypted with this recovery code. Keep it somewhere other than this phone: without it a copy cannot be restored.'**
  String get backupFolderKeyHint;

  /// No description provided for @backupFolderStatus.
  ///
  /// In en, this message translates to:
  /// **'{folder} · last copy {when}'**
  String backupFolderStatus(String folder, String when);

  /// No description provided for @backupFolderNever.
  ///
  /// In en, this message translates to:
  /// **'{folder} · no copy yet'**
  String backupFolderNever(String folder);

  /// No description provided for @backupFolderFailed.
  ///
  /// In en, this message translates to:
  /// **'The last copy did not reach the folder. Check that it is still available, or choose it again.'**
  String get backupFolderFailed;

  /// No description provided for @backupFolderCopyNow.
  ///
  /// In en, this message translates to:
  /// **'Copy now'**
  String get backupFolderCopyNow;

  /// No description provided for @backupFolderShowKey.
  ///
  /// In en, this message translates to:
  /// **'Recovery code'**
  String get backupFolderShowKey;

  /// No description provided for @backupFolderStop.
  ///
  /// In en, this message translates to:
  /// **'Stop copying'**
  String get backupFolderStop;

  /// No description provided for @backupFolderStopBody.
  ///
  /// In en, this message translates to:
  /// **'Stop the automatic copies? The copies already in the folder stay there.'**
  String get backupFolderStopBody;

  /// No description provided for @backupFolderCopied.
  ///
  /// In en, this message translates to:
  /// **'Copied to the folder'**
  String get backupFolderCopied;

  /// No description provided for @backupFolderCopyFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not copy to the folder'**
  String get backupFolderCopyFailed;

  /// No description provided for @metricsTitle.
  ///
  /// In en, this message translates to:
  /// **'Speed and reliability'**
  String get metricsTitle;

  /// No description provided for @metricsRowOn.
  ///
  /// In en, this message translates to:
  /// **'Measuring on this device'**
  String get metricsRowOn;

  /// No description provided for @metricsRowOff.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get metricsRowOff;

  /// No description provided for @metricsSwitch.
  ///
  /// In en, this message translates to:
  /// **'Measure on this device'**
  String get metricsSwitch;

  /// No description provided for @metricsIntro.
  ///
  /// In en, this message translates to:
  /// **'Nex can time how fast it opens, how long a capture takes from opening to saved, and how long a search takes to find the note you open. The numbers stay on this phone: they are never sent, never backed up, and never include your notes or what you searched for. Turning this off deletes them.'**
  String get metricsIntro;

  /// No description provided for @metricsEmpty.
  ///
  /// In en, this message translates to:
  /// **'Nothing measured yet. Use Nex as usual and come back later.'**
  String get metricsEmpty;

  /// No description provided for @metricsLaunch.
  ///
  /// In en, this message translates to:
  /// **'Opening, to your library'**
  String get metricsLaunch;

  /// No description provided for @metricsTimeline.
  ///
  /// In en, this message translates to:
  /// **'Opening, to your notes on screen'**
  String get metricsTimeline;

  /// No description provided for @metricsTimelineHint.
  ///
  /// In en, this message translates to:
  /// **'Includes the opening animation, which plays only the first time a new version opens'**
  String get metricsTimelineHint;

  /// No description provided for @metricsCapture.
  ///
  /// In en, this message translates to:
  /// **'Capture, from opening to saved'**
  String get metricsCapture;

  /// No description provided for @metricsSearch.
  ///
  /// In en, this message translates to:
  /// **'Search, to opening a note'**
  String get metricsSearch;

  /// No description provided for @metricsValue.
  ///
  /// In en, this message translates to:
  /// **'Usually {median} · slowest {slow}'**
  String metricsValue(String median, String slow);

  /// No description provided for @metricsCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 time} other{{count} times}}'**
  String metricsCount(int count);

  /// No description provided for @metricsNoData.
  ///
  /// In en, this message translates to:
  /// **'Not measured yet'**
  String get metricsNoData;

  /// No description provided for @metricsSessions.
  ///
  /// In en, this message translates to:
  /// **'Captures without an error'**
  String get metricsSessions;

  /// No description provided for @metricsSessionsValue.
  ///
  /// In en, this message translates to:
  /// **'{clean} of {total} sessions with a capture'**
  String metricsSessionsValue(String clean, String total);

  /// No description provided for @metricsMs.
  ///
  /// In en, this message translates to:
  /// **'{value} ms'**
  String metricsMs(String value);

  /// No description provided for @metricsSeconds.
  ///
  /// In en, this message translates to:
  /// **'{value} s'**
  String metricsSeconds(String value);

  /// No description provided for @metricsFootnote.
  ///
  /// In en, this message translates to:
  /// **'Timed from Nex\'s own code starting, on cold starts only. \"Slowest\" is the slowest one in ten.'**
  String get metricsFootnote;

  /// No description provided for @feedbackAttachMetrics.
  ///
  /// In en, this message translates to:
  /// **'Attach my speed measurements'**
  String get feedbackAttachMetrics;

  /// No description provided for @feedbackAttachMetricsHint.
  ///
  /// In en, this message translates to:
  /// **'Timings and counts only — nothing from your notes. Shown below before sending.'**
  String get feedbackAttachMetricsHint;

  /// No description provided for @backupFolderFailedCode.
  ///
  /// In en, this message translates to:
  /// **'The recovery code for this folder is missing. Choose the folder again to make a new one.'**
  String get backupFolderFailedCode;

  /// No description provided for @backupFolderFailedAccess.
  ///
  /// In en, this message translates to:
  /// **'Nex no longer has access to this folder. Choose it again.'**
  String get backupFolderFailedAccess;

  /// No description provided for @backupFolderFailedBackup.
  ///
  /// In en, this message translates to:
  /// **'The backup could not be made ({detail}).'**
  String backupFolderFailedBackup(String detail);

  /// No description provided for @backupFolderFailedWrite.
  ///
  /// In en, this message translates to:
  /// **'The folder\'s app did not accept the file ({detail}). Try again, or choose a folder on this phone.'**
  String backupFolderFailedWrite(String detail);

  /// No description provided for @cardDensity.
  ///
  /// In en, this message translates to:
  /// **'Card size'**
  String get cardDensity;

  /// No description provided for @timelineView.
  ///
  /// In en, this message translates to:
  /// **'View'**
  String get timelineView;

  /// No description provided for @timelineViewList.
  ///
  /// In en, this message translates to:
  /// **'List'**
  String get timelineViewList;

  /// No description provided for @timelineViewGrid.
  ///
  /// In en, this message translates to:
  /// **'Grid'**
  String get timelineViewGrid;

  /// No description provided for @cardDensityCompact.
  ///
  /// In en, this message translates to:
  /// **'Compact'**
  String get cardDensityCompact;

  /// No description provided for @cardDensityStandard.
  ///
  /// In en, this message translates to:
  /// **'Standard'**
  String get cardDensityStandard;

  /// No description provided for @cardDensityReadable.
  ///
  /// In en, this message translates to:
  /// **'Easier to read'**
  String get cardDensityReadable;

  /// No description provided for @selectNotes.
  ///
  /// In en, this message translates to:
  /// **'Select'**
  String get selectNotes;

  /// No description provided for @selectionCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 selected} other{{count} selected}}'**
  String selectionCount(int count);

  /// No description provided for @selectionClose.
  ///
  /// In en, this message translates to:
  /// **'Stop selecting'**
  String get selectionClose;

  /// No description provided for @selectionCopied.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Copied 1 note} other{Copied {count} notes}}'**
  String selectionCopied(int count);

  /// No description provided for @selectionTagged.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Tagged 1 note} other{Tagged {count} notes}}'**
  String selectionTagged(int count);

  /// No description provided for @selectionPinned.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Pinned 1 note} other{Pinned {count} notes}}'**
  String selectionPinned(int count);

  /// No description provided for @selectionUnpinned.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Unpinned 1 note} other{Unpinned {count} notes}}'**
  String selectionUnpinned(int count);

  /// No description provided for @recoveryCodeCopy.
  ///
  /// In en, this message translates to:
  /// **'Copy the recovery code'**
  String get recoveryCodeCopy;

  /// The name of the whole-app palette setting, on the assistant's confirmation card.
  ///
  /// In en, this message translates to:
  /// **'Colour palette'**
  String get assistantSettingPalette;

  /// A switch turned on, on the assistant's confirmation card.
  ///
  /// In en, this message translates to:
  /// **'On'**
  String get assistantValueOn;

  /// A switch turned off, on the assistant's confirmation card.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get assistantValueOff;

  /// Warning on the assistant's confirmation card when a one-off reminder's time is already in the past.
  ///
  /// In en, this message translates to:
  /// **'this time has passed, so it will not ring'**
  String get assistantReminderPast;

  /// Shown after the user confirmed a one-off reminder whose time had already passed.
  ///
  /// In en, this message translates to:
  /// **'That time has already passed, so no reminder was set. Ask again with a time still ahead.'**
  String get assistantReminderPastFailed;

  /// After the first few note names on the assistant's confirmation card.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{and 1 more} other{and {count} more}}'**
  String assistantMoreNotes(int count);

  /// Confirmation for a search the assistant wants to run that the user did not ask for in words.
  ///
  /// In en, this message translates to:
  /// **'Search your notes for this?'**
  String get assistantConfirmSearch;

  /// No description provided for @assistantConfirmDeleted.
  ///
  /// In en, this message translates to:
  /// **'Read up to 30 recently deleted notes for this answer?'**
  String get assistantConfirmDeleted;

  /// No description provided for @assistantConfirmCommitments.
  ///
  /// In en, this message translates to:
  /// **'Read your recurring items for this answer?'**
  String get assistantConfirmCommitments;

  /// No description provided for @settingsLanguageAndCalendar.
  ///
  /// In en, this message translates to:
  /// **'Language and calendar'**
  String get settingsLanguageAndCalendar;

  /// No description provided for @settingsGesturesAndMenus.
  ///
  /// In en, this message translates to:
  /// **'Gestures and menus'**
  String get settingsGesturesAndMenus;

  /// No description provided for @settingsSecurityAndPrivacy.
  ///
  /// In en, this message translates to:
  /// **'Security and privacy'**
  String get settingsSecurityAndPrivacy;

  /// No description provided for @settingsRemindersAndNotifications.
  ///
  /// In en, this message translates to:
  /// **'Reminders and notifications'**
  String get settingsRemindersAndNotifications;

  /// No description provided for @vaultMessagesEmpty.
  ///
  /// In en, this message translates to:
  /// **'Only you can see these. Write yourself a note, or tap + to keep a voice message, a photo or a file.'**
  String get vaultMessagesEmpty;

  /// No description provided for @vaultMessageHint.
  ///
  /// In en, this message translates to:
  /// **'Write a private message'**
  String get vaultMessageHint;

  /// No description provided for @vaultShareLeaves.
  ///
  /// In en, this message translates to:
  /// **'A copy leaves the vault for the app you choose'**
  String get vaultShareLeaves;

  /// No description provided for @vaultOpenPhoto.
  ///
  /// In en, this message translates to:
  /// **'Open photo'**
  String get vaultOpenPhoto;

  /// No description provided for @vaultAttach.
  ///
  /// In en, this message translates to:
  /// **'Attach'**
  String get vaultAttach;

  /// No description provided for @vaultAttachVoice.
  ///
  /// In en, this message translates to:
  /// **'Voice message'**
  String get vaultAttachVoice;

  /// No description provided for @vaultAttachCamera.
  ///
  /// In en, this message translates to:
  /// **'Take a photo'**
  String get vaultAttachCamera;

  /// No description provided for @vaultAttachPhoto.
  ///
  /// In en, this message translates to:
  /// **'Photo from the gallery'**
  String get vaultAttachPhoto;

  /// No description provided for @vaultAttachFile.
  ///
  /// In en, this message translates to:
  /// **'File'**
  String get vaultAttachFile;

  /// No description provided for @vaultAttachTooLarge.
  ///
  /// In en, this message translates to:
  /// **'That is larger than 25 MB, too large to keep in private messages.'**
  String get vaultAttachTooLarge;

  /// No description provided for @vaultAttachUnreadable.
  ///
  /// In en, this message translates to:
  /// **'This attachment could not be opened on this phone.'**
  String get vaultAttachUnreadable;

  /// No description provided for @vaultAttachPlay.
  ///
  /// In en, this message translates to:
  /// **'Play'**
  String get vaultAttachPlay;

  /// No description provided for @vaultAttachPause.
  ///
  /// In en, this message translates to:
  /// **'Pause'**
  String get vaultAttachPause;

  /// No description provided for @assistantVoiceReview.
  ///
  /// In en, this message translates to:
  /// **'Check what I said before sending'**
  String get assistantVoiceReview;

  /// No description provided for @assistantVoiceReviewSubtitle.
  ///
  /// In en, this message translates to:
  /// **'A spoken request is put in the box to edit instead of being sent straight away.'**
  String get assistantVoiceReviewSubtitle;

  /// No description provided for @editPhotoBeforeCapture.
  ///
  /// In en, this message translates to:
  /// **'Edit photos before capture'**
  String get editPhotoBeforeCapture;

  /// No description provided for @editPhotoBeforeCaptureSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Open the preview and editing tools after taking or choosing a photo. Off saves it straight away.'**
  String get editPhotoBeforeCaptureSubtitle;

  /// Pause (breathing break) module
  ///
  /// In en, this message translates to:
  /// **'Breathing break'**
  String get pauseTitle;

  /// Pause (breathing break) module
  ///
  /// In en, this message translates to:
  /// **'A minute or two of guided breathing'**
  String get pauseTagline;

  /// Pause (breathing break) module
  ///
  /// In en, this message translates to:
  /// **'Calm, Focus and Relax'**
  String get pausePointModes;

  /// Pause (breathing break) module
  ///
  /// In en, this message translates to:
  /// **'Motion that follows each breath'**
  String get pausePointMotion;

  /// Pause (breathing break) module
  ///
  /// In en, this message translates to:
  /// **'Sound made on the phone, nothing downloaded'**
  String get pausePointSound;

  /// Pause (breathing break) module
  ///
  /// In en, this message translates to:
  /// **'Taps you can follow with your eyes closed'**
  String get pausePointHaptics;

  /// Pause (breathing break) module
  ///
  /// In en, this message translates to:
  /// **'Calm'**
  String get pauseModeCalm;

  /// Pause (breathing break) module
  ///
  /// In en, this message translates to:
  /// **'Focus'**
  String get pauseModeFocus;

  /// Pause (breathing break) module
  ///
  /// In en, this message translates to:
  /// **'Relax'**
  String get pauseModeRelax;

  /// Pause (breathing break) module
  ///
  /// In en, this message translates to:
  /// **'For calm'**
  String get pauseForCalm;

  /// Pause (breathing break) module
  ///
  /// In en, this message translates to:
  /// **'For focus'**
  String get pauseForFocus;

  /// Pause (breathing break) module
  ///
  /// In en, this message translates to:
  /// **'For relax'**
  String get pauseForRelax;

  /// Pause (breathing break) module
  ///
  /// In en, this message translates to:
  /// **'Calm your mind. Find balance.'**
  String get pauseAboutCalm;

  /// Pause (breathing break) module
  ///
  /// In en, this message translates to:
  /// **'Ease stress. Sharpen focus.'**
  String get pauseAboutFocus;

  /// Pause (breathing break) module
  ///
  /// In en, this message translates to:
  /// **'Wind down. Sleep better.'**
  String get pauseAboutRelax;

  /// Pause (breathing break) module
  ///
  /// In en, this message translates to:
  /// **'{rhythm} s · {breaths} breaths · {length}'**
  String pauseRhythm(String rhythm, String breaths, String length);

  /// Pause (breathing break) module
  ///
  /// In en, this message translates to:
  /// **'Start'**
  String get pauseStart;

  /// Pause (breathing break) module: the short session length
  ///
  /// In en, this message translates to:
  /// **'Short'**
  String get pauseLengthShort;

  /// Pause (breathing break) module: the standard session length
  ///
  /// In en, this message translates to:
  /// **'Standard'**
  String get pauseLengthStandard;

  /// Pause (breathing break) module: the long session length
  ///
  /// In en, this message translates to:
  /// **'Long'**
  String get pauseLengthLong;

  /// Pause (breathing break) module: what tapping the session card does
  ///
  /// In en, this message translates to:
  /// **'Double-tap to pause or carry on'**
  String get pauseCardAction;

  /// Pause (breathing break) module
  ///
  /// In en, this message translates to:
  /// **'Sound'**
  String get pauseSound;

  /// Pause (breathing break) module
  ///
  /// In en, this message translates to:
  /// **'A soft chord and chimes that follow the breath'**
  String get pauseSoundAbout;

  /// Pause (breathing break) module
  ///
  /// In en, this message translates to:
  /// **'Vibration'**
  String get pauseHaptics;

  /// Pause (breathing break) module
  ///
  /// In en, this message translates to:
  /// **'Taps that quicken as you breathe in and slow as you breathe out'**
  String get pauseHapticsAbout;

  /// Pause (breathing break) module
  ///
  /// In en, this message translates to:
  /// **'Inhale'**
  String get pauseInhale;

  /// Pause (breathing break) module
  ///
  /// In en, this message translates to:
  /// **'Exhale'**
  String get pauseExhale;

  /// Pause (breathing break) module
  ///
  /// In en, this message translates to:
  /// **'Hold'**
  String get pauseHold;

  /// Pause (breathing break) module
  ///
  /// In en, this message translates to:
  /// **'Paused'**
  String get pausePaused;

  /// Pause (breathing break) module
  ///
  /// In en, this message translates to:
  /// **'Tap to carry on'**
  String get pauseTapToResume;

  /// Pause (breathing break) module
  ///
  /// In en, this message translates to:
  /// **'Well done'**
  String get pauseDoneTitle;

  /// Pause (breathing break) module
  ///
  /// In en, this message translates to:
  /// **'{breaths} breaths · {length}'**
  String pauseDoneBody(String breaths, String length);

  /// Pause (breathing break) module
  ///
  /// In en, this message translates to:
  /// **'Again'**
  String get pauseAgain;

  /// Pause (breathing break) module
  ///
  /// In en, this message translates to:
  /// **'{count} breaths left'**
  String pauseBreathsLeft(String count);

  /// Pause (breathing break) module
  ///
  /// In en, this message translates to:
  /// **'Sound on'**
  String get pauseSoundOn;

  /// Pause (breathing break) module
  ///
  /// In en, this message translates to:
  /// **'Sound off'**
  String get pauseSoundOff;

  /// Pause (breathing break) module
  ///
  /// In en, this message translates to:
  /// **'Vibration on'**
  String get pauseHapticsOn;

  /// Pause (breathing break) module
  ///
  /// In en, this message translates to:
  /// **'Vibration off'**
  String get pauseHapticsOff;

  /// Pause (breathing break) module
  ///
  /// In en, this message translates to:
  /// **'End the session'**
  String get pauseEnd;

  /// No description provided for @planPauseAbout.
  ///
  /// In en, this message translates to:
  /// **'A brief breathing break with calm, focus and relax modes. Gentle motion follows each breath, with optional vibration and offline use.'**
  String get planPauseAbout;

  /// No description provided for @aiDescribeImage.
  ///
  /// In en, this message translates to:
  /// **'Describe & read image'**
  String get aiDescribeImage;

  /// No description provided for @aiTranscribeAudio.
  ///
  /// In en, this message translates to:
  /// **'Transcribe audio'**
  String get aiTranscribeAudio;

  /// No description provided for @aiImageResult.
  ///
  /// In en, this message translates to:
  /// **'Image description & text'**
  String get aiImageResult;

  /// No description provided for @aiAddToCaption.
  ///
  /// In en, this message translates to:
  /// **'Add to caption'**
  String get aiAddToCaption;

  /// No description provided for @aiAppendCaptionTitle.
  ///
  /// In en, this message translates to:
  /// **'This item already has a caption'**
  String get aiAppendCaptionTitle;

  /// No description provided for @aiAppendCaptionBody.
  ///
  /// In en, this message translates to:
  /// **'Keep the existing caption and append this result, or replace the caption completely.'**
  String get aiAppendCaptionBody;

  /// No description provided for @aiAppendCaption.
  ///
  /// In en, this message translates to:
  /// **'Append text'**
  String get aiAppendCaption;

  /// No description provided for @aiCaptionAdded.
  ///
  /// In en, this message translates to:
  /// **'Added to caption'**
  String get aiCaptionAdded;

  /// No description provided for @aiCaptionFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not add this text to the caption.'**
  String get aiCaptionFailed;

  /// No description provided for @aiReplaceCaption.
  ///
  /// In en, this message translates to:
  /// **'Replace caption'**
  String get aiReplaceCaption;

  /// No description provided for @aiCaptionReplaced.
  ///
  /// In en, this message translates to:
  /// **'Caption replaced'**
  String get aiCaptionReplaced;

  /// No description provided for @aiCaptionChanged.
  ///
  /// In en, this message translates to:
  /// **'The caption changed while this dialog was open. Nothing was replaced. Try again.'**
  String get aiCaptionChanged;

  /// No description provided for @aiProcessing.
  ///
  /// In en, this message translates to:
  /// **'Working…'**
  String get aiProcessing;

  /// No description provided for @aiNoResult.
  ///
  /// In en, this message translates to:
  /// **'Choose an action to see its result here.'**
  String get aiNoResult;

  /// No description provided for @aiTagsAction.
  ///
  /// In en, this message translates to:
  /// **'Suggest tags'**
  String get aiTagsAction;

  /// No description provided for @relatedNotesPaused.
  ///
  /// In en, this message translates to:
  /// **'Temporarily paused'**
  String get relatedNotesPaused;

  /// No description provided for @aiResultExpand.
  ///
  /// In en, this message translates to:
  /// **'Show full result'**
  String get aiResultExpand;

  /// No description provided for @aiResultCollapse.
  ///
  /// In en, this message translates to:
  /// **'Collapse result'**
  String get aiResultCollapse;

  /// No description provided for @aiRunAgain.
  ///
  /// In en, this message translates to:
  /// **'Run again'**
  String get aiRunAgain;

  /// No description provided for @aiShowResults.
  ///
  /// In en, this message translates to:
  /// **'Show results'**
  String get aiShowResults;

  /// No description provided for @aiExtractedText.
  ///
  /// In en, this message translates to:
  /// **'Extracted text'**
  String get aiExtractedText;

  /// No description provided for @chatThinking.
  ///
  /// In en, this message translates to:
  /// **'Thinking it through…'**
  String get chatThinking;

  /// No description provided for @planPersianCalendarTitle.
  ///
  /// In en, this message translates to:
  /// **'Persian calendar & prayer times'**
  String get planPersianCalendarTitle;

  /// No description provided for @planPersianCalendarAbout.
  ///
  /// In en, this message translates to:
  /// **'A Solar Hijri calendar with occasions and date conversion. Prayer times for your chosen city, with optional adhan alerts and a separate setting for each prayer.'**
  String get planPersianCalendarAbout;

  /// No description provided for @aiProviderSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not save the provider. Please try again.'**
  String get aiProviderSaveFailed;

  /// No description provided for @planSecurityToolsTitle.
  ///
  /// In en, this message translates to:
  /// **'Security toolbox'**
  String get planSecurityToolsTitle;

  /// No description provided for @planSecurityToolsAbout.
  ///
  /// In en, this message translates to:
  /// **'Text encryption and decryption (AES-256-GCM), hashes, encoding and decoding, random passwords and passphrases, with encrypted local secret storage.'**
  String get planSecurityToolsAbout;

  /// No description provided for @aiResultImageTab.
  ///
  /// In en, this message translates to:
  /// **'Image'**
  String get aiResultImageTab;

  /// No description provided for @aiResultTextTab.
  ///
  /// In en, this message translates to:
  /// **'Text'**
  String get aiResultTextTab;

  /// No description provided for @aiModelsCapabilities.
  ///
  /// In en, this message translates to:
  /// **'Speech and search models'**
  String get aiModelsCapabilities;

  /// No description provided for @aiAdvancedHelp.
  ///
  /// In en, this message translates to:
  /// **'Only if your account uses other models for these. Left empty, the defaults shown are used; the next test checks whatever is here.'**
  String get aiAdvancedHelp;

  /// No description provided for @aiSpeechModel.
  ///
  /// In en, this message translates to:
  /// **'Transcription model'**
  String get aiSpeechModel;

  /// No description provided for @aiEmbeddingModel.
  ///
  /// In en, this message translates to:
  /// **'Embedding model'**
  String get aiEmbeddingModel;

  /// No description provided for @aiSpeechEndpoint.
  ///
  /// In en, this message translates to:
  /// **'Transcription endpoint (optional)'**
  String get aiSpeechEndpoint;

  /// No description provided for @aiEmbeddingEndpoint.
  ///
  /// In en, this message translates to:
  /// **'Embedding endpoint (optional)'**
  String get aiEmbeddingEndpoint;

  /// No description provided for @aiIncompleteReply.
  ///
  /// In en, this message translates to:
  /// **'A complete answer could not be obtained. Your original text is kept. Try a shorter text or a model with a larger limit.'**
  String get aiIncompleteReply;

  /// No description provided for @chatStop.
  ///
  /// In en, this message translates to:
  /// **'Stop response'**
  String get chatStop;

  /// No description provided for @chatStopped.
  ///
  /// In en, this message translates to:
  /// **'Response stopped. Your question is saved; you can try again.'**
  String get chatStopped;

  /// No description provided for @chatContextLimit.
  ///
  /// In en, this message translates to:
  /// **'This question is too long for one request. Shorten it or start a new conversation.'**
  String get chatContextLimit;

  /// No description provided for @searchMore.
  ///
  /// In en, this message translates to:
  /// **'Load more results'**
  String get searchMore;

  /// No description provided for @playVideo.
  ///
  /// In en, this message translates to:
  /// **'Play video'**
  String get playVideo;

  /// No description provided for @pauseVideo.
  ///
  /// In en, this message translates to:
  /// **'Pause video'**
  String get pauseVideo;

  /// No description provided for @muteVideo.
  ///
  /// In en, this message translates to:
  /// **'Mute video'**
  String get muteVideo;

  /// No description provided for @unmuteVideo.
  ///
  /// In en, this message translates to:
  /// **'Unmute video'**
  String get unmuteVideo;

  /// No description provided for @openInOtherApp.
  ///
  /// In en, this message translates to:
  /// **'Open in another app'**
  String get openInOtherApp;

  /// No description provided for @openOnYouTube.
  ///
  /// In en, this message translates to:
  /// **'Open in YouTube'**
  String get openOnYouTube;

  /// No description provided for @youtubePlaybackUnavailable.
  ///
  /// In en, this message translates to:
  /// **'This video could not be played here. Try opening it in YouTube.'**
  String get youtubePlaybackUnavailable;

  /// No description provided for @inlineMediaUnavailable.
  ///
  /// In en, this message translates to:
  /// **'This file cannot be shown here. Try opening it in another app.'**
  String get inlineMediaUnavailable;

  /// No description provided for @previousPdfPage.
  ///
  /// In en, this message translates to:
  /// **'Previous page'**
  String get previousPdfPage;

  /// No description provided for @nextPdfPage.
  ///
  /// In en, this message translates to:
  /// **'Next page'**
  String get nextPdfPage;

  /// No description provided for @zoomIn.
  ///
  /// In en, this message translates to:
  /// **'Zoom in'**
  String get zoomIn;

  /// No description provided for @resetZoom.
  ///
  /// In en, this message translates to:
  /// **'Reset zoom'**
  String get resetZoom;

  /// The page counter over a PDF page, e.g. 3 / 12.
  ///
  /// In en, this message translates to:
  /// **'{page} / {total}'**
  String pdfPageShort(String page, String total);

  /// Title of the sheet that jumps to a PDF page, and the hint on the page counter.
  ///
  /// In en, this message translates to:
  /// **'Go to page'**
  String get pdfGoToPage;

  /// No description provided for @pdfPageCount.
  ///
  /// In en, this message translates to:
  /// **'Page {page} of {total}'**
  String pdfPageCount(String page, String total);

  /// No description provided for @aiProviderNoneLabel.
  ///
  /// In en, this message translates to:
  /// **'On-device only'**
  String get aiProviderNoneLabel;

  /// No description provided for @aiProviderCustomLabel.
  ///
  /// In en, this message translates to:
  /// **'Custom (OpenAI-compatible)'**
  String get aiProviderCustomLabel;

  /// No description provided for @aiModelDefault.
  ///
  /// In en, this message translates to:
  /// **'Left empty, {model} is used.'**
  String aiModelDefault(String model);

  /// No description provided for @aiModelBrowse.
  ///
  /// In en, this message translates to:
  /// **'Choose from the provider\'s list'**
  String get aiModelBrowse;

  /// No description provided for @aiModelBrowseTitle.
  ///
  /// In en, this message translates to:
  /// **'Models at {provider}'**
  String aiModelBrowseTitle(String provider);

  /// No description provided for @aiModelBrowseSearch.
  ///
  /// In en, this message translates to:
  /// **'Search models'**
  String get aiModelBrowseSearch;

  /// No description provided for @aiModelBrowseEmpty.
  ///
  /// In en, this message translates to:
  /// **'No model matches.'**
  String get aiModelBrowseEmpty;

  /// No description provided for @aiModelBrowseNeedsKey.
  ///
  /// In en, this message translates to:
  /// **'Enter the API key first.'**
  String get aiModelBrowseNeedsKey;

  /// No description provided for @aiModelBrowseFailed.
  ///
  /// In en, this message translates to:
  /// **'The list could not be loaded.'**
  String get aiModelBrowseFailed;

  /// No description provided for @aiModelBrowseDefault.
  ///
  /// In en, this message translates to:
  /// **'used when the field is empty'**
  String get aiModelBrowseDefault;

  /// No description provided for @aiCanDoTitle.
  ///
  /// In en, this message translates to:
  /// **'What this model can do'**
  String get aiCanDoTitle;

  /// No description provided for @aiCanDoChecking.
  ///
  /// In en, this message translates to:
  /// **'Checking with a few small test requests…'**
  String get aiCanDoChecking;

  /// No description provided for @aiCanDoCheckedAt.
  ///
  /// In en, this message translates to:
  /// **'Checked {date}'**
  String aiCanDoCheckedAt(String date);

  /// No description provided for @aiCanDoUnchecked.
  ///
  /// In en, this message translates to:
  /// **'Not checked yet. Test connection also finds out what the model can do.'**
  String get aiCanDoUnchecked;

  /// No description provided for @aiCanDoStale.
  ///
  /// In en, this message translates to:
  /// **'The fields changed since the last check. Test again to check this model.'**
  String get aiCanDoStale;

  /// No description provided for @aiCanDoPrivacy.
  ///
  /// In en, this message translates to:
  /// **'The check sends only test material Nex makes itself — a picture of a number, a second of tone, one sentence and a public YouTube video — never your notes.'**
  String get aiCanDoPrivacy;

  /// No description provided for @aiCheckAgain.
  ///
  /// In en, this message translates to:
  /// **'Check again'**
  String get aiCheckAgain;

  /// No description provided for @aiSearchHeld.
  ///
  /// In en, this message translates to:
  /// **'This model can also search by meaning. Search stays off until you turn it on in Intelligence, because it sends your notes\' text to be indexed.'**
  String get aiSearchHeld;

  /// No description provided for @aiCanImages.
  ///
  /// In en, this message translates to:
  /// **'Read pictures'**
  String get aiCanImages;

  /// No description provided for @aiCanImagesUse.
  ///
  /// In en, this message translates to:
  /// **'Photo text and descriptions, questions about a picture'**
  String get aiCanImagesUse;

  /// No description provided for @aiCanAudio.
  ///
  /// In en, this message translates to:
  /// **'Hear recordings'**
  String get aiCanAudio;

  /// No description provided for @aiCanAudioUse.
  ///
  /// In en, this message translates to:
  /// **'Voice notes into text, spoken questions'**
  String get aiCanAudioUse;

  /// No description provided for @aiCanSearch.
  ///
  /// In en, this message translates to:
  /// **'Search by meaning'**
  String get aiCanSearch;

  /// No description provided for @aiCanSearchUse.
  ///
  /// In en, this message translates to:
  /// **'Finding notes by what they mean'**
  String get aiCanSearchUse;

  /// No description provided for @aiCanVideo.
  ///
  /// In en, this message translates to:
  /// **'Watch YouTube videos'**
  String get aiCanVideo;

  /// No description provided for @aiCanVideoUse.
  ///
  /// In en, this message translates to:
  /// **'What a saved video says, in a few lines'**
  String get aiCanVideoUse;

  /// No description provided for @aiCanWorks.
  ///
  /// In en, this message translates to:
  /// **'Works'**
  String get aiCanWorks;

  /// No description provided for @aiCanWorksWith.
  ///
  /// In en, this message translates to:
  /// **'Works · {model}'**
  String aiCanWorksWith(String model);

  /// No description provided for @aiCanChecking.
  ///
  /// In en, this message translates to:
  /// **'Checking…'**
  String get aiCanChecking;

  /// No description provided for @aiCanExpected.
  ///
  /// In en, this message translates to:
  /// **'Should work · not checked yet'**
  String get aiCanExpected;

  /// No description provided for @aiCanUncheckedOff.
  ///
  /// In en, this message translates to:
  /// **'Off until a check finds it'**
  String get aiCanUncheckedOff;

  /// No description provided for @aiCanRefusedImages.
  ///
  /// In en, this message translates to:
  /// **'This model did not read the test picture'**
  String get aiCanRefusedImages;

  /// No description provided for @aiCanRefusedAudio.
  ///
  /// In en, this message translates to:
  /// **'The speech model {model} was refused'**
  String aiCanRefusedAudio(String model);

  /// No description provided for @aiCanRefusedSearch.
  ///
  /// In en, this message translates to:
  /// **'The embedding model {model} was refused'**
  String aiCanRefusedSearch(String model);

  /// No description provided for @aiCanRefusedVideo.
  ///
  /// In en, this message translates to:
  /// **'This model cannot watch videos'**
  String get aiCanRefusedVideo;

  /// No description provided for @aiCanFailedBefore.
  ///
  /// In en, this message translates to:
  /// **'Did not pass the last check'**
  String get aiCanFailedBefore;

  /// No description provided for @aiCanAbsentAudio.
  ///
  /// In en, this message translates to:
  /// **'{provider} has no speech-to-text service'**
  String aiCanAbsentAudio(String provider);

  /// No description provided for @aiCanAbsentSearch.
  ///
  /// In en, this message translates to:
  /// **'{provider} has no embedding service for search'**
  String aiCanAbsentSearch(String provider);

  /// No description provided for @aiCanAbsentAddress.
  ///
  /// In en, this message translates to:
  /// **'Needs its address under Speech and search models'**
  String get aiCanAbsentAddress;

  /// No description provided for @aiCanAbsentVideo.
  ///
  /// In en, this message translates to:
  /// **'Only Google Gemini can watch YouTube videos'**
  String get aiCanAbsentVideo;

  /// No description provided for @aiCanUnknown.
  ///
  /// In en, this message translates to:
  /// **'Could not be checked just now — try again later'**
  String get aiCanUnknown;

  /// No description provided for @aiCanNeedsCloud.
  ///
  /// In en, this message translates to:
  /// **'Needs a cloud AI provider'**
  String get aiCanNeedsCloud;

  /// No description provided for @intelligenceAbilities.
  ///
  /// In en, this message translates to:
  /// **'Abilities'**
  String get intelligenceAbilities;

  /// No description provided for @intelligenceUnchecked.
  ///
  /// In en, this message translates to:
  /// **'What this model can do has not been checked yet — open to test it'**
  String get intelligenceUnchecked;

  /// No description provided for @aiGatewayAddress.
  ///
  /// In en, this message translates to:
  /// **'Service address (optional)'**
  String get aiGatewayAddress;

  /// No description provided for @aiGatewayHelp.
  ///
  /// In en, this message translates to:
  /// **'Only for a reseller or gateway that serves Gemini\'s own format: its address, with or without /v1beta. Your key and every request go to it. Left empty, Google\'s own address is used.'**
  String get aiGatewayHelp;

  /// No description provided for @aiGatewayInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a full address starting with https://'**
  String get aiGatewayInvalid;

  /// No description provided for @aiVideoFailedLimit.
  ///
  /// In en, this message translates to:
  /// **'Gemini\'s usage limit was reached. On a free plan this usually means the video is long — wait a minute and try again, or try a shorter video.'**
  String get aiVideoFailedLimit;

  /// No description provided for @aiVideoFailedSlow.
  ///
  /// In en, this message translates to:
  /// **'Watching this video took too long. Try again, or try a shorter video.'**
  String get aiVideoFailedSlow;

  /// No description provided for @aiVideoFailedRefused.
  ///
  /// In en, this message translates to:
  /// **'Gemini didn\'t watch this video ({code}): {reason}'**
  String aiVideoFailedRefused(String code, String reason);

  /// No description provided for @aiVideoRefusedReason.
  ///
  /// In en, this message translates to:
  /// **'it may be private, age-restricted or too long for this model'**
  String get aiVideoRefusedReason;

  /// No description provided for @aiVideoFailedSilent.
  ///
  /// In en, this message translates to:
  /// **'Gemini answered without saying anything about the video. Try again.'**
  String get aiVideoFailedSilent;

  /// No description provided for @aiVideoFailedChanged.
  ///
  /// In en, this message translates to:
  /// **'The note was deleted or its link changed while the video was being watched, so nothing was kept.'**
  String get aiVideoFailedChanged;

  /// No description provided for @setAside.
  ///
  /// In en, this message translates to:
  /// **'Archive'**
  String get setAside;

  /// No description provided for @setAsideSheetTitle.
  ///
  /// In en, this message translates to:
  /// **'Archive until…'**
  String get setAsideSheetTitle;

  /// No description provided for @setAsideSheetHint.
  ///
  /// In en, this message translates to:
  /// **'It leaves the home screen but stays in your library, and search still finds it. Pick a time and it comes back by itself.'**
  String get setAsideSheetHint;

  /// No description provided for @setAsideUntilBack.
  ///
  /// In en, this message translates to:
  /// **'Until I bring it back'**
  String get setAsideUntilBack;

  /// No description provided for @setAsideThisEvening.
  ///
  /// In en, this message translates to:
  /// **'This evening'**
  String get setAsideThisEvening;

  /// No description provided for @setAsideTomorrow.
  ///
  /// In en, this message translates to:
  /// **'Tomorrow morning'**
  String get setAsideTomorrow;

  /// No description provided for @setAsideNextWeek.
  ///
  /// In en, this message translates to:
  /// **'Next week'**
  String get setAsideNextWeek;

  /// No description provided for @setAsidePickDate.
  ///
  /// In en, this message translates to:
  /// **'Pick a date…'**
  String get setAsidePickDate;

  /// No description provided for @setAsideDone.
  ///
  /// In en, this message translates to:
  /// **'Archived'**
  String get setAsideDone;

  /// No description provided for @setAsideDoneUntil.
  ///
  /// In en, this message translates to:
  /// **'Archived until {when}'**
  String setAsideDoneUntil(String when);

  /// No description provided for @setAsideGroupDone.
  ///
  /// In en, this message translates to:
  /// **'{count} notes archived'**
  String setAsideGroupDone(int count);

  /// No description provided for @setAsideBackBanner.
  ///
  /// In en, this message translates to:
  /// **'{count} notes are back from the archive'**
  String setAsideBackBanner(int count);

  /// No description provided for @setAsideBringBack.
  ///
  /// In en, this message translates to:
  /// **'Unarchive'**
  String get setAsideBringBack;

  /// No description provided for @setAsideSection.
  ///
  /// In en, this message translates to:
  /// **'Archive'**
  String get setAsideSection;

  /// No description provided for @setAsideSectionHint.
  ///
  /// In en, this message translates to:
  /// **'Off the home screen, not gone'**
  String get setAsideSectionHint;

  /// No description provided for @setAsidePageTitle.
  ///
  /// In en, this message translates to:
  /// **'Archive'**
  String get setAsidePageTitle;

  /// No description provided for @setAsideEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'The archive is empty'**
  String get setAsideEmptyTitle;

  /// No description provided for @setAsideEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'Hold a note and choose Archive to keep it out of the way for now. It stays searchable and can come back on its own.'**
  String get setAsideEmptyBody;

  /// No description provided for @setAsideBackOn.
  ///
  /// In en, this message translates to:
  /// **'Back {when}'**
  String setAsideBackOn(String when);

  /// No description provided for @setAsideMark.
  ///
  /// In en, this message translates to:
  /// **'Archived'**
  String get setAsideMark;

  /// No description provided for @setAsideCountLabel.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 archived note} other{{count} archived notes}}'**
  String setAsideCountLabel(int count);

  /// No description provided for @setAsideAllClear.
  ///
  /// In en, this message translates to:
  /// **'All clear'**
  String get setAsideAllClear;

  /// No description provided for @setAsideView.
  ///
  /// In en, this message translates to:
  /// **'Open the archive'**
  String get setAsideView;

  /// No description provided for @archiveReadOnly.
  ///
  /// In en, this message translates to:
  /// **'Archived — read only until you unarchive it.'**
  String get archiveReadOnly;

  /// No description provided for @archiveComingBack.
  ///
  /// In en, this message translates to:
  /// **'Coming back on their own'**
  String get archiveComingBack;

  /// No description provided for @archiveWaiting.
  ///
  /// In en, this message translates to:
  /// **'Waiting for you'**
  String get archiveWaiting;

  /// No description provided for @archiveBackIn.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{Back today} =1{Back tomorrow} other{Back in {count} days}}'**
  String archiveBackIn(int count);

  /// No description provided for @trashRestored.
  ///
  /// In en, this message translates to:
  /// **'Note restored'**
  String get trashRestored;

  /// No description provided for @trashPurgeWaitingForSync.
  ///
  /// In en, this message translates to:
  /// **'Sync pending deletions before deleting them permanently.'**
  String get trashPurgeWaitingForSync;

  /// No description provided for @trashDeletionPending.
  ///
  /// In en, this message translates to:
  /// **'Permanent deletion pending'**
  String get trashDeletionPending;

  /// No description provided for @archiveUnarchived.
  ///
  /// In en, this message translates to:
  /// **'Back on the home screen'**
  String get archiveUnarchived;

  /// No description provided for @archiveDeleteAll.
  ///
  /// In en, this message translates to:
  /// **'Delete all'**
  String get archiveDeleteAll;

  /// No description provided for @archiveDeleteAllBody.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 archived note will move to the trash, where it stays for 30 days.} other{{count} archived notes will move to the trash, where they stay for 30 days.}}'**
  String archiveDeleteAllBody(int count);

  /// No description provided for @archiveBringBackAllBody.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 note will return to the home screen.} other{{count} notes will return to the home screen.}}'**
  String archiveBringBackAllBody(int count);

  /// No description provided for @archiveBringBackAll.
  ///
  /// In en, this message translates to:
  /// **'Unarchive all'**
  String get archiveBringBackAll;

  /// No description provided for @archivedAgo.
  ///
  /// In en, this message translates to:
  /// **'Archived {when}'**
  String archivedAgo(String when);

  /// No description provided for @trashGoneIn.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{Gone for good today} =1{Gone for good tomorrow} other{Gone for good in {count} days}}'**
  String trashGoneIn(int count);

  /// No description provided for @tagsHint.
  ///
  /// In en, this message translates to:
  /// **'Each tag in its own colour, with how much of your library carries it. Use a tag\'s menu to colour, rename, merge or delete it.'**
  String get tagsHint;

  /// No description provided for @threadsHint.
  ///
  /// In en, this message translates to:
  /// **'Notes strung together into one story, read oldest first. Open a thread to follow it.'**
  String get threadsHint;

  /// No description provided for @threadLastActive.
  ///
  /// In en, this message translates to:
  /// **'Last added {when}'**
  String threadLastActive(String when);

  /// No description provided for @vaultCardChecksum.
  ///
  /// In en, this message translates to:
  /// **'The last digit doesn’t match the rest of the number. It may still be right — check it against the card.'**
  String get vaultCardChecksum;

  /// No description provided for @vaultBankGuess.
  ///
  /// In en, this message translates to:
  /// **'Looks like {bank}'**
  String vaultBankGuess(String bank);

  /// No description provided for @desktopNotes.
  ///
  /// In en, this message translates to:
  /// **'Notes'**
  String get desktopNotes;

  /// No description provided for @translationAutoDetect.
  ///
  /// In en, this message translates to:
  /// **'Auto-detect'**
  String get translationAutoDetect;

  /// No description provided for @translationDetecting.
  ///
  /// In en, this message translates to:
  /// **'Detecting source languages…'**
  String get translationDetecting;

  /// No description provided for @translationChooseLanguage.
  ///
  /// In en, this message translates to:
  /// **'Translation language'**
  String get translationChooseLanguage;

  /// No description provided for @translationMoreLanguages.
  ///
  /// In en, this message translates to:
  /// **'More languages'**
  String get translationMoreLanguages;

  /// No description provided for @translationContinue.
  ///
  /// In en, this message translates to:
  /// **'Continue translation'**
  String get translationContinue;

  /// No description provided for @translationLongWarning.
  ///
  /// In en, this message translates to:
  /// **'This is a very long text! Translating all of it may take a while, and Nex may not be the best place for this much text. We can still continue if you like.'**
  String get translationLongWarning;

  /// No description provided for @translationTooLarge.
  ///
  /// In en, this message translates to:
  /// **'This text exceeds Nex’s current limit of 100,000 characters. Split it into smaller notes to translate it completely.'**
  String get translationTooLarge;

  /// No description provided for @translationProgress.
  ///
  /// In en, this message translates to:
  /// **'Translated {done} of {total} parts. Completed parts stay available in this session.'**
  String translationProgress(String done, String total);

  /// No description provided for @aiFailureNetwork.
  ///
  /// In en, this message translates to:
  /// **'The connection to the AI service failed. Check the connection and try again.'**
  String get aiFailureNetwork;

  /// No description provided for @aiFailureTimeout.
  ///
  /// In en, this message translates to:
  /// **'The AI service did not finish in time. Please try again; completed translation parts are kept.'**
  String get aiFailureTimeout;

  /// No description provided for @aiFailureRateLimit.
  ///
  /// In en, this message translates to:
  /// **'The AI service’s usage limit was reached. Please try later or check your provider quota.'**
  String get aiFailureRateLimit;

  /// No description provided for @aiFailureCredentials.
  ///
  /// In en, this message translates to:
  /// **'The AI service refused access. Check your key and access to the selected model.'**
  String get aiFailureCredentials;

  /// No description provided for @aiFailureUnsupported.
  ///
  /// In en, this message translates to:
  /// **'The AI service does not accept this media format. Try a supported format.'**
  String get aiFailureUnsupported;

  /// No description provided for @aiFailureTooLarge.
  ///
  /// In en, this message translates to:
  /// **'This file exceeds Nex’s safe upload limit or the service’s request-size limit. Use a smaller file or split the recording.'**
  String get aiFailureTooLarge;

  /// No description provided for @aiFailureMissingFile.
  ///
  /// In en, this message translates to:
  /// **'The media file is missing or empty. Please check the original file.'**
  String get aiFailureMissingFile;

  /// No description provided for @aiFailureUnknown.
  ///
  /// In en, this message translates to:
  /// **'The AI service could not complete this request. The exact cause is not available. You can try again.'**
  String get aiFailureUnknown;

  /// No description provided for @aiImageUnreadable.
  ///
  /// In en, this message translates to:
  /// **'The image was processed, but no recognizable content could be described. Try a clearer image.'**
  String get aiImageUnreadable;

  /// No description provided for @aiAudioNoSpeech.
  ///
  /// In en, this message translates to:
  /// **'The recording was processed, but no intelligible speech was returned. Try a clearer recording.'**
  String get aiAudioNoSpeech;

  /// No description provided for @translationSuggestedLanguage.
  ///
  /// In en, this message translates to:
  /// **'A different target language was suggested because the source already uses your default language.'**
  String get translationSuggestedLanguage;

  /// No description provided for @aiEditTooLong.
  ///
  /// In en, this message translates to:
  /// **'This note is too long to edit in one AI request. Try a shorter text. Your original text is unchanged.'**
  String get aiEditTooLong;

  /// No description provided for @briefUpdatedMinutes.
  ///
  /// In en, this message translates to:
  /// **'{count} min ago'**
  String briefUpdatedMinutes(int count);

  /// No description provided for @briefUpdatedHours.
  ///
  /// In en, this message translates to:
  /// **'{count}h ago'**
  String briefUpdatedHours(int count);

  /// No description provided for @briefUpdatedHoursMinutes.
  ///
  /// In en, this message translates to:
  /// **'{hours}h {minutes}m ago'**
  String briefUpdatedHoursMinutes(int hours, int minutes);

  /// No description provided for @briefUpdatedDaysHours.
  ///
  /// In en, this message translates to:
  /// **'{days}d {hours}h ago'**
  String briefUpdatedDaysHours(int days, int hours);

  /// No description provided for @briefLastUpdated.
  ///
  /// In en, this message translates to:
  /// **'Last updated: {when}'**
  String briefLastUpdated(String when);

  /// No description provided for @pinModuleLoading.
  ///
  /// In en, this message translates to:
  /// **'Loading…'**
  String get pinModuleLoading;

  /// No description provided for @pinModuleUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Open to view'**
  String get pinModuleUnavailable;

  /// No description provided for @pinHabitsProgress.
  ///
  /// In en, this message translates to:
  /// **'{done}/{total} done'**
  String pinHabitsProgress(int done, int total);

  /// No description provided for @pinHabitsLeft.
  ///
  /// In en, this message translates to:
  /// **'{count} left today'**
  String pinHabitsLeft(int count);

  /// No description provided for @pinHabitsRest.
  ///
  /// In en, this message translates to:
  /// **'No habits due today'**
  String get pinHabitsRest;

  /// No description provided for @pinHabitsEmpty.
  ///
  /// In en, this message translates to:
  /// **'Add your first habit'**
  String get pinHabitsEmpty;

  /// No description provided for @pinWordsDue.
  ///
  /// In en, this message translates to:
  /// **'{count} to review'**
  String pinWordsDue(int count);

  /// No description provided for @pinWordsNew.
  ///
  /// In en, this message translates to:
  /// **'{count} new today'**
  String pinWordsNew(int count);

  /// No description provided for @pinWordsEmpty.
  ///
  /// In en, this message translates to:
  /// **'Add your first word'**
  String get pinWordsEmpty;

  /// No description provided for @pinOccasionsEmpty.
  ///
  /// In en, this message translates to:
  /// **'Add a date to remember'**
  String get pinOccasionsEmpty;

  /// No description provided for @pinOccasionInDays.
  ///
  /// In en, this message translates to:
  /// **'In {count} days'**
  String pinOccasionInDays(int count);

  /// No description provided for @pinPauseDuration.
  ///
  /// In en, this message translates to:
  /// **'{time} session'**
  String pinPauseDuration(String time);

  /// No description provided for @pinCycleSetup.
  ///
  /// In en, this message translates to:
  /// **'Set up your cycle'**
  String get pinCycleSetup;

  /// No description provided for @pinCycleLog.
  ///
  /// In en, this message translates to:
  /// **'Log how you feel'**
  String get pinCycleLog;

  /// No description provided for @filterUntagged.
  ///
  /// In en, this message translates to:
  /// **'Untagged'**
  String get filterUntagged;

  /// No description provided for @noteEmoji.
  ///
  /// In en, this message translates to:
  /// **'Mark'**
  String get noteEmoji;

  /// No description provided for @noteEmojiMore.
  ///
  /// In en, this message translates to:
  /// **'More marks'**
  String get noteEmojiMore;

  /// No description provided for @noteEmojiRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove mark'**
  String get noteEmojiRemove;

  /// No description provided for @commitmentMarkOccurrence.
  ///
  /// In en, this message translates to:
  /// **'Mark this occurrence done'**
  String get commitmentMarkOccurrence;

  /// No description provided for @memoryTitle.
  ///
  /// In en, this message translates to:
  /// **'Memory'**
  String get memoryTitle;

  /// No description provided for @memorySubtitle.
  ///
  /// In en, this message translates to:
  /// **'A short introduction for the assistant.'**
  String get memorySubtitle;

  /// No description provided for @memorySwitchSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Use your introduction in assistant requests. Your text stays saved when this is off.'**
  String get memorySwitchSubtitle;

  /// No description provided for @memoryConsentBody.
  ///
  /// In en, this message translates to:
  /// **'When Memory is on, your introduction is included in assistant requests and sent to your selected AI service. With an offline model it stays on this device. Nothing is learned automatically. Turning Memory off keeps your text.'**
  String get memoryConsentBody;

  /// No description provided for @memoryEnable.
  ///
  /// In en, this message translates to:
  /// **'Enable Memory'**
  String get memoryEnable;

  /// No description provided for @rescueBackupTitle.
  ///
  /// In en, this message translates to:
  /// **'Rescue library backup'**
  String get rescueBackupTitle;

  /// No description provided for @rescueBackupHint.
  ///
  /// In en, this message translates to:
  /// **'Save recoverable library data when attachment files are missing.'**
  String get rescueBackupHint;

  /// No description provided for @rescueBackupWarning.
  ///
  /// In en, this message translates to:
  /// **'This copy may be incomplete. Missing attachments are listed and remain unavailable after restore. Settings and the private vault are not included.'**
  String get rescueBackupWarning;

  /// No description provided for @rescueBackupMissing.
  ///
  /// In en, this message translates to:
  /// **'Missing files: {count}'**
  String rescueBackupMissing(int count);

  /// A span in months
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 month} other{{count} months}}'**
  String spanMonths(int count);

  /// Home layout: what the headings over the notes are (2.7.0)
  ///
  /// In en, this message translates to:
  /// **'Group by'**
  String get timelineArrange;

  /// No description provided for @timelineArrangeTime.
  ///
  /// In en, this message translates to:
  /// **'Time'**
  String get timelineArrangeTime;

  /// No description provided for @timelineArrangeType.
  ///
  /// In en, this message translates to:
  /// **'Kind'**
  String get timelineArrangeType;

  /// No description provided for @timelineArrangeTag.
  ///
  /// In en, this message translates to:
  /// **'Tag'**
  String get timelineArrangeTag;

  /// One line under the Group by choice, saying what the chosen arrangement does
  ///
  /// In en, this message translates to:
  /// **'{by, select, type{Notes on shelves by kind, the newest few of each. Pins stay on top.} tag{Notes on shelves by tag; a note with two tags is on both. Pins stay on top.} other{Newest first, with recent days followed by months.}}'**
  String timelineArrangeHint(String by);

  /// Home heading over a shelf of one kind of note
  ///
  /// In en, this message translates to:
  /// **'{type, select, text{Writing} voice{Voice notes} photo{Media} file{Files} checklist{Checklists} link{Links} other{Notes}}'**
  String timelineShelfType(String type);

  /// End of a home shelf that shows only its newest notes
  ///
  /// In en, this message translates to:
  /// **'{count, plural, other{See all {count}}}'**
  String shelfSeeAll(int count);

  /// End of a home shelf while a filter makes the exact count unknown
  ///
  /// In en, this message translates to:
  /// **'See all'**
  String get shelfSeeAllUncounted;

  /// Move a home shelf one place up
  ///
  /// In en, this message translates to:
  /// **'Move up'**
  String get groupMoveUp;

  /// Move a home shelf one place down
  ///
  /// In en, this message translates to:
  /// **'Move down'**
  String get groupMoveDown;

  /// Banner when removing a module and deleting its data failed; the module stays
  ///
  /// In en, this message translates to:
  /// **'{name}\'s records could not be deleted, so nothing was removed. Try again.'**
  String moduleRemoveFailed(String name);

  /// Beside the folded smart summary's arrow on the home screen: how many of its lines are folded away
  ///
  /// In en, this message translates to:
  /// **'{count} more'**
  String aiDaySummaryMore(int count);

  /// Tooltip of the home screen's view switch while the notes are a list
  ///
  /// In en, this message translates to:
  /// **'Show as a grid'**
  String get homeViewAsGrid;

  /// Tooltip of the home screen's view switch while the notes are a grid
  ///
  /// In en, this message translates to:
  /// **'Show as a list'**
  String get homeViewAsList;

  /// Play button on a voice note's card in the timeline (2.8.2)
  ///
  /// In en, this message translates to:
  /// **'Play'**
  String get cardPlay;

  /// Pause button on a voice note's card in the timeline (2.8.2)
  ///
  /// In en, this message translates to:
  /// **'Pause'**
  String get cardPause;

  /// How many pages a PDF has, on its grid tile (2.8.2)
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 page} other{{count} pages}}'**
  String tilePdfPages(int count);

  /// On a photo collage tile: how many more photos the note has than it shows (2.8.2)
  ///
  /// In en, this message translates to:
  /// **'+{count}'**
  String tileMorePhotos(int count);

  /// Under a link's site name on its grid tile: what the address points at, worked out from the address itself (2.8.3)
  ///
  /// In en, this message translates to:
  /// **'{kind, select, video{Video} post{Post} profile{Profile} repo{Code repository} article{Article} place{Place} file{File} other{Page}}'**
  String tileLinkKind(String kind);

  /// Page where pinned tools and module order are arranged (2.8.3)
  ///
  /// In en, this message translates to:
  /// **'Arrange tools and modules'**
  String get moduleSettingsTitle;

  /// Tooltip of the button that opens the arrange page (2.8.3)
  ///
  /// In en, this message translates to:
  /// **'Arrange'**
  String get moduleSettingsTip;

  /// No description provided for @moduleSettingsHome.
  ///
  /// In en, this message translates to:
  /// **'On your home screen'**
  String get moduleSettingsHome;

  /// No description provided for @moduleSettingsHomeHint.
  ///
  /// In en, this message translates to:
  /// **'They sit at the top of your notes. Drag to change their order.'**
  String get moduleSettingsHomeHint;

  /// No description provided for @moduleSettingsHomeEmpty.
  ///
  /// In en, this message translates to:
  /// **'Nothing is pinned yet. Tap the pin beside a tool below and it appears at the top of your notes.'**
  String get moduleSettingsHomeEmpty;

  /// No description provided for @moduleSettingsYours.
  ///
  /// In en, this message translates to:
  /// **'Your modules'**
  String get moduleSettingsYours;

  /// No description provided for @moduleSettingsYoursHint.
  ///
  /// In en, this message translates to:
  /// **'Drag to set their order in Modules.'**
  String get moduleSettingsYoursHint;

  /// No description provided for @moduleSettingsNoModules.
  ///
  /// In en, this message translates to:
  /// **'No modules added yet.'**
  String get moduleSettingsNoModules;

  /// No description provided for @moduleDragTip.
  ///
  /// In en, this message translates to:
  /// **'Drag to move'**
  String get moduleDragTip;

  /// Under the Modules search: how many modules are added and how many can be (2.8.3)
  ///
  /// In en, this message translates to:
  /// **'{added, plural, =0{None added} other{{added} added}} · {available, plural, =0{nothing left to add} other{{available} to add}}'**
  String modulesSummary(int added, int available);

  /// Filter chips on the Modules page (2.8.3)
  ///
  /// In en, this message translates to:
  /// **'{kind, select, money{Money} health{Health and habits} everyday{Everyday} work{Writing & work} security{Security} other{All}}'**
  String moduleCategory(String kind);

  /// On a module that is still to come: marks it as wanted (2.8.3)
  ///
  /// In en, this message translates to:
  /// **'I want this'**
  String get moduleWant;

  /// No description provided for @moduleWanted.
  ///
  /// In en, this message translates to:
  /// **'You want this'**
  String get moduleWanted;

  /// No description provided for @moduleWantBanner.
  ///
  /// In en, this message translates to:
  /// **'Marked. Tell the developer too, so it comes sooner?'**
  String get moduleWantBanner;

  /// No description provided for @moduleWantTell.
  ///
  /// In en, this message translates to:
  /// **'Tell them'**
  String get moduleWantTell;

  /// Pre-filled idea sent from a wanted module (2.8.3)
  ///
  /// In en, this message translates to:
  /// **'I\'d like {name} in Nex.'**
  String moduleWantIdea(String name);

  /// No description provided for @remindClears.
  ///
  /// In en, this message translates to:
  /// **'Remove the note when done'**
  String get remindClears;

  /// No description provided for @remindClearsHint.
  ///
  /// In en, this message translates to:
  /// **'When it is done, the note goes to Recently deleted'**
  String get remindClearsHint;

  /// After a remove-when-done reminder is answered (2.8.4)
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Done — the note moved to Recently deleted} other{Done — {count} notes moved to Recently deleted}}'**
  String remindClearedNotes(int count);

  /// No description provided for @remindClearsOnCard.
  ///
  /// In en, this message translates to:
  /// **'Removed when done'**
  String get remindClearsOnCard;

  /// No description provided for @onboardingModulesTitle.
  ///
  /// In en, this message translates to:
  /// **'Small tools, when you want them'**
  String get onboardingModulesTitle;

  /// No description provided for @onboardingModulesBody.
  ///
  /// In en, this message translates to:
  /// **'Nex is notes first. Beside them you can add small tools — habits, birthdays, medicines, cheques and instalments, parking, gold and more. Each stays off until you add it and keeps its own data. Tap any to add it now, or later from Modules.'**
  String get onboardingModulesBody;

  /// No description provided for @tipLabel.
  ///
  /// In en, this message translates to:
  /// **'Tip'**
  String get tipLabel;

  /// No description provided for @tipClose.
  ///
  /// In en, this message translates to:
  /// **'Close this tip'**
  String get tipClose;

  /// No description provided for @tipTurnOff.
  ///
  /// In en, this message translates to:
  /// **'No more tips'**
  String get tipTurnOff;

  /// No description provided for @tipOpenTools.
  ///
  /// In en, this message translates to:
  /// **'Open Tools'**
  String get tipOpenTools;

  /// No description provided for @layoutTips.
  ///
  /// In en, this message translates to:
  /// **'Tips'**
  String get layoutTips;

  /// No description provided for @tipReminderClearsTitle.
  ///
  /// In en, this message translates to:
  /// **'Reminders that tidy up'**
  String get tipReminderClearsTitle;

  /// No description provided for @tipReminderClearsBody.
  ///
  /// In en, this message translates to:
  /// **'A one-time reminder can remove its note once it is done: choose “Remove the note when done” beside Repeat. Done in the notification, or opening the note after it rings, sends it to Recently deleted — with Undo.'**
  String get tipReminderClearsBody;

  /// No description provided for @tipModulesTitle.
  ///
  /// In en, this message translates to:
  /// **'Small tools beside your notes'**
  String get tipModulesTitle;

  /// No description provided for @tipModulesBody.
  ///
  /// In en, this message translates to:
  /// **'Habits, birthdays, medicines, cheques and instalments, parking and more are in Modules. Add only the ones you want.'**
  String get tipModulesBody;

  /// No description provided for @tipPinToolsTitle.
  ///
  /// In en, this message translates to:
  /// **'Your tools on the home screen'**
  String get tipPinToolsTitle;

  /// No description provided for @tipPinToolsBody.
  ///
  /// In en, this message translates to:
  /// **'Open Arrange in Modules to pin a tool above your notes.'**
  String get tipPinToolsBody;

  /// No description provided for @tipFlickPlusTitle.
  ///
  /// In en, this message translates to:
  /// **'Flick + to skip a step'**
  String get tipFlickPlusTitle;

  /// No description provided for @tipFlickPlusBody.
  ///
  /// In en, this message translates to:
  /// **'Slide + left or right to run the shortcut assigned to that side. Choose the actions in Settings → Gestures and menus.'**
  String get tipFlickPlusBody;

  /// No description provided for @tipSendLaterTitle.
  ///
  /// In en, this message translates to:
  /// **'Send a note to the future'**
  String get tipSendLaterTitle;

  /// No description provided for @tipSendLaterBody.
  ///
  /// In en, this message translates to:
  /// **'Hold the send button instead of tapping it, and the note arrives when you choose — tomorrow morning, next month, next year.'**
  String get tipSendLaterBody;

  /// No description provided for @tipGridTitle.
  ///
  /// In en, this message translates to:
  /// **'Notes as tiles'**
  String get tipGridTitle;

  /// No description provided for @tipGridBody.
  ///
  /// In en, this message translates to:
  /// **'Choose Grid in Home layout to see your notes as tiles. Play voice notes directly from their tiles.'**
  String get tipGridBody;

  /// No description provided for @tipGroupByTitle.
  ///
  /// In en, this message translates to:
  /// **'Group by what, not when'**
  String get tipGroupByTitle;

  /// No description provided for @tipGroupByBody.
  ///
  /// In en, this message translates to:
  /// **'Home layout can group your notes by kind or by tag instead of by day, each on its own shelf.'**
  String get tipGroupByBody;

  /// No description provided for @tipPinchTitle.
  ///
  /// In en, this message translates to:
  /// **'Fold every day at once'**
  String get tipPinchTitle;

  /// No description provided for @tipPinchBody.
  ///
  /// In en, this message translates to:
  /// **'Pinch the timeline with two fingers to collapse every day or shelf. Spread them to open the groups again.'**
  String get tipPinchBody;

  /// No description provided for @tipPinNoteTitle.
  ///
  /// In en, this message translates to:
  /// **'Keep a note on top'**
  String get tipPinNoteTitle;

  /// No description provided for @tipPinNoteBody.
  ///
  /// In en, this message translates to:
  /// **'Hold a note and choose Pin. Up to five notes stay at the top of your timeline.'**
  String get tipPinNoteBody;

  /// No description provided for @tipSelectTitle.
  ///
  /// In en, this message translates to:
  /// **'Many notes at once'**
  String get tipSelectTitle;

  /// No description provided for @tipSelectBody.
  ///
  /// In en, this message translates to:
  /// **'Tap a card\'s round icon to start picking notes, then tag, pin, archive or delete them together.'**
  String get tipSelectBody;

  /// No description provided for @tipArchiveTitle.
  ///
  /// In en, this message translates to:
  /// **'Out of sight, not deleted'**
  String get tipArchiveTitle;

  /// No description provided for @tipArchiveBody.
  ///
  /// In en, this message translates to:
  /// **'Archive takes a note off the home screen until a time you choose — this evening, next week — and brings it back by itself.'**
  String get tipArchiveBody;

  /// No description provided for @tipLockTitle.
  ///
  /// In en, this message translates to:
  /// **'Lock Nex with your fingerprint'**
  String get tipLockTitle;

  /// No description provided for @tipLockBody.
  ///
  /// In en, this message translates to:
  /// **'Turn on App lock in Settings, and Nex opens only for you.'**
  String get tipLockBody;

  /// No description provided for @tipBackupTitle.
  ///
  /// In en, this message translates to:
  /// **'A copy somewhere safe'**
  String get tipBackupTitle;

  /// No description provided for @tipBackupBody.
  ///
  /// In en, this message translates to:
  /// **'In Settings → Data & backup → Backup & restore, turn on Automatic copy to a folder. Choose a synced folder offered by your device, such as Google Drive, to keep a copy you can reach if you lose your phone.'**
  String get tipBackupBody;

  /// No description provided for @tipWidgetTitle.
  ///
  /// In en, this message translates to:
  /// **'Nex on your home screen'**
  String get tipWidgetTitle;

  /// No description provided for @tipWidgetBody.
  ///
  /// In en, this message translates to:
  /// **'Add the Nex Timeline widget from your launcher to start a note, a voice note or a photo in one tap.'**
  String get tipWidgetBody;

  /// No description provided for @tipShareInTitle.
  ///
  /// In en, this message translates to:
  /// **'Save from any app'**
  String get tipShareInTitle;

  /// No description provided for @tipShareInBody.
  ///
  /// In en, this message translates to:
  /// **'Share anything to Nex, or select words in another app and choose “Save to Nex” from the menu.'**
  String get tipShareInBody;

  /// No description provided for @tipTrashTitle.
  ///
  /// In en, this message translates to:
  /// **'Deleted is not gone'**
  String get tipTrashTitle;

  /// No description provided for @tipTrashBody.
  ///
  /// In en, this message translates to:
  /// **'Deleted notes wait 30 days in Library → Trash, where any of them can be restored.'**
  String get tipTrashBody;

  /// No description provided for @tipRecapWidgetTitle.
  ///
  /// In en, this message translates to:
  /// **'See your recap on the home screen'**
  String get tipRecapWidgetTitle;

  /// No description provided for @tipRecapWidgetBody.
  ///
  /// In en, this message translates to:
  /// **'Add the Smart summary widget from your Android launcher. It keeps your last successful recap visible while Nex prepares a new one.'**
  String get tipRecapWidgetBody;

  /// No description provided for @tipNightPreviewTitle.
  ///
  /// In en, this message translates to:
  /// **'Preview your theme in Night mode'**
  String get tipNightPreviewTitle;

  /// No description provided for @tipNightPreviewBody.
  ///
  /// In en, this message translates to:
  /// **'Go to Settings → Appearance → Theme. Try Light, Dark and Night in the preview before choosing a palette.'**
  String get tipNightPreviewBody;

  /// No description provided for @tipEditorUndoTitle.
  ///
  /// In en, this message translates to:
  /// **'Step back while editing a note'**
  String get tipEditorUndoTitle;

  /// No description provided for @tipEditorUndoBody.
  ///
  /// In en, this message translates to:
  /// **'Use Undo and Redo in the note editor to step through your changes. Undo also works after applying formatting.'**
  String get tipEditorUndoBody;

  /// No description provided for @tipGuideTitle.
  ///
  /// In en, this message translates to:
  /// **'Everything Nex can do'**
  String get tipGuideTitle;

  /// No description provided for @tipGuideBody.
  ///
  /// In en, this message translates to:
  /// **'The guide walks through every part of the app, and it is always in Settings.'**
  String get tipGuideBody;

  /// No description provided for @toolDatesTitle.
  ///
  /// In en, this message translates to:
  /// **'Dates from your tools'**
  String get toolDatesTitle;

  /// No description provided for @toolDatesToday.
  ///
  /// In en, this message translates to:
  /// **'today'**
  String get toolDatesToday;

  /// No description provided for @toolDatesTomorrow.
  ///
  /// In en, this message translates to:
  /// **'tomorrow'**
  String get toolDatesTomorrow;

  /// No description provided for @toolDatesIn.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{in 1 day} other{in {count} days}}'**
  String toolDatesIn(int count);

  /// No description provided for @toolDatesLate.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 day late} other{{count} days late}}'**
  String toolDatesLate(int count);

  /// No description provided for @toolDatesMore.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{+1 more} other{+{count} more}}'**
  String toolDatesMore(int count);

  /// No description provided for @toolDatesCount.
  ///
  /// In en, this message translates to:
  /// **'{title} · {count}'**
  String toolDatesCount(String title, int count);

  /// No description provided for @layoutToolDates.
  ///
  /// In en, this message translates to:
  /// **'Tool dates'**
  String get layoutToolDates;

  /// No description provided for @tipToolDatesTitle.
  ///
  /// In en, this message translates to:
  /// **'Your tools\' dates, on the home screen'**
  String get tipToolDatesTitle;

  /// No description provided for @tipToolPeekTitle.
  ///
  /// In en, this message translates to:
  /// **'A quick look at a tool'**
  String get tipToolPeekTitle;

  /// No description provided for @tipToolPeekBody.
  ///
  /// In en, this message translates to:
  /// **'Tap a pinned module for its quick view: what it holds and what is coming up, right here. Open it only when you want to change something.'**
  String get tipToolPeekBody;

  /// No description provided for @tipToolDatesBody.
  ///
  /// In en, this message translates to:
  /// **'See overdue and upcoming dates from your tools above your notes. Private records are grouped by tool name and count. Manage Tool dates in Home layout.'**
  String get tipToolDatesBody;

  /// No description provided for @toolDatesWhat.
  ///
  /// In en, this message translates to:
  /// **'{title} · {what}'**
  String toolDatesWhat(String title, String what);

  /// No description provided for @toolsPinSettings.
  ///
  /// In en, this message translates to:
  /// **'Private tool shortcuts'**
  String get toolsPinSettings;

  /// No description provided for @toolsUnpinned.
  ///
  /// In en, this message translates to:
  /// **'More private tools'**
  String get toolsUnpinned;

  /// No description provided for @peekFacts.
  ///
  /// In en, this message translates to:
  /// **'Details'**
  String get peekFacts;

  /// No description provided for @peekFewerFacts.
  ///
  /// In en, this message translates to:
  /// **'Show fewer details'**
  String get peekFewerFacts;

  /// No description provided for @peekPrivateDates.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 private date} other{{count} private dates}}'**
  String peekPrivateDates(int count);

  /// No description provided for @peekNothing.
  ///
  /// In en, this message translates to:
  /// **'Nothing here yet. Open it to begin.'**
  String get peekNothing;

  /// No description provided for @peekComing.
  ///
  /// In en, this message translates to:
  /// **'Coming up'**
  String get peekComing;

  /// No description provided for @peekOpen.
  ///
  /// In en, this message translates to:
  /// **'Open {module}'**
  String peekOpen(String module);

  /// No description provided for @moneyToman.
  ///
  /// In en, this message translates to:
  /// **'{amount} toman'**
  String moneyToman(String amount);

  /// No description provided for @code.
  ///
  /// In en, this message translates to:
  /// **'Code'**
  String get code;

  /// No description provided for @codeIndent.
  ///
  /// In en, this message translates to:
  /// **'Indent lines'**
  String get codeIndent;

  /// No description provided for @codeOutdent.
  ///
  /// In en, this message translates to:
  /// **'Outdent lines'**
  String get codeOutdent;

  /// No description provided for @askAboutCode.
  ///
  /// In en, this message translates to:
  /// **'Ask about this code'**
  String get askAboutCode;

  /// No description provided for @chatCodeExplain.
  ///
  /// In en, this message translates to:
  /// **'Explain what this code does'**
  String get chatCodeExplain;

  /// No description provided for @chatCodeReview.
  ///
  /// In en, this message translates to:
  /// **'Review this code for mistakes'**
  String get chatCodeReview;

  /// No description provided for @chatCodeTests.
  ///
  /// In en, this message translates to:
  /// **'Suggest test cases for this code'**
  String get chatCodeTests;

  /// No description provided for @codeSuggestedLanguage.
  ///
  /// In en, this message translates to:
  /// **'Use suggested language'**
  String get codeSuggestedLanguage;

  /// No description provided for @bannerPending.
  ///
  /// In en, this message translates to:
  /// **'{count} in the queue'**
  String bannerPending(int count);

  /// No description provided for @codeShowMore.
  ///
  /// In en, this message translates to:
  /// **'Show more code'**
  String get codeShowMore;

  /// No description provided for @codeShowLess.
  ///
  /// In en, this message translates to:
  /// **'Show less code'**
  String get codeShowLess;

  /// No description provided for @codeLineNumbers.
  ///
  /// In en, this message translates to:
  /// **'Line numbers'**
  String get codeLineNumbers;

  /// No description provided for @codeShareFile.
  ///
  /// In en, this message translates to:
  /// **'Share code as file'**
  String get codeShareFile;

  /// No description provided for @codeShareFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not share the code file'**
  String get codeShareFailed;

  /// No description provided for @codeFind.
  ///
  /// In en, this message translates to:
  /// **'Find in code'**
  String get codeFind;

  /// No description provided for @codeNoMatches.
  ///
  /// In en, this message translates to:
  /// **'No matches in this code'**
  String get codeNoMatches;

  /// No description provided for @codeFirstMatches.
  ///
  /// In en, this message translates to:
  /// **'Showing the first {count} matches'**
  String codeFirstMatches(int count);

  /// No description provided for @codeWrap.
  ///
  /// In en, this message translates to:
  /// **'Wrap long lines'**
  String get codeWrap;

  /// No description provided for @codeHint.
  ///
  /// In en, this message translates to:
  /// **'Paste or type code'**
  String get codeHint;

  /// No description provided for @codeLanguage.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get codeLanguage;

  /// No description provided for @codeLanguagePlainText.
  ///
  /// In en, this message translates to:
  /// **'Plain text'**
  String get codeLanguagePlainText;

  /// No description provided for @codeLanguageDart.
  ///
  /// In en, this message translates to:
  /// **'Dart'**
  String get codeLanguageDart;

  /// No description provided for @codeLanguageJavaScript.
  ///
  /// In en, this message translates to:
  /// **'JavaScript'**
  String get codeLanguageJavaScript;

  /// No description provided for @codeLanguagePython.
  ///
  /// In en, this message translates to:
  /// **'Python'**
  String get codeLanguagePython;

  /// No description provided for @codeLanguageJson.
  ///
  /// In en, this message translates to:
  /// **'JSON'**
  String get codeLanguageJson;

  /// No description provided for @codeLanguageHtml.
  ///
  /// In en, this message translates to:
  /// **'HTML'**
  String get codeLanguageHtml;

  /// No description provided for @codeLanguageCss.
  ///
  /// In en, this message translates to:
  /// **'CSS'**
  String get codeLanguageCss;

  /// No description provided for @codeLanguagePhp.
  ///
  /// In en, this message translates to:
  /// **'PHP'**
  String get codeLanguagePhp;

  /// No description provided for @copyCode.
  ///
  /// In en, this message translates to:
  /// **'Copy code'**
  String get copyCode;

  /// No description provided for @editCode.
  ///
  /// In en, this message translates to:
  /// **'Edit code'**
  String get editCode;

  /// No description provided for @formatMenu.
  ///
  /// In en, this message translates to:
  /// **'Formatting'**
  String get formatMenu;

  /// No description provided for @textSyncTitle.
  ///
  /// In en, this message translates to:
  /// **'Device sync beta'**
  String get textSyncTitle;

  /// No description provided for @textSyncInvalidServer.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid HTTPS server address (for example, https://sync.example.com).'**
  String get textSyncInvalidServer;

  /// No description provided for @textSyncInvalidCode.
  ///
  /// In en, this message translates to:
  /// **'Pairing code is invalid, already used, or expired. Generate a fresh code and try again.'**
  String get textSyncInvalidCode;

  /// No description provided for @textSyncDisabled.
  ///
  /// In en, this message translates to:
  /// **'Device sync beta is turned off on this server.'**
  String get textSyncDisabled;

  /// No description provided for @textSyncServerError.
  ///
  /// In en, this message translates to:
  /// **'The server returned an error ({code}). Try again shortly.'**
  String textSyncServerError(String code);

  /// No description provided for @textSyncInvalidResponse.
  ///
  /// In en, this message translates to:
  /// **'This server did not return a valid pairing response. Check the server address.'**
  String get textSyncInvalidResponse;

  /// No description provided for @textSyncUnreachable.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t reach the server. Check your internet connection and server address.'**
  String get textSyncUnreachable;

  /// No description provided for @textSyncDifferentServer.
  ///
  /// In en, this message translates to:
  /// **'This library is linked to a different sync server. Use “Use a different server” to switch.'**
  String get textSyncDifferentServer;

  /// No description provided for @textSyncDifferentLibrary.
  ///
  /// In en, this message translates to:
  /// **'That pairing code belongs to a different library than the one linked to this phone.'**
  String get textSyncDifferentLibrary;

  /// No description provided for @textSyncRequestFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not complete the request. Check the server and pairing code.'**
  String get textSyncRequestFailed;

  /// No description provided for @textSyncInvite.
  ///
  /// In en, this message translates to:
  /// **'Pair another phone'**
  String get textSyncInvite;

  /// No description provided for @textSyncInviteInstructions.
  ///
  /// In en, this message translates to:
  /// **'Enter both this server address and one-use code on the other phone. Expires {expiry}.'**
  String textSyncInviteInstructions(String expiry);

  /// No description provided for @textSyncServer.
  ///
  /// In en, this message translates to:
  /// **'HTTPS server'**
  String get textSyncServer;

  /// No description provided for @textSyncCopyServer.
  ///
  /// In en, this message translates to:
  /// **'Copy server address'**
  String get textSyncCopyServer;

  /// No description provided for @textSyncOneUseCode.
  ///
  /// In en, this message translates to:
  /// **'One-use pairing code'**
  String get textSyncOneUseCode;

  /// No description provided for @textSyncCopyCode.
  ///
  /// In en, this message translates to:
  /// **'Copy pairing code'**
  String get textSyncCopyCode;

  /// No description provided for @textSyncDisconnectTitle.
  ///
  /// In en, this message translates to:
  /// **'Disconnect this phone?'**
  String get textSyncDisconnectTitle;

  /// No description provided for @textSyncDisconnectBody.
  ///
  /// In en, this message translates to:
  /// **'Sync stops on this phone and its local notes stay here.'**
  String get textSyncDisconnectBody;

  /// No description provided for @textSyncDisconnect.
  ///
  /// In en, this message translates to:
  /// **'Disconnect'**
  String get textSyncDisconnect;

  /// No description provided for @textSyncFreshCode.
  ///
  /// In en, this message translates to:
  /// **'Enter a fresh pairing code from another paired phone or server operator.'**
  String get textSyncFreshCode;

  /// No description provided for @textSyncDisconnected.
  ///
  /// In en, this message translates to:
  /// **'Phone disconnected'**
  String get textSyncDisconnected;

  /// No description provided for @textSyncRevocationUnconfirmed.
  ///
  /// In en, this message translates to:
  /// **'Phone disconnected locally. The server could not confirm revocation.'**
  String get textSyncRevocationUnconfirmed;

  /// No description provided for @textSyncSwitchTitle.
  ///
  /// In en, this message translates to:
  /// **'Use a different sync server?'**
  String get textSyncSwitchTitle;

  /// No description provided for @textSyncSwitchBody.
  ///
  /// In en, this message translates to:
  /// **'Your local notes stay on this phone. Pairing with a different library can combine its plain text notes with this phone.'**
  String get textSyncSwitchBody;

  /// No description provided for @textSyncSwitch.
  ///
  /// In en, this message translates to:
  /// **'Switch server'**
  String get textSyncSwitch;

  /// No description provided for @textSyncOfflineOnly.
  ///
  /// In en, this message translates to:
  /// **'Offline only · not syncing'**
  String get textSyncOfflineOnly;

  /// No description provided for @textSyncOfflineOnlyDetail.
  ///
  /// In en, this message translates to:
  /// **'Nex works fully offline. Nothing is uploaded unless you pair this phone.'**
  String get textSyncOfflineOnlyDetail;

  /// No description provided for @textSyncConnected.
  ///
  /// In en, this message translates to:
  /// **'Connected'**
  String get textSyncConnected;

  /// No description provided for @textSyncPending.
  ///
  /// In en, this message translates to:
  /// **'Changes waiting to sync'**
  String get textSyncPending;

  /// No description provided for @textSyncSynced.
  ///
  /// In en, this message translates to:
  /// **'All eligible text notes synced'**
  String get textSyncSynced;

  /// No description provided for @textSyncSyncing.
  ///
  /// In en, this message translates to:
  /// **'Syncing…'**
  String get textSyncSyncing;

  /// No description provided for @textSyncSyncingDetail.
  ///
  /// In en, this message translates to:
  /// **'Exchanging eligible plain text notes and tags'**
  String get textSyncSyncingDetail;

  /// No description provided for @textSyncOffline.
  ///
  /// In en, this message translates to:
  /// **'Offline · changes kept on this phone'**
  String get textSyncOffline;

  /// No description provided for @textSyncOfflineDetail.
  ///
  /// In en, this message translates to:
  /// **'Pending edits will sync automatically when you reconnect.'**
  String get textSyncOfflineDetail;

  /// No description provided for @textSyncExpired.
  ///
  /// In en, this message translates to:
  /// **'Access expired or revoked'**
  String get textSyncExpired;

  /// No description provided for @textSyncExpiredDetail.
  ///
  /// In en, this message translates to:
  /// **'Disconnect and pair again with a fresh code to resume syncing.'**
  String get textSyncExpiredDetail;

  /// No description provided for @textSyncFailed.
  ///
  /// In en, this message translates to:
  /// **'Sync needs attention'**
  String get textSyncFailed;

  /// No description provided for @textSyncFailedDetail.
  ///
  /// In en, this message translates to:
  /// **'Your notes are safe on this phone. Tap Sync now to retry.'**
  String get textSyncFailedDetail;

  /// No description provided for @textSyncLastSuccess.
  ///
  /// In en, this message translates to:
  /// **'Last successful sync {date}'**
  String textSyncLastSuccess(String date);

  /// No description provided for @textSyncConflict.
  ///
  /// In en, this message translates to:
  /// **'Saved a copy for a conflicting offline edit so nothing was overwritten.'**
  String get textSyncConflict;

  /// No description provided for @textSyncOk.
  ///
  /// In en, this message translates to:
  /// **'OK'**
  String get textSyncOk;

  /// No description provided for @textSyncReconnect.
  ///
  /// In en, this message translates to:
  /// **'Reconnect'**
  String get textSyncReconnect;

  /// No description provided for @textSyncNow.
  ///
  /// In en, this message translates to:
  /// **'Sync now'**
  String get textSyncNow;

  /// No description provided for @textSyncDevices.
  ///
  /// In en, this message translates to:
  /// **'Devices & access'**
  String get textSyncDevices;

  /// No description provided for @textSyncInviteHint.
  ///
  /// In en, this message translates to:
  /// **'Create a one-use code for a second phone'**
  String get textSyncInviteHint;

  /// No description provided for @textSyncDisconnectHint.
  ///
  /// In en, this message translates to:
  /// **'Stop syncing and keep all notes on this phone'**
  String get textSyncDisconnectHint;

  /// No description provided for @textSyncPair.
  ///
  /// In en, this message translates to:
  /// **'Pair this phone'**
  String get textSyncPair;

  /// No description provided for @textSyncPairHint.
  ///
  /// In en, this message translates to:
  /// **'Use a one-time code from the test server operator or a phone already paired to it.'**
  String get textSyncPairHint;

  /// No description provided for @textSyncPreviousServer.
  ///
  /// In en, this message translates to:
  /// **'This library was previously linked to this server so notes from different libraries stay separate.'**
  String get textSyncPreviousServer;

  /// No description provided for @textSyncChangeServer.
  ///
  /// In en, this message translates to:
  /// **'Use a different server'**
  String get textSyncChangeServer;

  /// No description provided for @textSyncCode.
  ///
  /// In en, this message translates to:
  /// **'Pairing code'**
  String get textSyncCode;

  /// No description provided for @textSyncEnable.
  ///
  /// In en, this message translates to:
  /// **'Pair and enable sync'**
  String get textSyncEnable;

  /// No description provided for @textSyncIncluded.
  ///
  /// In en, this message translates to:
  /// **'What syncs between paired phones'**
  String get textSyncIncluded;

  /// No description provided for @textSyncText.
  ///
  /// In en, this message translates to:
  /// **'Plain text notes & edits'**
  String get textSyncText;

  /// No description provided for @textSyncTextDetail.
  ///
  /// In en, this message translates to:
  /// **'Synced while Nex is open. Conflicting offline edits save a copy so nothing is overwritten.'**
  String get textSyncTextDetail;

  /// No description provided for @textSyncTags.
  ///
  /// In en, this message translates to:
  /// **'Tags and changes to the tags on a note'**
  String get textSyncTags;

  /// No description provided for @textSyncDeletions.
  ///
  /// In en, this message translates to:
  /// **'Note deletions'**
  String get textSyncDeletions;

  /// No description provided for @textSyncDeletionsDetail.
  ///
  /// In en, this message translates to:
  /// **'Notes already on the other phone move to Trash there. Restoring a synced deletion keeps the note on this phone.'**
  String get textSyncDeletionsDetail;

  /// No description provided for @textSyncExcluded.
  ///
  /// In en, this message translates to:
  /// **'What stays on this phone only'**
  String get textSyncExcluded;

  /// No description provided for @textSyncMedia.
  ///
  /// In en, this message translates to:
  /// **'Photos, voice notes, files & notes with attachments'**
  String get textSyncMedia;

  /// No description provided for @textSyncReminders.
  ///
  /// In en, this message translates to:
  /// **'Notes with reminders or schedules'**
  String get textSyncReminders;

  /// No description provided for @textSyncModules.
  ///
  /// In en, this message translates to:
  /// **'Notebooks & modules'**
  String get textSyncModules;

  /// No description provided for @textSyncModulesDetail.
  ///
  /// In en, this message translates to:
  /// **'Cycle, habits, installments, warranties, and other module records.'**
  String get textSyncModulesDetail;

  /// No description provided for @textSyncPrivate.
  ///
  /// In en, this message translates to:
  /// **'Private vault, settings, AI keys & offline model'**
  String get textSyncPrivate;

  /// No description provided for @textSyncLocalChanges.
  ///
  /// In en, this message translates to:
  /// **'Tag deletions & notes restored from Trash after sync'**
  String get textSyncLocalChanges;

  /// No description provided for @textSyncTransfer.
  ///
  /// In en, this message translates to:
  /// **'Encrypted backup & phone transfer'**
  String get textSyncTransfer;

  /// No description provided for @textSyncTransferDetail.
  ///
  /// In en, this message translates to:
  /// **'Live sync sends plain text over HTTPS to the server you choose (which can read it). Use Backup & restore for an encrypted copy of everything, including Google Drive.'**
  String get textSyncTransferDetail;

  /// No description provided for @textSyncOff.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get textSyncOff;

  /// No description provided for @textSyncSyncingShort.
  ///
  /// In en, this message translates to:
  /// **'Syncing'**
  String get textSyncSyncingShort;

  /// No description provided for @textSyncOfflineShort.
  ///
  /// In en, this message translates to:
  /// **'Offline'**
  String get textSyncOfflineShort;

  /// No description provided for @textSyncExpiredShort.
  ///
  /// In en, this message translates to:
  /// **'Reconnect needed'**
  String get textSyncExpiredShort;

  /// No description provided for @textSyncFailedShort.
  ///
  /// In en, this message translates to:
  /// **'Needs attention'**
  String get textSyncFailedShort;

  /// No description provided for @textSyncPendingShort.
  ///
  /// In en, this message translates to:
  /// **'Changes waiting'**
  String get textSyncPendingShort;

  /// No description provided for @syncServerHint.
  ///
  /// In en, this message translates to:
  /// **'https://sync.example.com'**
  String get syncServerHint;

  /// Action in link details that opens the in-app article reading view.
  ///
  /// In en, this message translates to:
  /// **'Read in Nex'**
  String get readArticle;

  /// Short badge indicating an offline reading copy is stored on this device.
  ///
  /// In en, this message translates to:
  /// **'Offline'**
  String get readArticleOfflineBadge;

  /// Fallback title for the in-app article reading view.
  ///
  /// In en, this message translates to:
  /// **'Reader'**
  String get readerTitle;

  /// Status message while an article is being fetched and simplified.
  ///
  /// In en, this message translates to:
  /// **'Fetching article…'**
  String get readerLoading;

  /// Estimated reading time shown in the article reader header.
  ///
  /// In en, this message translates to:
  /// **'{minutes, plural, =1{1 min read} other{{minutes} min read}}'**
  String readerReadingTime(int minutes);

  /// Button that saves the simplified article text for offline reading.
  ///
  /// In en, this message translates to:
  /// **'Save offline'**
  String get readerSaveOffline;

  /// Status label indicating this article is saved for offline reading.
  ///
  /// In en, this message translates to:
  /// **'Saved offline'**
  String get readerSavedOffline;

  /// Confirmation banner after saving an article for offline reading.
  ///
  /// In en, this message translates to:
  /// **'Saved for offline reading'**
  String get readerSavedOfflineBanner;

  /// Error banner when saving an offline reading copy fails.
  ///
  /// In en, this message translates to:
  /// **'Could not save an offline copy.'**
  String get readerSaveFailed;

  /// Action that deletes only the offline reading copy, keeping the note and link.
  ///
  /// In en, this message translates to:
  /// **'Remove offline copy'**
  String get readerRemoveOffline;

  /// Title of the confirmation dialog for removing an offline article copy.
  ///
  /// In en, this message translates to:
  /// **'Remove offline copy?'**
  String get readerRemoveOfflineTitle;

  /// Body of the confirmation dialog explaining that the note and link remain untouched.
  ///
  /// In en, this message translates to:
  /// **'Only the saved reading copy is removed. Your note and link stay in Nex.'**
  String get readerRemoveOfflineBody;

  /// Confirmation banner after removing an offline reading copy.
  ///
  /// In en, this message translates to:
  /// **'Offline copy removed'**
  String get readerRemovedOfflineBanner;

  /// Menu action that fetches a fresh copy of the article from the web.
  ///
  /// In en, this message translates to:
  /// **'Refresh from web'**
  String get readerRefreshFromWeb;

  /// Confirmation banner after refreshing an article from the web.
  ///
  /// In en, this message translates to:
  /// **'Article updated'**
  String get readerRefreshedBanner;

  /// Banner shown when refreshing an offline article fails.
  ///
  /// In en, this message translates to:
  /// **'Could not refresh right now. Keeping your saved copy.'**
  String get readerRefreshFailed;

  /// Menu action that copies the cleaned article text to the clipboard.
  ///
  /// In en, this message translates to:
  /// **'Copy article text'**
  String get readerCopyText;

  /// Action that opens the original article URL in the device browser.
  ///
  /// In en, this message translates to:
  /// **'Open in browser'**
  String get readerOpenInBrowser;

  /// Quiet footer note explaining what the offline reading copy stores.
  ///
  /// In en, this message translates to:
  /// **'Text and headings only · saved on this device'**
  String get readerTextOnlyNote;

  /// Tooltip for the typography settings button in the article reader.
  ///
  /// In en, this message translates to:
  /// **'Reading style'**
  String get readerStyleTooltip;

  /// Heading of the typography settings sheet in the article reader.
  ///
  /// In en, this message translates to:
  /// **'Reading style'**
  String get readerStyleTitle;

  /// Label for the text size control in the reading style sheet.
  ///
  /// In en, this message translates to:
  /// **'Text size'**
  String get readerTextSize;

  /// Tooltip for decreasing article text size.
  ///
  /// In en, this message translates to:
  /// **'Smaller text'**
  String get readerDecreaseTextSize;

  /// Tooltip for increasing article text size.
  ///
  /// In en, this message translates to:
  /// **'Larger text'**
  String get readerIncreaseTextSize;

  /// Label for choosing the reader typeface.
  ///
  /// In en, this message translates to:
  /// **'Typeface'**
  String get readerTypeface;

  /// Sans-serif reading typeface option.
  ///
  /// In en, this message translates to:
  /// **'Clean'**
  String get readerTypefaceSans;

  /// Editorial serif reading typeface option.
  ///
  /// In en, this message translates to:
  /// **'Book'**
  String get readerTypefaceSerif;

  /// Label for choosing line spacing in the reader.
  ///
  /// In en, this message translates to:
  /// **'Line spacing'**
  String get readerLineSpacing;

  /// Tighter line spacing preset.
  ///
  /// In en, this message translates to:
  /// **'Compact'**
  String get readerSpacingCompact;

  /// Default comfortable line spacing preset.
  ///
  /// In en, this message translates to:
  /// **'Balanced'**
  String get readerSpacingBalanced;

  /// Wider line spacing preset.
  ///
  /// In en, this message translates to:
  /// **'Airy'**
  String get readerSpacingAiry;

  /// Error heading when the article could not be fetched due to network issues.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t reach this page'**
  String get readerErrorNetworkTitle;

  /// Error explanation when offline or the site did not respond.
  ///
  /// In en, this message translates to:
  /// **'Check your connection and try again, or open the original link in your browser. Your note wasn’t changed.'**
  String get readerErrorNetworkBody;

  /// Error heading when the page is behind a login or paywall.
  ///
  /// In en, this message translates to:
  /// **'Open this page in your browser'**
  String get readerErrorRestrictedTitle;

  /// Error explanation when a page is gated by login or subscription.
  ///
  /// In en, this message translates to:
  /// **'This page asks you to sign in or requires direct access. Nex does not bypass logins or subscriptions, and your note wasn’t changed.'**
  String get readerErrorRestrictedBody;

  /// Error heading when the page has no extractable article prose.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t simplify this page'**
  String get readerErrorUnreadableTitle;

  /// Error explanation when a page cannot be simplified.
  ///
  /// In en, this message translates to:
  /// **'This link doesn’t have a readable article body that Nex can extract cleanly. Your note wasn’t changed—you can open the original in your browser.'**
  String get readerErrorUnreadableBody;

  /// Button to retry fetching the article.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get readerRetry;

  /// Accessibility label for the reading progress bar.
  ///
  /// In en, this message translates to:
  /// **'Reading progress'**
  String get readerProgressLabel;

  /// No description provided for @followingTitle.
  ///
  /// In en, this message translates to:
  /// **'Following'**
  String get followingTitle;

  /// No description provided for @followingSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Articles from feeds you follow'**
  String get followingSubtitle;

  /// No description provided for @followingAdd.
  ///
  /// In en, this message translates to:
  /// **'Follow a feed'**
  String get followingAdd;

  /// No description provided for @followingEmpty.
  ///
  /// In en, this message translates to:
  /// **'Add an RSS or Atom feed to see its latest articles here.'**
  String get followingEmpty;

  /// No description provided for @followingUrl.
  ///
  /// In en, this message translates to:
  /// **'Feed address'**
  String get followingUrl;

  /// No description provided for @followingInvalidUrl.
  ///
  /// In en, this message translates to:
  /// **'Enter a public HTTPS address for an RSS or Atom feed.'**
  String get followingInvalidUrl;

  /// No description provided for @followingAdding.
  ///
  /// In en, this message translates to:
  /// **'Opening feed'**
  String get followingAdding;

  /// No description provided for @followingAddFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not read this feed. Check the address or try again.'**
  String get followingAddFailed;

  /// No description provided for @followingLimit.
  ///
  /// In en, this message translates to:
  /// **'You can follow up to 12 feeds.'**
  String get followingLimit;

  /// No description provided for @followingRefresh.
  ///
  /// In en, this message translates to:
  /// **'Refresh feed'**
  String get followingRefresh;

  /// No description provided for @followingRefreshing.
  ///
  /// In en, this message translates to:
  /// **'Refreshing feed'**
  String get followingRefreshing;

  /// No description provided for @followingRefreshFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not refresh. Showing the last articles received.'**
  String get followingRefreshFailed;

  /// No description provided for @followingNoArticles.
  ///
  /// In en, this message translates to:
  /// **'No articles in this feed yet.'**
  String get followingNoArticles;

  /// No description provided for @followingUpdated.
  ///
  /// In en, this message translates to:
  /// **'Last refreshed {date}'**
  String followingUpdated(String date);

  /// No description provided for @followingSourceActions.
  ///
  /// In en, this message translates to:
  /// **'Actions for {name}'**
  String followingSourceActions(String name);

  /// No description provided for @followingRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove feed'**
  String get followingRemove;

  /// No description provided for @followingRemoveBody.
  ///
  /// In en, this message translates to:
  /// **'Stop following {name}? Articles you saved stay in your library.'**
  String followingRemoveBody(String name);

  /// No description provided for @followingSave.
  ///
  /// In en, this message translates to:
  /// **'Save article'**
  String get followingSave;

  /// No description provided for @followingSaved.
  ///
  /// In en, this message translates to:
  /// **'Article saved'**
  String get followingSaved;

  /// No description provided for @followingOpenSaved.
  ///
  /// In en, this message translates to:
  /// **'Open saved note'**
  String get followingOpenSaved;

  /// No description provided for @followingRelated.
  ///
  /// In en, this message translates to:
  /// **'From your notes'**
  String get followingRelated;

  /// No description provided for @followingRefreshAll.
  ///
  /// In en, this message translates to:
  /// **'Refresh all feeds'**
  String get followingRefreshAll;

  /// No description provided for @followingAlreadyFollowing.
  ///
  /// In en, this message translates to:
  /// **'Already following {name}'**
  String followingAlreadyFollowing(String name);

  /// No description provided for @libraryFollowingCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{Articles from feeds you follow} =1{1 feed} other{{count} feeds}}'**
  String libraryFollowingCount(int count);

  /// No description provided for @captureDailyPlanTemplate.
  ///
  /// In en, this message translates to:
  /// **'Daily plan template'**
  String get captureDailyPlanTemplate;

  /// No description provided for @captureSavedHiddenByFilter.
  ///
  /// In en, this message translates to:
  /// **'Saved — hidden by your active filter'**
  String get captureSavedHiddenByFilter;

  /// No description provided for @captureShowInTimeline.
  ///
  /// In en, this message translates to:
  /// **'Show'**
  String get captureShowInTimeline;

  /// No description provided for @smoothnessLabBlurStrength.
  ///
  /// In en, this message translates to:
  /// **'Blur strength'**
  String get smoothnessLabBlurStrength;

  /// No description provided for @smoothnessLabScrimStrength.
  ///
  /// In en, this message translates to:
  /// **'Background dimming'**
  String get smoothnessLabScrimStrength;

  /// No description provided for @smoothnessLabScrimHint.
  ///
  /// In en, this message translates to:
  /// **'Independent of blur. Default: 45%'**
  String get smoothnessLabScrimHint;

  /// No description provided for @motionAppearanceTitle.
  ///
  /// In en, this message translates to:
  /// **'Motion & effects'**
  String get motionAppearanceTitle;

  /// No description provided for @motionAppearanceSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Adjust how note cards open and close, their speed and background effects.'**
  String get motionAppearanceSubtitle;

  /// No description provided for @smoothnessLabEffects.
  ///
  /// In en, this message translates to:
  /// **'Background effects'**
  String get smoothnessLabEffects;

  /// No description provided for @smoothnessLabBlurEngine.
  ///
  /// In en, this message translates to:
  /// **'Blur engine'**
  String get smoothnessLabBlurEngine;

  /// No description provided for @smoothnessLabLiveBlurHint.
  ///
  /// In en, this message translates to:
  /// **'Blurs the live background on each frame; may be heavier on slower devices.'**
  String get smoothnessLabLiveBlurHint;

  /// No description provided for @smoothnessLabOptimizedBlurHint.
  ///
  /// In en, this message translates to:
  /// **'Reuses a blurred image to reduce rendering work.'**
  String get smoothnessLabOptimizedBlurHint;

  /// No description provided for @smoothnessLabOptimizedBlur.
  ///
  /// In en, this message translates to:
  /// **'Optimized'**
  String get smoothnessLabOptimizedBlur;

  /// No description provided for @smoothnessLabLiveBlur.
  ///
  /// In en, this message translates to:
  /// **'Live'**
  String get smoothnessLabLiveBlur;

  /// No description provided for @smoothnessLabBlurTransition.
  ///
  /// In en, this message translates to:
  /// **'Blur transition'**
  String get smoothnessLabBlurTransition;

  /// No description provided for @smoothnessLabGradualBlur.
  ///
  /// In en, this message translates to:
  /// **'Gradual'**
  String get smoothnessLabGradualBlur;

  /// No description provided for @smoothnessLabInstantBlur.
  ///
  /// In en, this message translates to:
  /// **'Instant'**
  String get smoothnessLabInstantBlur;

  /// No description provided for @smoothnessLabTiming.
  ///
  /// In en, this message translates to:
  /// **'Card opening and closing'**
  String get smoothnessLabTiming;

  /// No description provided for @smoothnessLabDetailLoading.
  ///
  /// In en, this message translates to:
  /// **'Detail loading'**
  String get smoothnessLabDetailLoading;

  /// No description provided for @smoothnessLabMeasurements.
  ///
  /// In en, this message translates to:
  /// **'Measurements'**
  String get smoothnessLabMeasurements;

  /// No description provided for @smoothnessLabTitle.
  ///
  /// In en, this message translates to:
  /// **'Developer Lab'**
  String get smoothnessLabTitle;

  /// No description provided for @smoothnessLabTemporary.
  ///
  /// In en, this message translates to:
  /// **'Temporary'**
  String get smoothnessLabTemporary;

  /// No description provided for @smoothnessLabDefault.
  ///
  /// In en, this message translates to:
  /// **'Default'**
  String get smoothnessLabDefault;

  /// No description provided for @smoothnessLabCustom.
  ///
  /// In en, this message translates to:
  /// **'Custom'**
  String get smoothnessLabCustom;

  /// No description provided for @smoothnessLabInfo.
  ///
  /// In en, this message translates to:
  /// **'Developer tools for testing detail rendering, scrolling and page transitions.'**
  String get smoothnessLabInfo;

  /// No description provided for @smoothnessLabDepthTitle.
  ///
  /// In en, this message translates to:
  /// **'Background depth effect'**
  String get smoothnessLabDepthTitle;

  /// No description provided for @smoothnessLabDepthSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Scale and round the page behind the detail panel'**
  String get smoothnessLabDepthSubtitle;

  /// No description provided for @smoothnessLabBlurTitle.
  ///
  /// In en, this message translates to:
  /// **'Background blur'**
  String get smoothnessLabBlurTitle;

  /// No description provided for @smoothnessLabBlurSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Blur the visible area above the panel'**
  String get smoothnessLabBlurSubtitle;

  /// No description provided for @smoothnessLabOpenDuration.
  ///
  /// In en, this message translates to:
  /// **'Opening duration'**
  String get smoothnessLabOpenDuration;

  /// No description provided for @smoothnessLabCloseDuration.
  ///
  /// In en, this message translates to:
  /// **'Closing duration'**
  String get smoothnessLabCloseDuration;

  /// No description provided for @smoothnessLabDurationMs.
  ///
  /// In en, this message translates to:
  /// **'{ms} ms'**
  String smoothnessLabDurationMs(String ms);

  /// No description provided for @smoothnessLabDefaultValue.
  ///
  /// In en, this message translates to:
  /// **'Default: {value}'**
  String smoothnessLabDefaultValue(String value);

  /// No description provided for @smoothnessLabCurveTitle.
  ///
  /// In en, this message translates to:
  /// **'Animation style'**
  String get smoothnessLabCurveTitle;

  /// No description provided for @smoothnessLabCurveCurrent.
  ///
  /// In en, this message translates to:
  /// **'Default'**
  String get smoothnessLabCurveCurrent;

  /// No description provided for @smoothnessLabCurveFasterStart.
  ///
  /// In en, this message translates to:
  /// **'Faster start'**
  String get smoothnessLabCurveFasterStart;

  /// No description provided for @smoothnessLabCurveSofterEnd.
  ///
  /// In en, this message translates to:
  /// **'Softer end'**
  String get smoothnessLabCurveSofterEnd;

  /// No description provided for @smoothnessLabCurveCurrentDesc.
  ///
  /// In en, this message translates to:
  /// **'A balanced motion that slows naturally at the end.'**
  String get smoothnessLabCurveCurrentDesc;

  /// No description provided for @smoothnessLabCurveFasterStartDesc.
  ///
  /// In en, this message translates to:
  /// **'The card starts moving faster as soon as you tap it.'**
  String get smoothnessLabCurveFasterStartDesc;

  /// No description provided for @smoothnessLabCurveSofterEndDesc.
  ///
  /// In en, this message translates to:
  /// **'The card settles more gently near the end.'**
  String get smoothnessLabCurveSofterEndDesc;

  /// No description provided for @smoothnessLabLoadTitle.
  ///
  /// In en, this message translates to:
  /// **'Detail loading'**
  String get smoothnessLabLoadTitle;

  /// No description provided for @smoothnessLabLoadImmediate.
  ///
  /// In en, this message translates to:
  /// **'Current'**
  String get smoothnessLabLoadImmediate;

  /// No description provided for @smoothnessLabLoadDeferred.
  ///
  /// In en, this message translates to:
  /// **'After animation'**
  String get smoothnessLabLoadDeferred;

  /// No description provided for @smoothnessLabLoadImmediateDesc.
  ///
  /// In en, this message translates to:
  /// **'Current behavior: builds the full detail body on the first frame.'**
  String get smoothnessLabLoadImmediateDesc;

  /// No description provided for @smoothnessLabLoadDeferredDesc.
  ///
  /// In en, this message translates to:
  /// **'Shows the frame and actions immediately, then builds heavy content after the opening animation finishes.'**
  String get smoothnessLabLoadDeferredDesc;

  /// No description provided for @smoothnessLabReset.
  ///
  /// In en, this message translates to:
  /// **'Reset motion settings'**
  String get smoothnessLabReset;

  /// No description provided for @smoothnessLabResetDone.
  ///
  /// In en, this message translates to:
  /// **'Motion settings reset to defaults'**
  String get smoothnessLabResetDone;

  /// No description provided for @cardLabTitle.
  ///
  /// In en, this message translates to:
  /// **'Card appearance'**
  String get cardLabTitle;

  /// No description provided for @cardLabDescription.
  ///
  /// In en, this message translates to:
  /// **'Customize list and grid cards. Changes are visible immediately in the previews.'**
  String get cardLabDescription;

  /// No description provided for @cardLabBorder.
  ///
  /// In en, this message translates to:
  /// **'Card border'**
  String get cardLabBorder;

  /// No description provided for @cardLabGradient.
  ///
  /// In en, this message translates to:
  /// **'Gradient fill'**
  String get cardLabGradient;

  /// No description provided for @cardLabIntensity.
  ///
  /// In en, this message translates to:
  /// **'Color intensity'**
  String get cardLabIntensity;

  /// No description provided for @cardLabRadius.
  ///
  /// In en, this message translates to:
  /// **'Corner radius'**
  String get cardLabRadius;

  /// No description provided for @cardLabReset.
  ///
  /// In en, this message translates to:
  /// **'Reset card appearance'**
  String get cardLabReset;

  /// No description provided for @cardLabDefaultRadius.
  ///
  /// In en, this message translates to:
  /// **'Original for each view'**
  String get cardLabDefaultRadius;

  /// No description provided for @cardLabGridMedia.
  ///
  /// In en, this message translates to:
  /// **'Photos keep their original colors. Selection outlines remain visible.'**
  String get cardLabGridMedia;

  /// No description provided for @smoothnessLabMeasure.
  ///
  /// In en, this message translates to:
  /// **'Measure lag'**
  String get smoothnessLabMeasure;

  /// No description provided for @smoothnessLabMeasureHint.
  ///
  /// In en, this message translates to:
  /// **'The selected depth and blur settings run first. To measure a cold opening, force-stop and relaunch Nex, then come here before opening any notes or folders. Leave Home untouched in the foreground for about 30 seconds as it opens and closes a text note. No settings or notes are changed.'**
  String get smoothnessLabMeasureHint;

  /// No description provided for @smoothnessLabMeasureUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Add a text note without a reminder to Home and enable normal motion and contrast before measuring.'**
  String get smoothnessLabMeasureUnavailable;

  /// No description provided for @smoothnessLabMeasureInterrupted.
  ///
  /// In en, this message translates to:
  /// **'Measurement interrupted. Return to the lab and try again.'**
  String get smoothnessLabMeasureInterrupted;

  /// No description provided for @smoothnessLabScrollTitle.
  ///
  /// In en, this message translates to:
  /// **'Measure scrolling'**
  String get smoothnessLabScrollTitle;

  /// No description provided for @smoothnessLabScrollHint.
  ///
  /// In en, this message translates to:
  /// **'Automatically scrolls down and up on Home, comparing Landscape on and off over the same distance. Keep the app in front and do not touch the screen.'**
  String get smoothnessLabScrollHint;

  /// No description provided for @smoothnessLabPagesTitle.
  ///
  /// In en, this message translates to:
  /// **'Measure page transitions'**
  String get smoothnessLabPagesTitle;

  /// No description provided for @smoothnessLabPagesHint.
  ///
  /// In en, this message translates to:
  /// **'Automatically opens Settings, Library and Plan and returns Home, with Landscape on and off. Keep the app in front and do not touch the screen.'**
  String get smoothnessLabPagesHint;

  /// No description provided for @smoothnessLabMotionUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Open Home with normal motion and contrast, without search or selection.'**
  String get smoothnessLabMotionUnavailable;

  /// No description provided for @smoothnessLabScrollUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Home needs more scrollable content to compare the two Landscape settings.'**
  String get smoothnessLabScrollUnavailable;

  /// No description provided for @smoothnessLabDisplayTitle.
  ///
  /// In en, this message translates to:
  /// **'Display & VSync diagnostics'**
  String get smoothnessLabDisplayTitle;

  /// No description provided for @smoothnessLabDisplayRefresh.
  ///
  /// In en, this message translates to:
  /// **'Refresh display info'**
  String get smoothnessLabDisplayRefresh;

  /// No description provided for @smoothnessLabDisplayUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Native Android display telemetry is unavailable on this platform.'**
  String get smoothnessLabDisplayUnavailable;

  /// No description provided for @smoothnessLabChoreographerTitle.
  ///
  /// In en, this message translates to:
  /// **'Probe Choreographer'**
  String get smoothnessLabChoreographerTitle;

  /// No description provided for @smoothnessLabChoreographerRunning.
  ///
  /// In en, this message translates to:
  /// **'Probing VSync callbacks…'**
  String get smoothnessLabChoreographerRunning;

  /// No description provided for @smoothnessLabChoreographerHint.
  ///
  /// In en, this message translates to:
  /// **'Measures live Android Choreographer callback delivery while idle to separate VSync pacing from UI/raster load.'**
  String get smoothnessLabChoreographerHint;

  /// No description provided for @smoothnessLabChoreographerUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Native Choreographer probe is only available on Android.'**
  String get smoothnessLabChoreographerUnavailable;

  /// No description provided for @smoothnessLabMinimalBenchTitle.
  ///
  /// In en, this message translates to:
  /// **'Minimal animation benchmark'**
  String get smoothnessLabMinimalBenchTitle;

  /// No description provided for @smoothnessLabMinimalBenchHint.
  ///
  /// In en, this message translates to:
  /// **'Runs a trivial single-rect animation with no cards, glass or blur, pairing Flutter frame timings with native Choreographer readings.'**
  String get smoothnessLabMinimalBenchHint;

  /// No description provided for @smoothnessLabMinimalBenchRun.
  ///
  /// In en, this message translates to:
  /// **'Run benchmark'**
  String get smoothnessLabMinimalBenchRun;

  /// No description provided for @smoothnessLabMinimalBenchRunning.
  ///
  /// In en, this message translates to:
  /// **'Running minimal benchmark…'**
  String get smoothnessLabMinimalBenchRunning;

  /// No description provided for @smoothnessLabMinimalBenchReducedMotion.
  ///
  /// In en, this message translates to:
  /// **'Enable normal animations to run the minimal animation benchmark.'**
  String get smoothnessLabMinimalBenchReducedMotion;

  /// No description provided for @smoothnessLabMinimalBenchVisualLabel.
  ///
  /// In en, this message translates to:
  /// **'Minimal animation benchmark indicator'**
  String get smoothnessLabMinimalBenchVisualLabel;

  /// No description provided for @calendarSecondaryTitle.
  ///
  /// In en, this message translates to:
  /// **'Show secondary date'**
  String get calendarSecondaryTitle;

  /// No description provided for @calendarSecondarySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Show the matching Gregorian or Persian date softly beside the primary date in Plan'**
  String get calendarSecondarySubtitle;

  /// No description provided for @plannerViewFlow.
  ///
  /// In en, this message translates to:
  /// **'Flow'**
  String get plannerViewFlow;

  /// No description provided for @plannerViewTimeline.
  ///
  /// In en, this message translates to:
  /// **'Timeline'**
  String get plannerViewTimeline;

  /// No description provided for @plannerNextUp.
  ///
  /// In en, this message translates to:
  /// **'Up next'**
  String get plannerNextUp;

  /// No description provided for @plannerNowLabel.
  ///
  /// In en, this message translates to:
  /// **'Now'**
  String get plannerNowLabel;

  /// No description provided for @plannerAllClear.
  ///
  /// In en, this message translates to:
  /// **'All clear'**
  String get plannerAllClear;

  /// No description provided for @plannerNoTimedItems.
  ///
  /// In en, this message translates to:
  /// **'No timed items left today'**
  String get plannerNoTimedItems;

  /// No description provided for @plannerLoadFree.
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get plannerLoadFree;

  /// No description provided for @plannerLoadLight.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get plannerLoadLight;

  /// No description provided for @plannerLoadBalanced.
  ///
  /// In en, this message translates to:
  /// **'Balanced'**
  String get plannerLoadBalanced;

  /// No description provided for @plannerLoadHeavy.
  ///
  /// In en, this message translates to:
  /// **'Busy'**
  String get plannerLoadHeavy;

  /// No description provided for @plannerHoursFree.
  ///
  /// In en, this message translates to:
  /// **'{span} open'**
  String plannerHoursFree(String span);

  /// No description provided for @plannerFreeSlot.
  ///
  /// In en, this message translates to:
  /// **'{span} free'**
  String plannerFreeSlot(String span);

  /// No description provided for @plannerScheduleHere.
  ///
  /// In en, this message translates to:
  /// **'Add here'**
  String get plannerScheduleHere;

  /// No description provided for @plannerAllDayModules.
  ///
  /// In en, this message translates to:
  /// **'All-day & tools'**
  String get plannerAllDayModules;

  /// No description provided for @plannerTomorrowPeek.
  ///
  /// In en, this message translates to:
  /// **'Tomorrow'**
  String get plannerTomorrowPeek;

  /// No description provided for @plannerNextDay.
  ///
  /// In en, this message translates to:
  /// **'Next day'**
  String get plannerNextDay;

  /// No description provided for @plannerFilteredEmpty.
  ///
  /// In en, this message translates to:
  /// **'No events match your filters'**
  String get plannerFilteredEmpty;

  /// No description provided for @plannerQuietDay.
  ///
  /// In en, this message translates to:
  /// **'A quiet, open day'**
  String get plannerQuietDay;

  /// No description provided for @plannerQuietDayHint.
  ///
  /// In en, this message translates to:
  /// **'Tap + to add a reminder, recurring item, or scheduled note.'**
  String get plannerQuietDayHint;

  /// No description provided for @plannerModuleDue.
  ///
  /// In en, this message translates to:
  /// **'Tool due'**
  String get plannerModuleDue;

  /// No description provided for @plannerModulesLabel.
  ///
  /// In en, this message translates to:
  /// **'Tools'**
  String get plannerModulesLabel;

  /// No description provided for @plannerModulesRetry.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t load some tools · Retry'**
  String get plannerModulesRetry;

  /// No description provided for @plannerPrivateItem.
  ///
  /// In en, this message translates to:
  /// **'Private item'**
  String get plannerPrivateItem;

  /// No description provided for @plannerPrivateCount.
  ///
  /// In en, this message translates to:
  /// **'{count} private item(s)'**
  String plannerPrivateCount(int count);

  /// No description provided for @plannerOpenModule.
  ///
  /// In en, this message translates to:
  /// **'Open tool'**
  String get plannerOpenModule;

  /// No description provided for @plannerDueSensitiveNote.
  ///
  /// In en, this message translates to:
  /// **'Financial, health, and tool dates are excluded from bulk or automatic moves. Open the tool to update them.'**
  String get plannerDueSensitiveNote;

  /// No description provided for @plannerConflictCount.
  ///
  /// In en, this message translates to:
  /// **'{count} overlap'**
  String plannerConflictCount(int count);

  /// No description provided for @plannerConflictTitle.
  ///
  /// In en, this message translates to:
  /// **'Time overlaps'**
  String get plannerConflictTitle;

  /// No description provided for @plannerConflictSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Review overlapping plans. Nothing moves without your confirmation.'**
  String get plannerConflictSubtitle;

  /// No description provided for @plannerConflictProtected.
  ///
  /// In en, this message translates to:
  /// **'Contains a protected or tool date — update it inside its tool.'**
  String get plannerConflictProtected;

  /// No description provided for @plannerConflictSuggested.
  ///
  /// In en, this message translates to:
  /// **'Suggested slot: {when}'**
  String plannerConflictSuggested(String when);

  /// No description provided for @plannerConflictMoveAction.
  ///
  /// In en, this message translates to:
  /// **'Move to {time}'**
  String plannerConflictMoveAction(String time);

  /// No description provided for @plannerConflictMoved.
  ///
  /// In en, this message translates to:
  /// **'Moved to {when}'**
  String plannerConflictMoved(String when);

  /// No description provided for @plannerConflictNoSlot.
  ///
  /// In en, this message translates to:
  /// **'No open slot found today.'**
  String get plannerConflictNoSlot;

  /// No description provided for @plannerOverdueCount.
  ///
  /// In en, this message translates to:
  /// **'{count} overdue'**
  String plannerOverdueCount(int count);

  /// No description provided for @plannerOverdueTitle.
  ///
  /// In en, this message translates to:
  /// **'Overdue review'**
  String get plannerOverdueTitle;

  /// No description provided for @plannerOverdueSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Choose which items to bring forward. Sensitive and tool dates stay untouched.'**
  String get plannerOverdueSubtitle;

  /// No description provided for @plannerOverdueMovableHeading.
  ///
  /// In en, this message translates to:
  /// **'Can be rescheduled'**
  String get plannerOverdueMovableHeading;

  /// No description provided for @plannerOverdueProtectedHeading.
  ///
  /// In en, this message translates to:
  /// **'Protected & tool dates'**
  String get plannerOverdueProtectedHeading;

  /// No description provided for @plannerOverdueMoveSelectedToday.
  ///
  /// In en, this message translates to:
  /// **'Move selected to today'**
  String get plannerOverdueMoveSelectedToday;

  /// No description provided for @plannerOverdueMoveSelectedTomorrow.
  ///
  /// In en, this message translates to:
  /// **'Move selected to tomorrow'**
  String get plannerOverdueMoveSelectedTomorrow;

  /// No description provided for @plannerOverdueMoveConfirm.
  ///
  /// In en, this message translates to:
  /// **'Move {count} item(s) to {target}?'**
  String plannerOverdueMoveConfirm(int count, String target);

  /// No description provided for @plannerOverdueMoved.
  ///
  /// In en, this message translates to:
  /// **'Moved {count} item(s)'**
  String plannerOverdueMoved(int count);

  /// No description provided for @plannerOverdueNone.
  ///
  /// In en, this message translates to:
  /// **'Nothing overdue right now.'**
  String get plannerOverdueNone;

  /// No description provided for @plannerQuickAddTitle.
  ///
  /// In en, this message translates to:
  /// **'New plan'**
  String get plannerQuickAddTitle;

  /// No description provided for @plannerQuickAddHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. Tomorrow 5pm call Sam'**
  String get plannerQuickAddHint;

  /// No description provided for @plannerQuickAddTypeReminder.
  ///
  /// In en, this message translates to:
  /// **'Reminder'**
  String get plannerQuickAddTypeReminder;

  /// No description provided for @plannerQuickAddTypeRecurring.
  ///
  /// In en, this message translates to:
  /// **'Recurring'**
  String get plannerQuickAddTypeRecurring;

  /// No description provided for @plannerQuickAddTypeScheduled.
  ///
  /// In en, this message translates to:
  /// **'Scheduled note'**
  String get plannerQuickAddTypeScheduled;

  /// No description provided for @plannerQuickAddSubmit.
  ///
  /// In en, this message translates to:
  /// **'Add to plan'**
  String get plannerQuickAddSubmit;

  /// No description provided for @plannerQuickAddSaved.
  ///
  /// In en, this message translates to:
  /// **'Added to plan'**
  String get plannerQuickAddSaved;

  /// No description provided for @plannerQuickAddEmpty.
  ///
  /// In en, this message translates to:
  /// **'Write a short title first.'**
  String get plannerQuickAddEmpty;

  /// No description provided for @plannerQuickAddTime.
  ///
  /// In en, this message translates to:
  /// **'Time'**
  String get plannerQuickAddTime;

  /// No description provided for @plannerQuickAddDate.
  ///
  /// In en, this message translates to:
  /// **'Date'**
  String get plannerQuickAddDate;

  /// No description provided for @plannerQuickAddRepeatDaily.
  ///
  /// In en, this message translates to:
  /// **'Every day'**
  String get plannerQuickAddRepeatDaily;

  /// No description provided for @plannerQuickAddRepeatWeekly.
  ///
  /// In en, this message translates to:
  /// **'Every week'**
  String get plannerQuickAddRepeatWeekly;

  /// No description provided for @plannerQuickAddRepeatOnce.
  ///
  /// In en, this message translates to:
  /// **'Once'**
  String get plannerQuickAddRepeatOnce;

  /// No description provided for @plannerRescheduleTitle.
  ///
  /// In en, this message translates to:
  /// **'Move plan'**
  String get plannerRescheduleTitle;

  /// No description provided for @plannerReschedulePlusHour.
  ///
  /// In en, this message translates to:
  /// **'+1 hour'**
  String get plannerReschedulePlusHour;

  /// No description provided for @plannerRescheduleTonight.
  ///
  /// In en, this message translates to:
  /// **'Tonight'**
  String get plannerRescheduleTonight;

  /// No description provided for @plannerRescheduleTomorrow.
  ///
  /// In en, this message translates to:
  /// **'Tomorrow'**
  String get plannerRescheduleTomorrow;

  /// No description provided for @plannerRescheduleNextWeek.
  ///
  /// In en, this message translates to:
  /// **'Next week'**
  String get plannerRescheduleNextWeek;

  /// No description provided for @plannerRescheduleFirstFree.
  ///
  /// In en, this message translates to:
  /// **'First open slot'**
  String get plannerRescheduleFirstFree;

  /// No description provided for @plannerReschedulePick.
  ///
  /// In en, this message translates to:
  /// **'Pick date & time'**
  String get plannerReschedulePick;

  /// No description provided for @plannerRescheduleConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Confirm move'**
  String get plannerRescheduleConfirmTitle;

  /// No description provided for @plannerRescheduleConfirmBody.
  ///
  /// In en, this message translates to:
  /// **'Move “{title}” from {from} to {to}?'**
  String plannerRescheduleConfirmBody(String title, String from, String to);

  /// No description provided for @plannerMoveConfirmButton.
  ///
  /// In en, this message translates to:
  /// **'Move'**
  String get plannerMoveConfirmButton;

  /// No description provided for @plannerKeepButton.
  ///
  /// In en, this message translates to:
  /// **'Keep'**
  String get plannerKeepButton;

  /// No description provided for @plannerManageRecurring.
  ///
  /// In en, this message translates to:
  /// **'All recurring items'**
  String get plannerManageRecurring;

  /// No description provided for @plannerManageScheduled.
  ///
  /// In en, this message translates to:
  /// **'All scheduled notes'**
  String get plannerManageScheduled;

  /// No description provided for @plannerExpandCalendar.
  ///
  /// In en, this message translates to:
  /// **'Open month calendar'**
  String get plannerExpandCalendar;

  /// No description provided for @plannerNextWeekJump.
  ///
  /// In en, this message translates to:
  /// **'Next week'**
  String get plannerNextWeekJump;

  /// No description provided for @plannerMorning.
  ///
  /// In en, this message translates to:
  /// **'Morning'**
  String get plannerMorning;

  /// No description provided for @plannerAfternoon.
  ///
  /// In en, this message translates to:
  /// **'Afternoon'**
  String get plannerAfternoon;

  /// No description provided for @plannerEvening.
  ///
  /// In en, this message translates to:
  /// **'Evening'**
  String get plannerEvening;

  /// No description provided for @plannerProgressLabel.
  ///
  /// In en, this message translates to:
  /// **'{done} of {total} done'**
  String plannerProgressLabel(int done, int total);

  /// No description provided for @plannerDurationMin.
  ///
  /// In en, this message translates to:
  /// **'{minutes} min'**
  String plannerDurationMin(int minutes);

  /// No description provided for @plannerActionDone.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get plannerActionDone;

  /// No description provided for @plannerActionReview.
  ///
  /// In en, this message translates to:
  /// **'Review'**
  String get plannerActionReview;

  /// No description provided for @plannerActionMove.
  ///
  /// In en, this message translates to:
  /// **'Move'**
  String get plannerActionMove;

  /// No description provided for @plannerJumpToToday.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get plannerJumpToToday;

  /// No description provided for @plannerOpenItem.
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get plannerOpenItem;

  /// No description provided for @plannerQuickAddRepeatMonthly.
  ///
  /// In en, this message translates to:
  /// **'Every month'**
  String get plannerQuickAddRepeatMonthly;

  /// No description provided for @plannerQuickAddFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not save this plan. Please try again.'**
  String get plannerQuickAddFailed;

  /// No description provided for @plannerOverdueSkipped.
  ///
  /// In en, this message translates to:
  /// **'{moved} moved; {skipped} stayed (no open slot or changed)'**
  String plannerOverdueSkipped(int moved, int skipped);

  /// No description provided for @plannerMoveConflictChanged.
  ///
  /// In en, this message translates to:
  /// **'This item changed or is no longer available. Refreshed.'**
  String get plannerMoveConflictChanged;

  /// No description provided for @plannerDoneOpens.
  ///
  /// In en, this message translates to:
  /// **'Done opens {time}'**
  String plannerDoneOpens(String time);

  /// No description provided for @plannerRecurringUpdated.
  ///
  /// In en, this message translates to:
  /// **'Recurring item updated'**
  String get plannerRecurringUpdated;

  /// No description provided for @plannerUndoUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Could not undo because this item changed or its previous time has passed.'**
  String get plannerUndoUnavailable;

  /// No description provided for @noteCardCover.
  ///
  /// In en, this message translates to:
  /// **'Cover'**
  String get noteCardCover;

  /// No description provided for @noteCardCoverRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove cover'**
  String get noteCardCoverRemove;

  /// No description provided for @noteCardCoverBackground.
  ///
  /// In en, this message translates to:
  /// **'Cover color'**
  String get noteCardCoverBackground;

  /// No description provided for @noteCardCoverText.
  ///
  /// In en, this message translates to:
  /// **'Cover text (optional)'**
  String get noteCardCoverText;

  /// No description provided for @noteCardCoverTextColor.
  ///
  /// In en, this message translates to:
  /// **'Text color'**
  String get noteCardCoverTextColor;

  /// No description provided for @noteCardCoverFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not save the card cover. Try again.'**
  String get noteCardCoverFailed;

  /// No description provided for @assistantConfirmAppend.
  ///
  /// In en, this message translates to:
  /// **'Append this to the note?'**
  String get assistantConfirmAppend;

  /// No description provided for @assistantConfirmCaption.
  ///
  /// In en, this message translates to:
  /// **'Set this note\'s caption?'**
  String get assistantConfirmCaption;

  /// No description provided for @assistantConfirmClearCaption.
  ///
  /// In en, this message translates to:
  /// **'Remove this note\'s caption?'**
  String get assistantConfirmClearCaption;

  /// No description provided for @assistantConfirmEmoji.
  ///
  /// In en, this message translates to:
  /// **'React to this note with {emoji}?'**
  String assistantConfirmEmoji(String emoji);

  /// No description provided for @assistantConfirmClearEmoji.
  ///
  /// In en, this message translates to:
  /// **'Remove the reaction from this note?'**
  String get assistantConfirmClearEmoji;

  /// No description provided for @assistantConfirmArchive.
  ///
  /// In en, this message translates to:
  /// **'Move this note to Archive?'**
  String get assistantConfirmArchive;

  /// No description provided for @assistantConfirmArchiveUntil.
  ///
  /// In en, this message translates to:
  /// **'Move this note to Archive until {when}?'**
  String assistantConfirmArchiveUntil(String when);

  /// No description provided for @assistantConfirmUnarchive.
  ///
  /// In en, this message translates to:
  /// **'Bring this note back from Archive?'**
  String get assistantConfirmUnarchive;

  /// No description provided for @assistantConfirmSchedule.
  ///
  /// In en, this message translates to:
  /// **'Schedule this note for {when}?'**
  String assistantConfirmSchedule(String when);

  /// No description provided for @assistantConfirmCreateScheduled.
  ///
  /// In en, this message translates to:
  /// **'Schedule a new note for {when}?'**
  String assistantConfirmCreateScheduled(String when);

  /// No description provided for @assistantConfirmSendNow.
  ///
  /// In en, this message translates to:
  /// **'Deliver this scheduled note now?'**
  String get assistantConfirmSendNow;

  /// No description provided for @assistantConfirmDiscardScheduled.
  ///
  /// In en, this message translates to:
  /// **'Move this scheduled note to Recently Deleted?'**
  String get assistantConfirmDiscardScheduled;

  /// No description provided for @assistantScheduleSideEffectNote.
  ///
  /// In en, this message translates to:
  /// **'Scheduling removes this note\'s pin and reminder.'**
  String get assistantScheduleSideEffectNote;

  /// No description provided for @assistantConfirmFolder.
  ///
  /// In en, this message translates to:
  /// **'Move this note into folder “{folder}”?'**
  String assistantConfirmFolder(String folder);

  /// No description provided for @assistantConfirmCreateFolder.
  ///
  /// In en, this message translates to:
  /// **'Create folder “{folder}” and put this note in it?'**
  String assistantConfirmCreateFolder(String folder);

  /// No description provided for @assistantConfirmUnfolder.
  ///
  /// In en, this message translates to:
  /// **'Take this note out of its folder?'**
  String get assistantConfirmUnfolder;

  /// No description provided for @assistantConfirmRenameFolder.
  ///
  /// In en, this message translates to:
  /// **'Rename folder “{from}” to “{to}”?'**
  String assistantConfirmRenameFolder(String from, String to);

  /// No description provided for @assistantConfirmPinFolder.
  ///
  /// In en, this message translates to:
  /// **'Pin folder “{folder}”?'**
  String assistantConfirmPinFolder(String folder);

  /// No description provided for @assistantConfirmUnpinFolder.
  ///
  /// In en, this message translates to:
  /// **'Unpin folder “{folder}”?'**
  String assistantConfirmUnpinFolder(String folder);

  /// No description provided for @assistantConfirmDeleteFolderKeep.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{Delete empty folder “{folder}”?} =1{Delete folder “{folder}” and keep its 1 note on Home?} other{Delete folder “{folder}” and keep its {count} notes on Home?}}'**
  String assistantConfirmDeleteFolderKeep(String folder, int count);

  /// No description provided for @assistantConfirmDeleteFolderTrash.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{Delete empty folder “{folder}”?} =1{Delete folder “{folder}” and move its 1 note to Recently Deleted?} other{Delete folder “{folder}” and move its {count} notes to Recently Deleted?}}'**
  String assistantConfirmDeleteFolderTrash(String folder, int count);

  /// No description provided for @assistantConfirmThreadRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove these notes from thread “{name}”?'**
  String assistantConfirmThreadRemove(String name);

  /// No description provided for @assistantConfirmThreadRename.
  ///
  /// In en, this message translates to:
  /// **'Rename thread “{from}” to “{to}”?'**
  String assistantConfirmThreadRename(String from, String to);

  /// No description provided for @assistantConfirmThreadDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete thread “{name}”? Your notes stay.'**
  String assistantConfirmThreadDelete(String name);

  /// No description provided for @assistantConfirmDeleteTag.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{Delete unused tag #{tag}?} =1{Delete tag #{tag} from 1 note?} other{Delete tag #{tag} from {count} notes?}}'**
  String assistantConfirmDeleteTag(String tag, int count);

  /// No description provided for @assistantConfirmMergeTag.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{Merge empty tag #{from} into #{into}?} =1{Merge tag #{from} (1 note) into #{into}?} other{Merge tag #{from} ({count} notes) into #{into}?}}'**
  String assistantConfirmMergeTag(String from, String into, int count);

  /// No description provided for @assistantConfirmCommitmentSkip.
  ///
  /// In en, this message translates to:
  /// **'Skip the next occurrence of “{name}”?'**
  String assistantConfirmCommitmentSkip(String name);

  /// No description provided for @assistantConfirmCommitmentSnooze.
  ///
  /// In en, this message translates to:
  /// **'Snooze “{name}” until {when}?'**
  String assistantConfirmCommitmentSnooze(String name, String when);

  /// No description provided for @assistantConfirmCommitmentPause.
  ///
  /// In en, this message translates to:
  /// **'Pause recurring item “{name}”?'**
  String assistantConfirmCommitmentPause(String name);

  /// No description provided for @assistantConfirmCommitmentResume.
  ///
  /// In en, this message translates to:
  /// **'Resume recurring item “{name}”?'**
  String assistantConfirmCommitmentResume(String name);

  /// No description provided for @assistantConfirmSearchFolder.
  ///
  /// In en, this message translates to:
  /// **'Read the notes in folder “{folder}” for this answer?'**
  String assistantConfirmSearchFolder(String folder);

  /// No description provided for @assistantConfirmFolders.
  ///
  /// In en, this message translates to:
  /// **'Read your Home folders for this answer?'**
  String get assistantConfirmFolders;

  /// No description provided for @assistantConfirmArchived.
  ///
  /// In en, this message translates to:
  /// **'Read your archived notes for this answer?'**
  String get assistantConfirmArchived;

  /// No description provided for @assistantConfirmScheduled.
  ///
  /// In en, this message translates to:
  /// **'Read your scheduled notes for this answer?'**
  String get assistantConfirmScheduled;

  /// No description provided for @assistantActionCardDismissLine.
  ///
  /// In en, this message translates to:
  /// **'Remove this action'**
  String get assistantActionCardDismissLine;

  /// No description provided for @assistantCreateWithFolder.
  ///
  /// In en, this message translates to:
  /// **'In folder “{folder}”'**
  String assistantCreateWithFolder(String folder);

  /// No description provided for @assistantReminderClearsHint.
  ///
  /// In en, this message translates to:
  /// **'Removed when done'**
  String get assistantReminderClearsHint;

  /// No description provided for @assistantArchivedReadOnly.
  ///
  /// In en, this message translates to:
  /// **'Archived notes are read-only. Bring the note back from Archive first.'**
  String get assistantArchivedReadOnly;

  /// No description provided for @assistantPinLimitReached.
  ///
  /// In en, this message translates to:
  /// **'You can pin up to 5 notes. Unpin one first.'**
  String get assistantPinLimitReached;

  /// No description provided for @assistantCommitmentPaused.
  ///
  /// In en, this message translates to:
  /// **'This recurring item is paused. Resume it before marking it done.'**
  String get assistantCommitmentPaused;

  /// No description provided for @assistantCommitmentNotYet.
  ///
  /// In en, this message translates to:
  /// **'This recurring item can be marked done starting {when}.'**
  String assistantCommitmentNotYet(String when);

  /// No description provided for @assistantSettingValueRefused.
  ///
  /// In en, this message translates to:
  /// **'That setting value isn\'t supported.'**
  String get assistantSettingValueRefused;

  /// No description provided for @assistantEmptyNoteRefused.
  ///
  /// In en, this message translates to:
  /// **'There\'s no text to save for that action.'**
  String get assistantEmptyNoteRefused;

  /// No description provided for @assistantScheduleNotAllowed.
  ///
  /// In en, this message translates to:
  /// **'Only plain text notes without attachments can be scheduled.'**
  String get assistantScheduleNotAllowed;

  /// No description provided for @assistantCaptionOnlyMedia.
  ///
  /// In en, this message translates to:
  /// **'Captions apply only to link, photo, voice, and file notes.'**
  String get assistantCaptionOnlyMedia;

  /// No description provided for @assistantActionUndone.
  ///
  /// In en, this message translates to:
  /// **'Undone.'**
  String get assistantActionUndone;

  /// No description provided for @assistantUndoUnavailable.
  ///
  /// In en, this message translates to:
  /// **'That action could not be undone.'**
  String get assistantUndoUnavailable;

  /// No description provided for @assistantLookupFolders.
  ///
  /// In en, this message translates to:
  /// **'Checking folders'**
  String get assistantLookupFolders;

  /// No description provided for @assistantLookupArchived.
  ///
  /// In en, this message translates to:
  /// **'Checking Archive'**
  String get assistantLookupArchived;

  /// No description provided for @assistantLookupScheduled.
  ///
  /// In en, this message translates to:
  /// **'Checking scheduled notes'**
  String get assistantLookupScheduled;

  /// No description provided for @assistantLookupFolder.
  ///
  /// In en, this message translates to:
  /// **'Reading folder “{folder}”'**
  String assistantLookupFolder(String folder);

  /// No description provided for @assistantSettingSolarCalendar.
  ///
  /// In en, this message translates to:
  /// **'Solar Hijri calendar'**
  String get assistantSettingSolarCalendar;

  /// No description provided for @assistantSettingSecondaryCalendar.
  ///
  /// In en, this message translates to:
  /// **'Secondary calendar'**
  String get assistantSettingSecondaryCalendar;

  /// No description provided for @assistantSettingShowToolDates.
  ///
  /// In en, this message translates to:
  /// **'Tool dates on Home'**
  String get assistantSettingShowToolDates;

  /// No description provided for @assistantSettingShowTips.
  ///
  /// In en, this message translates to:
  /// **'Tips on Home'**
  String get assistantSettingShowTips;

  /// No description provided for @assistantSettingTimelineGrid.
  ///
  /// In en, this message translates to:
  /// **'Grid view'**
  String get assistantSettingTimelineGrid;

  /// No description provided for @assistantSettingTimelineArrange.
  ///
  /// In en, this message translates to:
  /// **'Home grouping'**
  String get assistantSettingTimelineArrange;

  /// No description provided for @assistantSettingCardDensity.
  ///
  /// In en, this message translates to:
  /// **'Card density'**
  String get assistantSettingCardDensity;

  /// No description provided for @assistantSettingDailyNudgeMemories.
  ///
  /// In en, this message translates to:
  /// **'Memories in daily nudge'**
  String get assistantSettingDailyNudgeMemories;

  /// No description provided for @assistantSettingEnterSubmitsCapture.
  ///
  /// In en, this message translates to:
  /// **'Enter submits capture'**
  String get assistantSettingEnterSubmitsCapture;

  /// No description provided for @assistantSettingEditPhotoBeforeCapture.
  ///
  /// In en, this message translates to:
  /// **'Edit photo before saving'**
  String get assistantSettingEditPhotoBeforeCapture;

  /// No description provided for @assistantSettingThreadSuggestions.
  ///
  /// In en, this message translates to:
  /// **'Thread suggestions'**
  String get assistantSettingThreadSuggestions;

  /// No description provided for @assistantSettingBriefStyle.
  ///
  /// In en, this message translates to:
  /// **'Recap style'**
  String get assistantSettingBriefStyle;

  /// No description provided for @assistantSettingBriefLength.
  ///
  /// In en, this message translates to:
  /// **'Recap length'**
  String get assistantSettingBriefLength;

  /// No description provided for @assistantSettingResponseStyle.
  ///
  /// In en, this message translates to:
  /// **'Response style'**
  String get assistantSettingResponseStyle;

  /// No description provided for @assistantSettingAnswerLength.
  ///
  /// In en, this message translates to:
  /// **'Answer length'**
  String get assistantSettingAnswerLength;

  /// No description provided for @assistantSettingCreativity.
  ///
  /// In en, this message translates to:
  /// **'Creativity'**
  String get assistantSettingCreativity;

  /// No description provided for @assistantSettingNotesOnly.
  ///
  /// In en, this message translates to:
  /// **'Stay inside notes'**
  String get assistantSettingNotesOnly;

  /// No description provided for @assistantSettingArrangeTime.
  ///
  /// In en, this message translates to:
  /// **'By date'**
  String get assistantSettingArrangeTime;

  /// No description provided for @assistantSettingArrangeType.
  ///
  /// In en, this message translates to:
  /// **'By type'**
  String get assistantSettingArrangeType;

  /// No description provided for @assistantSettingArrangeTag.
  ///
  /// In en, this message translates to:
  /// **'By tag'**
  String get assistantSettingArrangeTag;

  /// No description provided for @assistantSettingDensityCompact.
  ///
  /// In en, this message translates to:
  /// **'Compact'**
  String get assistantSettingDensityCompact;

  /// No description provided for @assistantSettingDensityStandard.
  ///
  /// In en, this message translates to:
  /// **'Standard'**
  String get assistantSettingDensityStandard;

  /// No description provided for @assistantSettingDensityReadable.
  ///
  /// In en, this message translates to:
  /// **'Readable'**
  String get assistantSettingDensityReadable;

  /// No description provided for @assistantSettingBriefAssistant.
  ///
  /// In en, this message translates to:
  /// **'Assistant'**
  String get assistantSettingBriefAssistant;

  /// No description provided for @assistantSettingBriefBlended.
  ///
  /// In en, this message translates to:
  /// **'Blended'**
  String get assistantSettingBriefBlended;

  /// No description provided for @assistantSettingBriefReport.
  ///
  /// In en, this message translates to:
  /// **'Report'**
  String get assistantSettingBriefReport;

  /// No description provided for @assistantSettingBriefPlanner.
  ///
  /// In en, this message translates to:
  /// **'Planner'**
  String get assistantSettingBriefPlanner;

  /// No description provided for @assistantSettingBriefShort.
  ///
  /// In en, this message translates to:
  /// **'Short'**
  String get assistantSettingBriefShort;

  /// No description provided for @assistantSettingBriefMedium.
  ///
  /// In en, this message translates to:
  /// **'Medium'**
  String get assistantSettingBriefMedium;

  /// No description provided for @assistantSettingBriefLong.
  ///
  /// In en, this message translates to:
  /// **'Long'**
  String get assistantSettingBriefLong;

  /// No description provided for @assistantNewChat.
  ///
  /// In en, this message translates to:
  /// **'New conversation'**
  String get assistantNewChat;

  /// No description provided for @assistantSaveAsNote.
  ///
  /// In en, this message translates to:
  /// **'Save as note'**
  String get assistantSaveAsNote;

  /// No description provided for @assistantSavedAsNote.
  ///
  /// In en, this message translates to:
  /// **'Saved as a note.'**
  String get assistantSavedAsNote;

  /// No description provided for @assistantRegenerate.
  ///
  /// In en, this message translates to:
  /// **'Regenerate'**
  String get assistantRegenerate;

  /// No description provided for @assistantSearchHistoryHint.
  ///
  /// In en, this message translates to:
  /// **'Search conversations…'**
  String get assistantSearchHistoryHint;

  /// No description provided for @assistantContextNoneNote.
  ///
  /// In en, this message translates to:
  /// **'Recent notes won\'t be sent automatically, though notes matching your question may still be searched.'**
  String get assistantContextNoneNote;

  /// No description provided for @assistantMemoryShortcut.
  ///
  /// In en, this message translates to:
  /// **'Memory'**
  String get assistantMemoryShortcut;

  /// No description provided for @assistantMemoryShortcutSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Manage your optional personal introduction'**
  String get assistantMemoryShortcutSubtitle;

  /// No description provided for @assistantPermissionsGroup.
  ///
  /// In en, this message translates to:
  /// **'Permissions'**
  String get assistantPermissionsGroup;

  /// No description provided for @assistantPermissionsReadTitle.
  ///
  /// In en, this message translates to:
  /// **'What runs automatically'**
  String get assistantPermissionsReadTitle;

  /// No description provided for @assistantPermissionsReadSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Searching notes and reading tags, folders, or threads when asked.'**
  String get assistantPermissionsReadSubtitle;

  /// No description provided for @assistantPermissionsWriteTitle.
  ///
  /// In en, this message translates to:
  /// **'What waits for your confirmation'**
  String get assistantPermissionsWriteTitle;

  /// No description provided for @assistantPermissionsWriteSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Reading Archive, scheduled notes, recurring items, or Trash, and every note creation, edit, caption, reaction, move, archive, schedule, delete, and setting change. Reversible actions include Undo.'**
  String get assistantPermissionsWriteSubtitle;

  /// No description provided for @assistantPromptChecklistNext.
  ///
  /// In en, this message translates to:
  /// **'What\'s left to do here?'**
  String get assistantPromptChecklistNext;

  /// No description provided for @assistantPromptChecklistSummarize.
  ///
  /// In en, this message translates to:
  /// **'Group the unchecked items'**
  String get assistantPromptChecklistSummarize;

  /// No description provided for @assistantPromptNoteSummarize.
  ///
  /// In en, this message translates to:
  /// **'Summarize this note briefly'**
  String get assistantPromptNoteSummarize;

  /// No description provided for @assistantPromptNoteTasks.
  ///
  /// In en, this message translates to:
  /// **'List any action items here'**
  String get assistantPromptNoteTasks;

  /// No description provided for @assistantPromptScopeSummarize.
  ///
  /// In en, this message translates to:
  /// **'Summarize these notes'**
  String get assistantPromptScopeSummarize;

  /// No description provided for @assistantPromptScopeCommon.
  ///
  /// In en, this message translates to:
  /// **'What themes appear across these?'**
  String get assistantPromptScopeCommon;

  /// No description provided for @assistantProviderOnDevice.
  ///
  /// In en, this message translates to:
  /// **'On-device'**
  String get assistantProviderOnDevice;

  /// No description provided for @assistantToChecklistTextOnly.
  ///
  /// In en, this message translates to:
  /// **'Only plain text notes can be turned into checklists.'**
  String get assistantToChecklistTextOnly;

  /// No description provided for @assistantMergeIncompatibleType.
  ///
  /// In en, this message translates to:
  /// **'Only plain text notes (or checklists together) can be merged without losing links or media.'**
  String get assistantMergeIncompatibleType;

  /// No description provided for @assistantMergeConflictingReminders.
  ///
  /// In en, this message translates to:
  /// **'These notes have different active reminders. Clear or align them before merging.'**
  String get assistantMergeConflictingReminders;

  /// No description provided for @assistantCheckingImpact.
  ///
  /// In en, this message translates to:
  /// **'Checking affected items…'**
  String get assistantCheckingImpact;

  /// No description provided for @assistantImpactLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not check affected items. Cancel or try again.'**
  String get assistantImpactLoadFailed;

  /// No description provided for @assistantImpactChanged.
  ///
  /// In en, this message translates to:
  /// **'Affected items changed before confirmation. Ask again to review the updated count.'**
  String get assistantImpactChanged;

  /// No description provided for @assistantTargetMissing.
  ///
  /// In en, this message translates to:
  /// **'That folder or tag is no longer available or is ambiguous.'**
  String get assistantTargetMissing;

  /// No description provided for @assistantUndoPartial.
  ///
  /// In en, this message translates to:
  /// **'{undone} of {total} changes were undone. Some items changed since.'**
  String assistantUndoPartial(int undone, int total);

  /// No description provided for @briefHabitsTitle.
  ///
  /// In en, this message translates to:
  /// **'Use habits in the recap'**
  String get briefHabitsTitle;

  /// No description provided for @briefHabitsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Include relevant goals, progress and short statistics. Habit reminders stay separate. No notes or raw history are sent.'**
  String get briefHabitsSubtitle;

  /// No description provided for @briefUnlimitedTitle.
  ///
  /// In en, this message translates to:
  /// **'No token limit'**
  String get briefUnlimitedTitle;

  /// No description provided for @briefUnlimitedSubtitle.
  ///
  /// In en, this message translates to:
  /// **'For models that think before answering and come back empty under the usual limit. The recap refreshes many times a day, so token use can rise a lot.'**
  String get briefUnlimitedSubtitle;

  /// No description provided for @briefUnlimitedDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'Remove the token limit?'**
  String get briefUnlimitedDialogTitle;

  /// No description provided for @briefUnlimitedDialogBody.
  ///
  /// In en, this message translates to:
  /// **'Each refresh of the recap and the greeting may then use as many tokens as your model allows. They refresh several times a day, so with a paid provider your costs can grow quickly. Turn this on only if your model returns an empty recap under the normal limit.'**
  String get briefUnlimitedDialogBody;

  /// No description provided for @briefUnlimitedDialogConfirm.
  ///
  /// In en, this message translates to:
  /// **'Remove the limit'**
  String get briefUnlimitedDialogConfirm;

  /// No description provided for @briefLengthShortAbout.
  ///
  /// In en, this message translates to:
  /// **'Instant triage: up to 2 short lines, 3-day horizon, lowest token use.'**
  String get briefLengthShortAbout;

  /// No description provided for @briefLengthMediumAbout.
  ///
  /// In en, this message translates to:
  /// **'Balanced overview: up to 4 lines, 7-day horizon, active topics and one insight.'**
  String get briefLengthMediumAbout;

  /// No description provided for @briefLengthLongAbout.
  ///
  /// In en, this message translates to:
  /// **'Deep briefing: up to 8 detailed lines, 14-day horizon, themes, connections and next steps.'**
  String get briefLengthLongAbout;

  /// No description provided for @nudgePreviewTitle.
  ///
  /// In en, this message translates to:
  /// **'Preview today’s nudge'**
  String get nudgePreviewTitle;

  /// No description provided for @nudgePreviewSubtitle.
  ///
  /// In en, this message translates to:
  /// **'See what would be sent on this device right now'**
  String get nudgePreviewSubtitle;

  /// No description provided for @nudgePreviewHeading.
  ///
  /// In en, this message translates to:
  /// **'Today’s Daily Nudge'**
  String get nudgePreviewHeading;

  /// No description provided for @nudgePreviewQuiet.
  ///
  /// In en, this message translates to:
  /// **'Quiet today — nothing is waiting and no memory matched, so no notification would be sent.'**
  String get nudgePreviewQuiet;

  /// No description provided for @nudgePreviewLockNote.
  ///
  /// In en, this message translates to:
  /// **'App Lock is on, so lock-screen notifications hide personal details.'**
  String get nudgePreviewLockNote;

  /// No description provided for @nudgePreviewScheduledAt.
  ///
  /// In en, this message translates to:
  /// **'Scheduled daily at {time} · local preview (no AI request)'**
  String nudgePreviewScheduledAt(String time);
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'fa'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'fa':
      return AppLocalizationsFa();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
