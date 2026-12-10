part of 'notebook_screen.dart';

/// A page's smaller companions, split from the editor itself: the line that
/// says why a save did not happen, and the picker that finds one client
/// among every spelling of a name (REL-10).

/// A line under the form that has to be read: the reason a save did not
/// happen. Announced when it appears, with an icon so colour is not the only
/// signal.
class _Notice extends StatelessWidget {
  const _Notice({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = theme.colorScheme.error;
    return Semantics(
      liveRegion: true,
      child: Padding(
        padding: const EdgeInsetsDirectional.only(bottom: NexSpacing.xs),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.error_outline, size: 18, color: color),
            const SizedBox(width: NexSpacing.xs),
            Expanded(
              child: Text(
                message,
                style: theme.textTheme.bodyMedium?.copyWith(color: color),
              ),
            ),
          ],
        ),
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
