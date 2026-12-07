part of 'notebook_screen.dart';

class _NotebookClients extends StatefulWidget {
  const _NotebookClients({required this.store, required this.templates});

  final NexModuleStore store;
  final List<NotebookTemplate> templates;

  @override
  State<_NotebookClients> createState() => _NotebookClientsState();
}

class _NotebookClientsState extends State<_NotebookClients> {
  final _search = TextEditingController();
  late var _data = _load();
  bool _opening = false;

  Future<(List<ModuleRecord>, List<ModuleRecord>)> _load() async =>
      (await widget.store.list('client'), await widget.store.list('page'));

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _open(
    NotebookTemplate template,
    ModuleRecord record,
    List<ModuleRecord> clients,
  ) async {
    if (_opening) return;
    _opening = true;
    try {
      await _notebookPush<void>(
        context,
        _NotebookEditor(
          store: widget.store,
          template: template,
          kind: 'page',
          clients: clients,
          sharedClients: true,
          record: record,
        ),
      );
      if (mounted) {
        setState(() {
          _data = _load();
        });
      }
    } finally {
      _opening = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final words = notebookScreenStrings;
    final lookup = {
      for (final template in widget.templates) template.key: template,
    };
    return Scaffold(
      appBar: NexAppBar(title: Text(words(context, 'history'))),
      body: FutureBuilder(
        future: _data,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(
              child: TextButton(
                child: Text(words(context, 'loadError')),
                onPressed: () => setState(() {
                  _data = _load();
                }),
              ),
            );
          }
          final data = snapshot.data;
          if (data == null) {
            return const Center(child: CircularProgressIndicator());
          }
          final (clients, records) = data;
          final query = notebookClientId(_search.text);
          final groups = <Object?, List<ModuleRecord>>{};
          for (final record in records) {
            final person = notebookMap(record.body['person']);
            if (record.body['archived'] != true &&
                lookup.containsKey(record.body['template'])) {
              (groups[person['id']] ??= []).add(record);
            }
          }
          // A history reads in visit order, not in "last edited" order:
          // correcting an old page must not move it to the top of the list.
          DateTime visitDay(ModuleRecord record) =>
              notebookDay(record.body['visitDate']) ?? record.updatedAt;
          final byVisit = <Object?, DateTime>{};
          for (final entry in groups.entries) {
            entry.value.sort((a, b) {
              final day = visitDay(b).compareTo(visitDay(a));
              return day != 0 ? day : b.updatedAt.compareTo(a.updatedAt);
            });
            byVisit[entry.key] = visitDay(entry.value.first);
          }
          final shown =
              clients
                  .where(
                    (client) =>
                        groups.containsKey(client.id) &&
                        client.id.contains(query),
                  )
                  .toList()
                ..sort((a, b) => byVisit[b.id]!.compareTo(byVisit[a.id]!));
          return ListView(
            padding: const EdgeInsetsDirectional.all(NexSpacing.md),
            children: [
              NexSearchField(
                controller: _search,
                private: true,
                hintText: words(context, 'clientSearch'),
                onChanged: (_) => setState(() {}),
              ),
              if (shown.isEmpty)
                Padding(
                  padding: const EdgeInsetsDirectional.all(NexSpacing.md),
                  child: Text(words(context, 'empty')),
                ),
              for (final client in shown)
                ExpansionTile(
                  key: ValueKey('notebook-client-tile-${client.id}'),
                  title: Text(notebookText(client.body['person'])),
                  subtitle: Text(
                    notebookScreenStrings(context, 'visitSummary', {
                      'n': groups[client.id]!.length,
                      'date': nexModuleDateLabel(context, byVisit[client.id]!),
                    }),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  children: [
                    for (final record in groups[client.id]!)
                      ListTile(
                        key: ValueKey('notebook-client-visit-${record.id}'),
                        title: Text(
                          lookup[record.body['template']]!.label.inContext(
                            context,
                          ),
                        ),
                        subtitle: switch (notebookDay(
                          record.body['visitDate'],
                        )) {
                          final date? => Text(
                            nexModuleDateLabel(context, date),
                          ),
                          null => null,
                        },
                        onTap: () => _open(
                          lookup[record.body['template']]!,
                          record,
                          clients,
                        ),
                      ),
                  ],
                ),
            ],
          );
        },
      ),
    );
  }
}
