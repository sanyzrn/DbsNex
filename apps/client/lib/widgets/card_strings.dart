import 'package:flutter/widgets.dart';
import 'package:nex_core/nex_core.dart';
import 'package:nex_ui/nex_ui.dart';

import '../l10n/app_localizations.dart';
import 'due_label.dart';
import 'tag_label.dart';

/// The card's screen-reader strings, in the language the user chose.
///
/// `packages/ui` carries no localisations of its own — the same reason
/// `TagFilterRow.allLabel` is passed in from here — so this is the one place
/// that binds the two together. Without it a Persian user running TalkBack
/// heard "text note. Tags: کار": the structure in English, the content in
/// Persian.
NexCardStrings nexCardStrings(
  BuildContext context, {
  bool solarCalendar = false,
}) {
  final l10n = AppLocalizations.of(context);
  return NexCardStrings(
    urgentLabel: l10n.urgent,
    selectLabel: l10n.selectNotes,
    checklistProgress: (done, total) => l10n.checklistProgress(done, total),
    playLabel: l10n.cardPlay,
    pauseLabel: l10n.cardPause,
    tagName: (tag) => nexTagLabel(tag, l10n),
    durationLabel: (milliseconds) {
      final seconds = milliseconds ~/ 1000;
      return nexDigits(
        '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}',
        persian: l10n.localeName == 'fa',
      );
    },
    // The type name arrives as a wire name ("voice"), so it is translated
    // here rather than interpolated raw.
    noteOfType: (type) => l10n.noteOfType(l10n.noteType(type)),
    tagList: l10n.tagListLabel,
    attachedShort: (count) =>
        nexDigits('+$count', persian: l10n.localeName == 'fa'),
    attachedLabel: (count) =>
        nexDigits(l10n.attachedMore(count), persian: l10n.localeName == 'fa'),
    accentColor: l10n.accentColorLabel,
    relativeTime: (time) => switch (time.unit) {
      NexRelativeUnit.now => l10n.timeNow,
      NexRelativeUnit.minutes => l10n.timeMinutesAgo(time.count),
      NexRelativeUnit.hours => l10n.timeHoursAgo(time.count),
      NexRelativeUnit.days => l10n.timeDaysAgo(time.count),
      NexRelativeUnit.weeks => l10n.timeWeeksAgo(time.count),
      NexRelativeUnit.months => l10n.timeMonthsAgo(time.count),
      NexRelativeUnit.years => l10n.timeYearsAgo(time.count),
    },
    dueLabel: (due, repeat) => nexDueCardLabel(context, due, repeat),
    dueDescription: (due, repeat) => nexDueCardDescription(
      context,
      due,
      repeat,
      solarCalendar: solarCalendar,
    ),
    dueCompactLabel: (due, repeat) =>
        repeat == NoteRepeat.once ? null : nexDueClock(context, due),
  );
}
