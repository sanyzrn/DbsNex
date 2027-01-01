import 'dart:isolate';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:nex_ai/cloud.dart';
import 'package:nex_core/nex_core.dart';
import 'package:nex_data/nex_data.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../l10n/app_localizations.dart';
import '../modules/habits/habit_brief.dart';
import '../modules/habits/week_settings.dart';
import 'brief_report.dart';
import 'recap_signature.dart';
import 'nex_preferences.dart';

const _channel = MethodChannel('nex/widget_recap_job');

/// The headless engine never calls runApp, bootstraps the normal app, alters its
/// library or schedules a Daily Nudge. Android owns the job lifecycle.
Future<void> runWidgetRecapJob({
  Future<Future<void> Function()?> Function()? bindLocalModel,
}) async {
  WidgetsFlutterBinding.ensureInitialized();
  Future<void> Function()? releaseModel;
  try {
    final display = await _channel.invokeMapMethod<String, Object?>('display');
    if (display == null) return;
    final prefs = await NexWidgetRecapPreferences.load();
    if ((prefs.appLockEnabled && prefs.appLockClosed) ||
        !prefs.showDaySummary) {
      return;
    }
    final style = prefs.briefStyle;
    final config = prefs.aiProvider;
    if (style.usesModel) {
      if (!prefs.aiEnabled) return;
      if (!config.isUsable) {
        releaseModel = await bindLocalModel?.call();
        if (!aiTextAvailableWith(config)) return;
      }
    }
    final dir = (await getApplicationSupportDirectory()).path;
    final path = p.join(dir, 'nex.sqlite');
    if (await _channel.invokeMethod<bool>('allowed') != true) return;
    Future<_RecapInputs> read() => _readOffThread(
      path,
      habits: prefs.briefHabitsAllowed,
      model: style.usesModel,
    );

    final inputs = await read();
    final language = display['language'] == 'fa' ? 'fa' : 'en';
    final locale = Locale(language);
    await initializeDateFormatting(language);
    final l10n = await AppLocalizations.delegate.load(locale);
    final material = await GlobalMaterialLocalizations.delegate.load(locale);
    final now = DateTime.now();
    var widgetSaidNothing = false;
    String fingerprint = '';
    final recap = await nexBuildWidgetRecap(
      signature: (attention, ledger) {
        final stable = nexRecapSource(
          inputs.notes,
          commitments: inputs.commitments,
          now: now,
          forFingerprint: true,
          depth: nexRecapDepthFor(prefs.briefLength),
        );
        fingerprint = nexRecapFingerprint(
          nexRecapSignatureBody(
            prefs: prefs,
            notes: inputs.notes,
            commitments: inputs.commitments,
            semanticPairs: inputs.semanticPairs,
            stableSource: '$stable\n${inputs.habits.source}',
            locale: locale,
            attention: attention,
            statusLedger: ledger,
            now: now,
          ),
        );
      },
      notes: inputs.notes,
      commitments: inputs.commitments,
      habits: inputs.habits,
      semanticPairs: inputs.semanticPairs,
      now: now,
      l10n: l10n,
      clock: (local) => nexDigits(
        material.formatTimeOfDay(
          TimeOfDay.fromDateTime(local),
          alwaysUse24HourFormat: display['clock24'] == true,
        ),
        persian: language == 'fa',
      ),
      style: style,
      length: prefs.briefLength,
      saidNothing: () => widgetSaidNothing,
      request: (draft) async {
        if (await _channel.invokeMethod<bool>('allowed') != true) return null;
        final outputLanguage = prefs.aiOutputLanguage;
        final adapter = CloudAIAdapter(
          config: config,
          outputLanguage:
              outputLanguage == AiOutputLanguage.auto &&
                  draft.notesSource.isEmpty
              ? language == 'fa'
                    ? AiOutputLanguage.persian
                    : AiOutputLanguage.english
              : outputLanguage,
          unlimitedSummary: prefs.aiSummaryUnlimited,
        );
        try {
          NexDisclosureLog.configure(dir);
          final reply = await NexDisclosureLog.about(
            notes: draft.noteIds,
            () => adapter.digest(
              draft.source,
              includesHabits: inputs.habits.source.isNotEmpty,
              lines: draft.lines,
              style: style,
              length: prefs.briefLength,
              instruction: prefs.briefInstruction,
              written: draft.written,
              statusLedger: draft.statusLedger,
              words: prefs.briefLength.words,
              now: now,
              timeout: const Duration(seconds: 70),
            ),
          );
          widgetSaidNothing = adapter.saidNothing;
          return reply;
        } finally {
          adapter.close();
        }
      },
    );
    if (recap == null || !DateTime.now().isBefore(recap.validUntil)) return;
    // Do not display a response drawn from the library before a concurrent
    // edit, deletion, or change in habit progress.
    if (!inputs.sameAs(await read())) return;
    await _channel.invokeMethod<void>('publish', {
      'text': recap.text,
      'date': NexPreferences.daySummaryDateKey(now),
      'source': fingerprint,
      'habits': inputs.habits.source.isNotEmpty,
      'local': !style.usesModel,
      'validUntil': recap.validUntil.millisecondsSinceEpoch,
    });
  } on Object catch (error) {
    debugPrint('Widget recap refresh failed: ${error.runtimeType}');
    // Background errors never replace a good recap or open the app.
  } finally {
    try {
      await releaseModel?.call();
    } finally {
      await _channel.invokeMethod<void>('finished');
    }
  }
}

typedef NexWidgetRecapDraft = ({
  String source,
  String notesSource,
  String written,
  String statusLedger,
  int lines,
  List<String> noteIds,
});

/// Shared Nex source/facts/attention rules, with no widget, DB or model setup
/// in this function. Null means failure; an empty report is a valid update.
Future<({String text, DateTime validUntil})?> nexBuildWidgetRecap({
  required List<Note> notes,
  required List<NexCommitment> commitments,
  required HabitsBrief habits,
  required List<({String a, String b})> semanticPairs,
  required DateTime now,
  required AppLocalizations l10n,
  String Function(DateTime local)? clock,
  required NexBriefStyle style,
  required NexBriefLength length,
  required Future<String?> Function(NexWidgetRecapDraft) request,
  bool Function()? saidNothing,
  void Function(NexAttention, String)? signature,
}) async {
  final depth = nexRecapDepthFor(length);
  final recap = nexRecapRequest(
    notes,
    commitments: commitments,
    now: now,
    depth: depth,
  );
  final notesSource = recap.text;
  final source = [
    notesSource,
    habits.source,
  ].where((s) => s.isNotEmpty).join('\n');
  final attention = nexAttention(
    notes,
    commitments: commitments,
    now: now,
    horizon: depth.horizon,
    semanticPairs: semanticPairs,
    includeIdeas: style.usesModel,
    groupSubjects: style.usesModel,
  );
  final midnight = DateTime(now.year, now.month, now.day + 1);
  final edge = nexAttentionNextBoundary(attention);
  final validUntil = edge != null && edge.isBefore(midnight) ? edge : midnight;
  if (source.isEmpty) return (text: '', validUntil: validUntil);
  final lines = nexBriefLines(
    '\n'.allMatches(source).length + 1,
    ceiling: length.lines,
  );
  final writtenBudget = style.usesModel ? (lines - 1).clamp(1, lines) : lines;
  final reportLines = style.statesFacts
      ? nexBriefReportLines(
          nexBriefFactsFromAttention(attention),
          l10n,
          maxLines: writtenBudget,
          maxWords: length.words,
          notes: notes,
          now: now,
          depth: depth,
          clock: clock,
        )
      : const <NexBriefLine>[];
  final noteLines = [for (final line in reportLines) line.text];
  final habitText = habits.localText(
    l10n,
    includeCompleted: !style.usesModel,
    maxWords: length.words,
  );
  final written = [
    ...noteLines,
    if (style.statesFacts && habitText.isNotEmpty)
      ...habitText
          .split('\n')
          .take((writtenBudget - noteLines.length).clamp(0, writtenBudget)),
  ].join('\n');
  if (!style.usesModel) return (text: written, validUntil: validUntil);
  final ledger = nexAttentionLedgerWithNotes(
    attention,
    budget: depth.ledgerBudget,
    includeSubjects: depth == NexRecapDepth.long,
  );
  signature?.call(attention, ledger.text);
  final disclosedNotes = <String>{
    ...recap.noteIds,
    ...ledger.noteIds,
    for (final line in reportLines) ?line.noteId,
  }.toList();
  final answer = CloudAIAdapter.cleanDecorativeReply(
    await request((
      source: source,
      notesSource: notesSource,
      written: written,
      statusLedger: ledger.text,
      lines: lines,
      noteIds: disclosedNotes,
    )),
  );
  if (answer == null || answer.trim().isEmpty) {
    if (saidNothing?.call() == true && written.isNotEmpty) {
      return (text: written, validUntil: validUntil);
    }
    return null;
  }
  if (nexAttentionViolations(answer, attention).isNotEmpty) return null;
  if (nexBriefSaysNothing(answer)) {
    return written.isNotEmpty ? (text: written, validUntil: validUntil) : null;
  }
  return (
    text: nexJoinBrief(written, answer, maxLines: length.lines),
    validUntil: validUntil,
  );
}

class _RecapInputs {
  _RecapInputs(this.notes, this.commitments, this.habits, this.semanticPairs);
  final List<Note> notes;
  final List<NexCommitment> commitments;
  final HabitsBrief habits;
  final List<({String a, String b})> semanticPairs;

  bool sameAs(_RecapInputs other) {
    Object noteKey(Note note) => (
      note.rev,
      note.updatedAt,
      note.title,
      note.content,
      note.caption,
      note.ocrText,
      note.transcriptText,
      note.summaryText,
      note.linkExcerpt,
      note.attachmentCount,
      note.pinnedAt,
      note.tags.map((t) => t.name).join('\u0000'),
      note.dueAt,
      note.dueRepeat,
      note.reminderAckedAt,
      note.setAsideAt,
      note.setAsideUntil,
      note.deletedAt,
    );
    Object commitmentKey(NexCommitment item) => (
      item.rev,
      item.updatedAt,
      item.title,
      item.dueAt,
      item.paused,
      item.lastMetAt,
      item.metToday,
    );
    Set<String> pairKeys(List<({String a, String b})> pairs) => {
      for (final pair in pairs)
        pair.a.compareTo(pair.b) <= 0
            ? '${pair.a}\u0000${pair.b}'
            : '${pair.b}\u0000${pair.a}',
    };
    final revisions = {for (final note in notes) note.id: noteKey(note)};
    final recurring = {
      for (final item in commitments) item.id: commitmentKey(item),
    };
    final pairs = pairKeys(semanticPairs);
    final otherPairs = pairKeys(other.semanticPairs);
    return other.notes.length == revisions.length &&
        other.notes.every((n) => revisions[n.id] == noteKey(n)) &&
        other.commitments.length == recurring.length &&
        other.commitments.every((c) => recurring[c.id] == commitmentKey(c)) &&
        otherPairs.length == pairs.length &&
        otherPairs.containsAll(pairs) &&
        other.habits.source == habits.source;
  }
}

// Keep closure capture out of the platform entrypoint: neither its
// preferences nor its Futures are transferable to the SQLite read isolate.
Future<_RecapInputs> _readOffThread(
  String path, {
  required bool habits,
  required bool model,
}) => Isolate.run(() => _readInputs(path, habits: habits, model: model));

_RecapInputs _readInputs(
  String path, {
  required bool habits,
  required bool model,
}) {
  final database = NexDatabase.openReadOnly(path);
  try {
    database.db.execute('BEGIN');
    final repo = SqliteNoteRepository(database);
    final notes = repo.listBriefCandidates();
    final commitments = SqliteCommitmentRepository(database).list();
    final modules = SqliteModuleRecordRepository(database);
    return _RecapInputs(
      notes,
      commitments,
      habits
          ? HabitsBrief.fromRecords(
              modules.list('habits', 'habit'),
              modules.list('habits', 'check'),
              firstDay: readFirstDay(
                modules.get('habits', 'settings', 'week')?.body,
              ),
              now: DateTime.now(),
            )
          : HabitsBrief.empty,
      model
          ? [
              for (final pair in repo.similarNotePairs([
                for (final note in notes) note.id,
              ]))
                (a: pair.a, b: pair.b),
            ]
          : const [],
    );
  } finally {
    database.close();
  }
}
