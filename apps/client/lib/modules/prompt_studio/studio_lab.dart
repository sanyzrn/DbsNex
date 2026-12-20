import 'dart:async';

import 'package:flutter/material.dart';
import 'package:nex_client/modules/module_api.dart';

import 'prompt_model.dart';
import 'studio_repository.dart';
import 'studio_strings.dart';

part 'studio_lab_models.dart';

/// The prompt lab: the versions a prompt already keeps, a comparison between
/// any two of them, and the results a person records by hand. Nothing here
/// calls a model, fetches anything or sends anything — the answer is pasted,
/// the judgement is typed, both stay on the device with their prompt.
class StudioLab extends StatefulWidget {
  const StudioLab({super.key, required this.repo, required this.entry});

  final StudioRepository repo;
  final PromptEntry entry;

  @override
  State<StudioLab> createState() => _StudioLabState();
}

class _StudioLabState extends State<StudioLab> {
  StreamSubscription<void>? _changes;
  PromptEntry? _fresh;
  bool _busy = false, _loading = true, _failed = false, _missing = false;
  int _loadGeneration = 0;

  /// The record sheet's two inputs — state-level controllers, so the sheet
  /// can finish its closing animation with its fields still alive.
  final TextEditingController _runOutput = TextEditingController();
  final TextEditingController _runNote = TextEditingController();

  /// The record as it stands now — versions and runs follow every save.
  PromptEntry get _entry => _fresh ?? widget.entry;
  List<StudioVersion> get _versions => StudioVersion.of(_entry);
  List<StudioRun> get _runs => StudioRun.of(_entry);

  @override
  void initState() {
    super.initState();
    _changes = widget.repo.store.changes.listen((_) => unawaited(_load()));
    unawaited(_load());
  }

  @override
  void dispose() {
    unawaited(_changes?.cancel());
    _runOutput.dispose();
    _runNote.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final generation = ++_loadGeneration;
    try {
      final raw = await widget.repo.store.get('entry', widget.entry.id);
      if (!mounted || generation != _loadGeneration) return;
      setState(() {
        _fresh = raw == null ? null : PromptEntry(widget.entry.id, raw);
        _missing = raw == null;
        _loading = false;
        _failed = false;
      });
    } catch (_) {
      if (mounted && generation == _loadGeneration) {
        setState(() {
          _loading = false;
          _failed = true;
        });
      }
    }
  }

  String _versionLabel(BuildContext context, StudioVersion version) {
    final s = studioStrings;
    if (version.isCurrent) return s(context, 'versionCurrent');
    final at = version.atDateTime;
    if (at == null) return s(context, 'versionEarlier');
    return nexReadableDate(
      at,
      solar: widget.repo.store.solarCalendar,
      persian: NexModuleStrings.persian(context),
      time: true,
    );
  }

  String _runVersionLabel(
    BuildContext context,
    List<StudioVersion> versions,
    String key,
  ) {
    for (final version in versions) {
      if (version.key == key) return _versionLabel(context, version);
    }
    return studioStrings(context, 'versionUnavailable');
  }

  String _dateLabel(BuildContext context, String at) {
    final parsed = DateTime.tryParse(at);
    if (parsed == null) return '';
    return nexReadableDate(
      parsed,
      solar: widget.repo.store.solarCalendar,
      persian: NexModuleStrings.persian(context),
      time: true,
    );
  }

  // --- Comparing two versions --------------------------------------------

  Future<void> _compare(StudioVersion version) async {
    final s = studioStrings;
    final others = [
      for (final other in _versions)
        if (other.key != version.key) other,
    ];
    if (others.isEmpty) return;
    final chosen = await nexShowSheet<StudioVersion>(
      context: context,
      builder: (c) => ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.all(NexSpacing.md),
        children: [
          Text(s(c, 'compareWith'), style: Theme.of(c).textTheme.titleLarge),
          const SizedBox(height: NexSpacing.sm),
          for (final other in others)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(_versionLabel(c, other)),
              subtitle: Text(
                other.body,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              onTap: () => Navigator.pop(c, other),
            ),
        ],
      ),
    );
    if (chosen == null || !mounted) return;
    unawaited(
      Navigator.of(context).push<void>(
        NexPageRoute(
          builder: (_) => _DiffPage(
            title: _entry.title.isEmpty ? s(context, 'untitled') : _entry.title,
            fromLabel: _versionLabel(context, version),
            toLabel: _versionLabel(context, chosen),
            before: version.body,
            after: chosen.body,
          ),
        ),
      ),
    );
  }

  // --- Recording a result -------------------------------------------------

  Future<void> _recordRun() async {
    final s = studioStrings;
    if (_runs.length >= studioRunLimit) {
      nexShowBanner(
        context,
        message: s(context, 'runLimit', {'n': studioRunLimit}),
        kind: NexBannerKind.failed,
      );
      return;
    }
    final versions = _versions;
    _runOutput.clear();
    _runNote.clear();
    var verdict = StudioVerdict.untested;
    var versionKey = versions.first.key;
    final result =
        await nexShowSheet<
          ({String output, String note, StudioVerdict verdict, String version})
        >(
          context: context,
          dismissible: false,
          swipeToClose: true,
          builder: (sheet) => StatefulBuilder(
            builder: (c, setSheet) => SingleChildScrollView(
              padding: const EdgeInsets.all(NexSpacing.md),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    s(c, 'recordRun'),
                    style: Theme.of(c).textTheme.titleLarge,
                  ),
                  const SizedBox(height: NexSpacing.sm),
                  Text(
                    s(c, 'recordRunHint'),
                    style: Theme.of(c).textTheme.bodySmall,
                  ),
                  const SizedBox(height: NexSpacing.md),
                  NexTextField(
                    key: const ValueKey('studio-lab-output'),
                    controller: _runOutput,
                    minLines: 4,
                    maxLines: 8,
                    maxLength: 50000,
                    enableIMEPersonalizedLearning: false,
                    decoration: InputDecoration(
                      counterText: s(c, 'limit', {'n': 50000}),
                      labelText: s(c, 'runOutput'),
                    ),
                  ),
                  const SizedBox(height: NexSpacing.md),
                  NexTextField(
                    key: const ValueKey('studio-lab-note'),
                    controller: _runNote,
                    minLines: 2,
                    maxLines: 4,
                    maxLength: 2000,
                    enableIMEPersonalizedLearning: false,
                    decoration: InputDecoration(
                      counterText: s(c, 'limit', {'n': 2000}),
                      labelText: s(c, 'runNote'),
                    ),
                  ),
                  const SizedBox(height: NexSpacing.md),
                  if (versions.length > 1)
                    Row(
                      children: [
                        Text(
                          s(c, 'runVersion'),
                          style: Theme.of(c).textTheme.bodySmall,
                        ),
                        const SizedBox(width: NexSpacing.sm),
                        Expanded(
                          child: Align(
                            alignment: AlignmentDirectional.centerEnd,
                            child: NexPopupMenuButton<String>(
                              key: const ValueKey('studio-lab-version'),
                              tooltip: s(c, 'runVersion'),
                              initialValue: versionKey,
                              onSelected: (v) => setSheet(() => versionKey = v),
                              itemBuilder: (c) => [
                                for (final version in versions)
                                  nexMenuItem(
                                    value: version.key,
                                    icon: version.isCurrent
                                        ? Icons.edit_note
                                        : Icons.history,
                                    label: _versionLabel(c, version),
                                  ),
                              ],
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    _runVersionLabel(c, versions, versionKey),
                                    style: Theme.of(c).textTheme.bodySmall,
                                  ),
                                  const Icon(Icons.arrow_drop_down),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  const SizedBox(height: NexSpacing.md),
                  NexAdaptiveSegments<int>(
                    key: const ValueKey('studio-lab-verdict'),
                    segments: [
                      for (final (i, key) in [
                        'verdictUntested',
                        'verdictGood',
                        'verdictFlawed',
                      ].indexed)
                        ButtonSegment(value: i, label: Text(s(c, key))),
                    ],
                    selected: {
                      switch (verdict) {
                        StudioVerdict.untested => 0,
                        StudioVerdict.good => 1,
                        StudioVerdict.flawed => 2,
                      },
                    },
                    onSelectionChanged: (v) => setSheet(
                      () => verdict = switch (v.first) {
                        1 => StudioVerdict.good,
                        2 => StudioVerdict.flawed,
                        _ => StudioVerdict.untested,
                      },
                    ),
                  ),
                  const SizedBox(height: NexSpacing.md),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton(
                        onPressed: () => Navigator.pop(sheet),
                        child: Text(AppLocalizations.of(c).cancel),
                      ),
                      const SizedBox(width: NexSpacing.sm),
                      FilledButton(
                        key: const ValueKey('studio-lab-save'),
                        onPressed: () => Navigator.pop(sheet, (
                          output: _runOutput.text,
                          note: _runNote.text,
                          verdict: verdict,
                          version: versionKey,
                        )),
                        child: Text(s(c, 'save')),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
    if (result == null || result.output.trim().isEmpty || !mounted) {
      if (result != null && result.output.trim().isEmpty && mounted) {
        nexShowBanner(
          context,
          message: studioStrings(context, 'runEmpty'),
          kind: NexBannerKind.failed,
        );
      }
      return;
    }
    final run = StudioRun(
      id: widget.repo.store.newId(),
      output: result.output,
      note: result.note,
      verdict: result.verdict,
      at: DateTime.now().toIso8601String(),
      version: result.version,
    );
    setState(() => _busy = true);
    try {
      await widget.repo.addRun(widget.entry.id, run.toJson());
      if (!mounted) return;
      nexShowBanner(
        context,
        message: studioStrings(context, 'runRecorded'),
        kind: NexBannerKind.done,
      );
    } catch (error) {
      if (mounted) {
        nexShowBanner(
          context,
          message: error is StudioRunLimitReached
              ? studioStrings(context, 'runLimit', {'n': studioRunLimit})
              : studioStrings(context, 'saveError'),
          kind: NexBannerKind.failed,
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _deleteRun(StudioRun run) async {
    final s = studioStrings;
    final yes = await nexShowDialog<bool>(
      context: context,
      builder: (c) => NexAlertDialog(
        title: Text(s(c, 'runDeleteAsk')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: Text(AppLocalizations.of(c).cancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            child: Text(s(c, 'delete')),
          ),
        ],
      ),
    );
    if (yes != true || !mounted) return;
    setState(() => _busy = true);
    try {
      await widget.repo.deleteRun(widget.entry.id, run.id);
      if (!mounted) return;
      nexShowBanner(
        context,
        message: studioStrings(context, 'runDeleted'),
        kind: NexBannerKind.done,
      );
    } catch (_) {
      if (mounted) {
        nexShowBanner(
          context,
          message: studioStrings(context, 'saveError'),
          kind: NexBannerKind.failed,
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _verdictLabel(BuildContext context, StudioVerdict verdict) =>
      studioStrings(context, switch (verdict) {
        StudioVerdict.good => 'verdictGood',
        StudioVerdict.flawed => 'verdictFlawed',
        StudioVerdict.untested => 'verdictUntested',
      });

  IconData _verdictIcon(StudioVerdict verdict) => switch (verdict) {
    StudioVerdict.good => Icons.check_circle_outline,
    StudioVerdict.flawed => Icons.build_circle_outlined,
    StudioVerdict.untested => Icons.help_outline,
  };

  @override
  Widget build(BuildContext context) {
    final s = studioStrings;
    final versions = _versions;
    final runs = _runs.reversed.toList(growable: false);
    final entry = _entry;
    final lastUsed = entry.lastUsedAt;
    return Scaffold(
      appBar: NexAppBar(title: Text(s(context, 'lab'))),
      floatingActionButton: _loading || _failed || _busy || _missing
          ? null
          : FloatingActionButton.extended(
              // No hero: a page's button never flies into another's (2.8.2).
              heroTag: null,
              key: const ValueKey('studio-lab-record'),
              onPressed: _recordRun,
              icon: const Icon(Icons.add_comment_outlined),
              label: Text(s(context, 'recordRun')),
            ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _failed
          ? NexEmptyState(
              icon: Icons.refresh,
              message: s(context, 'loadError'),
              action: TextButton(
                onPressed: _load,
                child: Text(s(context, 'retry')),
              ),
            )
          : _missing
          ? NexEmptyState(
              icon: Icons.history,
              message: s(context, 'labMissing'),
            )
          : NexScrollFrame(
              child: ListView(
                padding: EdgeInsets.fromLTRB(
                  NexSpacing.md,
                  NexSpacing.md,
                  NexSpacing.md,
                  NexSpacing.xl * 3 + nexBottomInset(context),
                ),
                children: [
                  NexModuleHero(
                    moduleId: 'prompt_studio',
                    icon: Icons.science_outlined,
                    eyebrow: s(context, 'lab'),
                    headline: entry.title.isEmpty
                        ? s(context, 'untitled')
                        : entry.title,
                    caption: entry.uses == 0 && lastUsed == null
                        ? s(context, 'labNeverUsed')
                        : s(context, 'labUses', {
                            'n': entry.uses,
                            if (lastUsed != null)
                              'date': _dateLabel(
                                context,
                                lastUsed.toIso8601String(),
                              ),
                          }),
                  ),
                  const SizedBox(height: NexSpacing.md),
                  AbsorbPointer(
                    absorbing: _busy,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        NexShelfHeading(
                          icon: Icons.history_edu,
                          title: s(context, 'versionsSheet'),
                        ),
                        const SizedBox(height: NexSpacing.sm),
                        if (versions.length == 1)
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              vertical: NexSpacing.sm,
                            ),
                            child: Text(
                              s(context, 'labNoHistory'),
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          )
                        else
                          for (final version in versions)
                            ListTile(
                              key: ValueKey(
                                'studio-lab-version-${version.key}',
                              ),
                              contentPadding: EdgeInsets.zero,
                              leading: Icon(
                                version.isCurrent
                                    ? Icons.edit_note
                                    : Icons.history,
                              ),
                              title: Text(
                                _versionLabel(context, version),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              subtitle: NexTextDirection(
                                text: version.body.split('\n').first,
                                child: Text(
                                  version.body.split('\n').first,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              trailing: versions.length > 1
                                  ? IconButton(
                                      key: ValueKey(
                                        'studio-lab-compare-${version.key}',
                                      ),
                                      tooltip: s(context, 'compare'),
                                      icon: const Icon(
                                        Icons.difference_outlined,
                                      ),
                                      onPressed: () =>
                                          unawaited(_compare(version)),
                                    )
                                  : null,
                            ),
                        const Divider(),
                        NexShelfHeading(
                          icon: Icons.fact_check_outlined,
                          title: s(context, 'runsTitle'),
                        ),
                        const SizedBox(height: NexSpacing.sm),
                        if (runs.isEmpty)
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              vertical: NexSpacing.sm,
                            ),
                            child: Text(
                              s(context, 'noRuns'),
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          )
                        else
                          for (final run in runs)
                            Padding(
                              padding: const EdgeInsets.only(
                                bottom: NexSpacing.sm,
                              ),
                              child: NexPanel(
                                key: ValueKey('studio-lab-run-${run.id}'),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Icon(
                                          _verdictIcon(run.verdict),
                                          size: 18,
                                          color: Theme.of(context)
                                              .colorScheme
                                              .onSurfaceVariant,
                                        ),
                                        const SizedBox(width: NexSpacing.xs),
                                        Expanded(
                                          child: Text(
                                            _verdictLabel(context, run.verdict),
                                            style: Theme.of(context)
                                                .textTheme
                                                .labelLarge,
                                          ),
                                        ),
                                        Text(
                                          _dateLabel(context, run.at),
                                          style: Theme.of(context)
                                              .textTheme
                                              .bodySmall,
                                        ),
                                        const SizedBox(width: NexSpacing.xs),
                                        NexPopupMenuButton<String>(
                                          tooltip: s(context, 'more'),
                                          icon: const Icon(Icons.more_horiz),
                                          onSelected: (v) {
                                            if (v == 'delete') {
                                              unawaited(_deleteRun(run));
                                            }
                                          },
                                          itemBuilder: (c) => [
                                            nexMenuItem(
                                              value: 'delete',
                                              icon: Icons.delete_outline,
                                              label: s(c, 'delete'),
                                              destructive: true,
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                    if (run.version.isNotEmpty) ...[
                                      const SizedBox(height: NexSpacing.xs),
                                      Text(
                                        '${s(context, 'runVersion')}: '
                                        '${_runVersionLabel(context, versions, run.version)}',
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodySmall,
                                      ),
                                    ],
                                    const SizedBox(height: NexSpacing.xs),
                                    NexTextDirection(
                                      text: run.output,
                                      child: Text(
                                        run.output,
                                        maxLines: 4,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    if (run.note.trim().isNotEmpty) ...[
                                      const SizedBox(height: NexSpacing.xs),
                                      NexTextDirection(
                                        text: run.note,
                                        child: Text(
                                          run.note,
                                          style: Theme.of(context)
                                              .textTheme
                                              .bodySmall,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}

/// Two texts side by side as whole lines: what left, what arrived, what
/// stayed. The diff itself is the module's own [promptDiff] — the same one the
/// editor's version sheet shows — so there is exactly one way texts are
/// compared in this module.
class _DiffPage extends StatelessWidget {
  const _DiffPage({
    required this.title,
    required this.fromLabel,
    required this.toLabel,
    required this.before,
    required this.after,
  });

  final String title;
  final String fromLabel;
  final String toLabel;
  final String before;
  final String after;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final lines = promptDiff(before, after);
    return Scaffold(
      appBar: NexAppBar(title: Text(title)),
      body: ListView.builder(
        key: const ValueKey('studio-lab-diff'),
        padding: const EdgeInsets.all(NexSpacing.md),
        itemCount: lines.length + 1,
        itemBuilder: (context, index) {
          if (index == 0) {
            return Padding(
              padding: const EdgeInsets.only(bottom: NexSpacing.sm),
              child: Text(
                '$fromLabel → $toLabel',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            );
          }
          final line = lines[index - 1];
          final mark = switch (line.kind) {
            StudioDiffKind.added => '+',
            StudioDiffKind.removed => '−',
            StudioDiffKind.equal => ' ',
          };
          final colour = switch (line.kind) {
            StudioDiffKind.added => scheme.primary,
            StudioDiffKind.removed => scheme.error,
            StudioDiffKind.equal => scheme.onSurfaceVariant,
          };
          return Padding(
            padding: const EdgeInsets.only(bottom: 2),
            child: NexTextDirection(
              text: line.text,
              child: Text(
                '$mark ${line.text}',
                style: Theme.of(context).textTheme.bodySmall
                    ?.copyWith(color: colour),
              ),
            ),
          );
        },
      ),
    );
  }
}
