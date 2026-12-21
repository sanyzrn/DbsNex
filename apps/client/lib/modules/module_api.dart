/// Everything a module may use, in one import — see `docs/18-module-kit.md`.
///
/// A module's files import this, Flutter, `dart:async`, `dart:math`,
/// `dart:convert`, `dart:collection` and each other, and nothing else; the
/// module kit's test (`test/module_kit_test.dart`) fails the build on any
/// other import. That is what lets a module written elsewhere be dropped in
/// without being able to reach the notes, the network, the file system or
/// the rest of the app.
library;

export 'package:nex_core/nex_core.dart'
    show nexSearchFold, nexSearchIndexText, nexSearchTokens;
export 'package:nex_data/nex_data.dart' show ModuleRecord;
export 'package:nex_ui/nex_ui.dart';

export '../l10n/app_localizations.dart' show AppLocalizations;
// A screen showing a secret keeps it out of screenshots and the app switcher.
export '../platform/secure_window.dart' show NexSecureWindow;
export '../screens/pause/pause_art.dart' show NexCalmBreathingArt;
export '../platform/display_date.dart'
    show
        nexDigits,
        nexPad2,
        nexGregorianDate,
        nexPersianDate,
        nexPersianMonthDays,
        nexReadableDate;
export '../widgets/landscape/landscape.dart' show Damavand, Season, Weather;
export '../widgets/nex_banner.dart'
    show nexShowBanner, nexHideBanner, NexBannerKind, NexBannerHost;
export '../widgets/nex_dialog.dart'
    show
        nexShowDialog,
        nexShowSheet,
        nexResolveSheetDismiss,
        NexDialogBody,
        NexNamePrompt;
export '../widgets/nex_shelf.dart';
export '../widgets/nex_text_field.dart' show NexTextField;
export 'nex_module_store.dart';
export 'nex_module_strings.dart';
export 'nex_stored_module.dart';
export 'module_dates.dart';
export 'module_form.dart';
export 'module_hero.dart';
export 'module_reminder_control.dart';
export 'module_photo.dart';
export 'module_draft.dart';
export 'module_checked_draft.dart';
export 'module_segments.dart';
export 'module_record_bundle.dart';
export 'module_shared.dart';
export 'money_entry.dart' show NexMoneyController, nexUngroupMoney;
export 'module_notebooks.dart';
export 'module_notebooks_rhythm.dart';
export 'module_notebooks_views.dart';
export 'module_notebooks_reminders.dart';
export 'module_notebooks_custom.dart';
export 'module_notebooks_amounts.dart';
export 'module_notebooks_shelf.dart';
export 'module_notebooks_invoice.dart';
export '../widgets/notebooks/notebook_screen.dart' show NotebookScreen;
