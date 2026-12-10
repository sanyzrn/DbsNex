part of 'notebook_screen.dart';

/// The two ends of a range of days, on the calendar the app is set to, and
/// the way to say "no range at all".
class _NotebookDateRangeSheet extends StatefulWidget {
  const _NotebookDateRangeSheet({
    required this.title,
    required this.onChanged,
    this.from,
    this.until,
  });

  final String title;
  final DateTime? from;
  final DateTime? until;
  final void Function(DateTime? from, DateTime? until) onChanged;

  @override
  State<_NotebookDateRangeSheet> createState() =>
      _NotebookDateRangeSheetState();
}

class _NotebookDateRangeSheetState extends State<_NotebookDateRangeSheet> {
  late DateTime? _from = widget.from;
  late DateTime? _until = widget.until;

  @override
  Widget build(BuildContext context) {
    final words = notebookScreenStrings;
    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsetsDirectional.all(NexSpacing.md),
            child: NexShelfHeading(
              icon: Icons.date_range_outlined,
              title: widget.title,
            ),
          ),
          Padding(
            padding: const EdgeInsetsDirectional.symmetric(
              horizontal: NexSpacing.md,
            ),
            child: Wrap(
              spacing: NexSpacing.sm,
              runSpacing: NexSpacing.sm,
              children: [
                ActionChip(
                  key: const ValueKey('notebook-range-from'),
                  avatar: const Icon(Icons.play_arrow_outlined),
                  label: Text(
                    _from == null
                        ? words(context, 'fromDate', {'date': '…'})
                        : words(context, 'fromDate', {
                            'date': nexModuleDateLabel(context, _from!),
                          }),
                  ),
                  onPressed: () async {
                    final day = await nexPickModuleDate(
                      context,
                      initial: _from ?? DateTime.now(),
                      first: DateTime(1900),
                      last: DateTime(2100, 12, 31),
                    );
                    if (day == null) return;
                    setState(() => _from = day);
                    widget.onChanged(_from, _until);
                  },
                ),
                ActionChip(
                  key: const ValueKey('notebook-range-until'),
                  avatar: const Icon(Icons.stop_outlined),
                  label: Text(
                    _until == null
                        ? words(context, 'untilDate', {'date': '…'})
                        : words(context, 'untilDate', {
                            'date': nexModuleDateLabel(context, _until!),
                          }),
                  ),
                  onPressed: () async {
                    final day = await nexPickModuleDate(
                      context,
                      initial: _until ?? DateTime.now(),
                      first: DateTime(1900),
                      last: DateTime(2100, 12, 31),
                    );
                    if (day == null) return;
                    setState(() => _until = day);
                    widget.onChanged(_from, _until);
                  },
                ),
                ActionChip(
                  key: const ValueKey('notebook-range-clear'),
                  avatar: const Icon(Icons.close),
                  label: Text(words(context, 'clearDate')),
                  onPressed: () {
                    setState(() {
                      _from = null;
                      _until = null;
                    });
                    widget.onChanged(null, null);
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: NexSpacing.md),
        ],
      ),
    );
  }
}

/// The confirm step of an import: every row, said plainly — to add, a
/// possible duplicate with the reason, or invalid with the reason — and
/// nothing written until the person confirms.
class _NotebookImportSheet extends StatefulWidget {
  const _NotebookImportSheet({
    required this.store,
    required this.preview,
    required this.title,
  });

  final NexModuleStore store;
  final List<NotebookClientsRowPreview> preview;
  final String title;

  @override
  State<_NotebookImportSheet> createState() => _NotebookImportSheetState();
}

class _NotebookImportSheetState extends State<_NotebookImportSheet> {
  late final Set<int> _chosen = {
    for (final row in widget.preview)
      if (row.kind == NotebookClientsRowKind.add) row.row.line,
  };

  Future<void> _sample() async {
    final words = notebookScreenStrings;
    final header = words(context, 'csvNameColumn');
    final file = File(
      '${Directory.systemTemp.path}${Platform.pathSeparator}'
      'nex-customers-sample.csv',
    );
    await file.writeAsBytes(notebookClientsSampleBytes(header), flush: true);
    await nexSendFileOut(
      file.path,
      suggestedName: 'nex-customers-sample.csv',
      mimeType: 'text/csv',
    );
  }

  @override
  Widget build(BuildContext context) {
    final words = notebookScreenStrings;
    final theme = Theme.of(context);
    final toAdd = widget.preview
        .where((row) => _chosen.contains(row.row.line))
        .length;
    final duplicates = widget.preview
        .where(
          (row) =>
              row.kind == NotebookClientsRowKind.duplicateList ||
              row.kind == NotebookClientsRowKind.duplicateFile,
        )
        .length;
    final invalid = widget.preview
        .where((row) => row.kind == NotebookClientsRowKind.invalid)
        .length;
    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsetsDirectional.all(NexSpacing.md),
            child: NexShelfHeading(
              icon: Icons.file_open_outlined,
              title: widget.title,
              note: words(context, 'importPreview', {
                'newCount': toAdd,
                'duplicates': duplicates,
                'invalid': invalid,
              }),
            ),
          ),
          Flexible(
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsetsDirectional.only(bottom: NexSpacing.sm),
              children: [
                for (final row in widget.preview)
                  if (row.kind == NotebookClientsRowKind.add)
                    CheckboxListTile(
                      key: ValueKey('notebook-import-row-${row.row.line}'),
                      dense: true,
                      controlAffinity: ListTileControlAffinity.leading,
                      value: _chosen.contains(row.row.line),
                      onChanged: (value) => setState(() {
                        if (value == true) {
                          _chosen.add(row.row.line);
                        } else {
                          _chosen.remove(row.row.line);
                        }
                      }),
                      title: Text(row.name!),
                    )
                  else
                    ListTile(
                      key: ValueKey('notebook-import-row-${row.row.line}'),
                      dense: true,
                      leading: Icon(
                        row.kind == NotebookClientsRowKind.invalid
                            ? Icons.error_outline
                            : Icons.warning_amber_outlined,
                        color: row.kind == NotebookClientsRowKind.invalid
                            ? theme.colorScheme.error
                            : theme.colorScheme.onSurfaceVariant,
                      ),
                      title: Text(
                        row.name ?? words(context, 'importInvalidRow'),
                      ),
                      subtitle: row.problem == null
                          ? null
                          : Text(words(context, row.problem!)),
                    ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(
              NexSpacing.md,
              0,
              NexSpacing.md,
              NexSpacing.sm,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton.icon(
                    key: const ValueKey('notebook-import-sample'),
                    onPressed: _sample,
                    icon: const Icon(Icons.description_outlined),
                    label: Text(words(context, 'sampleFile')),
                  ),
                ),
                FilledButton.icon(
                  key: const ValueKey('notebook-import-confirm'),
                  onPressed: toAdd == 0
                      ? null
                      : () async {
                          final added = await importNotebookClients(
                            widget.store,
                            [
                              for (final row in widget.preview)
                                if (_chosen.contains(row.row.line)) row.name!,
                            ],
                          );
                          if (context.mounted) {
                            Navigator.of(context).pop(added);
                          }
                        },
                  icon: const Icon(Icons.person_add_alt_outlined),
                  label: Text(
                    toAdd == 0
                        ? words(context, 'importNothing')
                        : words(context, 'importConfirm', {'n': toAdd}),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The shared-clients picker: the whole client list behind one search field,
/// because a busy book has more names than a sheet can show. Only modules
/// with shared clients (Beauty services) ever open it.
class _NotebookClientPicker extends StatefulWidget {
  const _NotebookClientPicker({required this.clients});

  final List<ModuleRecord> clients;

  @override
  State<_NotebookClientPicker> createState() => _NotebookClientPickerState();
}

class _NotebookClientPickerState extends State<_NotebookClientPicker> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final words = notebookScreenStrings;
    final query = notebookClientId(_search.text);
    final shown = [
      for (final client in widget.clients)
        if (query.isEmpty ||
            notebookClientId(notebookText(client.body['person']))
                .contains(query))
          client,
    ];
    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsetsDirectional.all(NexSpacing.md),
            child: Text(
              words(context, 'client'),
              style: Theme.of(context).textTheme.titleLarge,
            ),
          ),
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(
              NexSpacing.md,
              0,
              NexSpacing.md,
              NexSpacing.sm,
            ),
            child: NexSearchField(
              fieldKey: const ValueKey('notebook-client-search'),
              controller: _search,
              private: true,
              enableSuggestions: true,
              hintText: words(context, 'clientSearch'),
              onChanged: (_) => setState(() {}),
            ),
          ),
          if (shown.isEmpty)
            Padding(
              padding: const EdgeInsetsDirectional.all(NexSpacing.lg),
              child: Text(words(context, 'clientEmpty')),
            )
          else
            Flexible(
              child: ListView(
                shrinkWrap: true,
                padding: const EdgeInsetsDirectional.only(
                  bottom: NexSpacing.md,
                ),
                children: [
                  for (final client in shown)
                    ListTile(
                      key: ValueKey('notebook-client-pick-${client.id}'),
                      title: Text(notebookText(client.body['person'])),
                      onTap: () => Navigator.of(context).pop(client),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
