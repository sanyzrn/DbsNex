import 'dart:ui' show Locale;

import 'package:nex_ai/cloud.dart';
import 'package:nex_core/nex_core.dart';

import 'brief_report.dart';
import 'nex_preferences.dart';

String nexRecapFingerprint(String source) {
  var hash = 0x811c9dc5;
  for (final unit in source.codeUnits) {
    hash = ((hash ^ unit) * 0x01000193) & 0xFFFFFFFF;
  }
  return '${source.length}:${hash.toRadixString(16)}';
}

/// Use exactly the same settings, fact budget and ledger in both engines.
String nexRecapSignatureBody({
  required NexPreferences prefs,
  required List<Note> notes,
  required List<NexCommitment> commitments,
  required List<({String a, String b})> semanticPairs,
  required String stableSource,
  required Locale locale,
  NexAttention? attention,
  String? statusLedger,
  DateTime? now,
}) {
  final config = prefs.aiProvider;
  final depth = nexRecapDepthFor(prefs.briefLength);
  final at = now ?? DateTime.now();
  final budget = nexBriefLines(
    '\n'.allMatches(stableSource).length + 1,
    ceiling: prefs.briefLength.lines,
  );
  final writtenBudget = prefs.briefStyle.usesModel
      ? (budget - 1).clamp(1, budget)
      : budget;
  final needsAttention =
      prefs.briefStyle.statesFacts || prefs.briefStyle.usesModel;
  final resolvedAttention = needsAttention
      ? (attention ??
            nexAttention(
              notes,
              commitments: commitments,
              now: at,
              horizon: depth.horizon,
              semanticPairs: semanticPairs,
              includeIdeas: prefs.briefStyle.usesModel,
              groupSubjects: prefs.briefStyle.usesModel,
            ))
      : null;
  final facts = prefs.briefStyle.statesFacts && resolvedAttention != null
      ? nexBriefReportSignature(
          nexBriefFactsFromAttention(resolvedAttention),
          notes: notes,
          maxLines: writtenBudget,
          depth: depth,
          now: at,
        )
      : '';
  final ledger = prefs.briefStyle.usesModel && resolvedAttention != null
      ? (statusLedger ??
            nexAttentionLedger(
              resolvedAttention,
              budget: depth.ledgerBudget,
              includeSubjects: depth == NexRecapDepth.long,
            ))
      : '';
  return nexBriefSignature(
    source:
        'brief-2.5.3|$stableSource\n$facts\n$ledger\n'
        '${config.provider.wireName}|${config.resolvedBaseUrl}|${config.resolvedModel}|'
        '${prefs.aiSummaryUnlimited}|${prefs.briefStyle.statesFacts ? locale : ''}',
    style: prefs.briefStyle,
    length: prefs.briefLength,
    language: prefs.aiOutputLanguage,
    instruction: prefs.briefInstruction,
  );
}
