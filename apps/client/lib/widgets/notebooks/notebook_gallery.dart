part of 'notebook_screen.dart';

/// The photo keys a before-and-after pair reads, in the order a pair is
/// looked for: the result a record may keep under its own name — a
/// notebook's «photo» is its result unless a «resultPhoto» says otherwise —
/// and the reference kept as the starting point.
const _notebookBeforeKeys = ['beforePhoto', 'before'];
const _notebookAfterKeys = ['resultPhoto', 'photo', 'after'];

({String? before, String? after})? _notebookPhotoPair(
  NotebookTemplate template,
  Map<String, Object?> body,
) {
  String? reference(List<String> keys) {
    for (final key in keys) {
      if (!template.fields.any((field) => field.key == key)) continue;
      final text = notebookText(body[key]);
      if (text.isNotEmpty) return text;
    }
    return null;
  }

  final before = reference(_notebookBeforeKeys);
  final after = reference(_notebookAfterKeys);
  return before == null && after == null
      ? null
      : (before: before, after: after);
}

typedef _GalleryItem = ({
  String? before,
  String? after,
  List<({NotebookField field, String reference})> extras,
});

_GalleryItem? _notebookGalleryItem(
  NotebookTemplate template,
  Map<String, Object?> body,
) {
  final pair = _notebookPhotoPair(template, body);
  final usedKeys = <String>{
    if (pair?.before != null) ..._notebookBeforeKeys,
    if (pair?.after != null) ..._notebookAfterKeys,
  };
  final extras = <({NotebookField field, String reference})>[];
  for (final field in template.fields) {
    if (field.hidden || field.input != NotebookInput.photo) continue;
    if (usedKeys.contains(field.key)) continue;
    final text = notebookText(body[field.key]);
    if (text.isNotEmpty) extras.add((field: field, reference: text));
  }
  if (pair == null && extras.isEmpty) return null;
  return (before: pair?.before, after: pair?.after, extras: extras);
}

/// The photo gallery of a notebook or family (2.9.18+): every record that
/// holds a photo reference, shown as a before/after pair where applicable and
/// with its field label for all other photo fields. A reference that names no
/// picture this library has stays in its record and says so here.
class _NotebookPhotoGallery extends StatefulWidget {
  const _NotebookPhotoGallery({
    required this.store,
    required this.templates,
    this.onOpenRecord,
  });

  final NexModuleStore store;
  final List<NotebookTemplate> templates;
  final ValueChanged<ModuleRecord>? onOpenRecord;

  @override
  State<_NotebookPhotoGallery> createState() => _NotebookPhotoGalleryState();
}

class _NotebookPhotoGalleryState extends State<_NotebookPhotoGallery> {
  late Future<List<ModuleRecord>> _pages;

  @override
  void initState() {
    super.initState();
    _pages = widget.store.list('page');
  }

  @override
  Widget build(BuildContext context) {
    final words = notebookScreenStrings;
    return Scaffold(
      appBar: NexAppBar(title: Text(words(context, 'photoGallery'))),
      body: FutureBuilder<List<ModuleRecord>>(
        future: _pages,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return _NotebookFailure(
              onRetry: () => setState(() {
                _pages = widget.store.list('page');
              }),
            );
          }
          final pages = snapshot.data;
          if (pages == null) return const _NotebookLoading();
          final byKey = {
            for (final template in widget.templates) template.key: template,
          };
          final entries =
              [
                for (final page in pages)
                  if (page.body['archived'] != true)
                    if (byKey[page.body['template']] case final template?)
                      if (_notebookGalleryItem(template, page.body)
                          case final item?)
                        (record: page, template: template, item: item),
              ]..sort((a, b) {
                final left =
                    notebookDay(a.record.body[a.template.dateKey]) ??
                    a.record.updatedAt;
                final right =
                    notebookDay(b.record.body[b.template.dateKey]) ??
                    b.record.updatedAt;
                return right.compareTo(left);
              });
          if (entries.isEmpty) {
            return NexEmptyState(
              icon: Icons.photo_library_outlined,
              message: words(context, 'photoGalleryEmpty'),
            );
          }
          return ListView.builder(
            key: const ValueKey('notebook-photo-gallery'),
            padding: EdgeInsetsDirectional.fromSTEB(
              NexSpacing.md,
              NexSpacing.sm,
              NexSpacing.md,
              NexSpacing.xl + nexBottomInset(context),
            ),
            itemCount: entries.length,
            itemBuilder: (context, index) {
              final (:record, :template, :item) = entries[index];
              final day = notebookDay(record.body[template.dateKey]);
              final title = template.title(record.body);
              final person = notebookText(record.body['person']);
              final label = title.isNotEmpty ? title : person;
              final heading = [
                if (label.isNotEmpty) label,
                if (day != null) nexModuleDateLabel(context, day),
              ].join(' · ');
              return Column(
                key: ValueKey('notebook-gallery-${record.id}'),
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (index > 0)
                    const SizedBox(height: NexSpacing.sm)
                  else
                    const SizedBox(height: 0),
                  if (heading.trim().isNotEmpty)
                    Padding(
                      padding: const EdgeInsetsDirectional.only(
                        bottom: NexSpacing.xs,
                      ),
                      child: InkWell(
                        onTap: widget.onOpenRecord == null
                            ? null
                            : () => widget.onOpenRecord!(record),
                        borderRadius: BorderRadius.circular(NexRadius.sm),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                heading,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.labelLarge
                                    ?.copyWith(
                                      color: Theme.of(context)
                                          .colorScheme
                                          .onSurfaceVariant,
                                    ),
                              ),
                            ),
                            if (widget.onOpenRecord != null)
                              Icon(
                                Icons.open_in_new,
                                size: 14,
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurfaceVariant,
                              ),
                          ],
                        ),
                      ),
                    ),
                  if (item.before != null || item.after != null)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (item.before != null)
                          Expanded(
                            child: _NotebookGalleryPhoto(
                              store: widget.store,
                              reference: item.before!,
                              label: words(context, 'photoBefore'),
                            ),
                          ),
                        if (item.before != null && item.after != null)
                          const SizedBox(width: NexSpacing.sm),
                        if (item.after != null)
                          Expanded(
                            child: _NotebookGalleryPhoto(
                              store: widget.store,
                              reference: item.after!,
                              label: words(context, 'photoAfter'),
                            ),
                          ),
                      ],
                    ),
                  if (item.extras.isNotEmpty) ...[
                    if (item.before != null || item.after != null)
                      const SizedBox(height: NexSpacing.sm),
                    Wrap(
                      spacing: NexSpacing.sm,
                      runSpacing: NexSpacing.sm,
                      children: [
                        for (final extra in item.extras)
                          SizedBox(
                            width: 156,
                            child: _NotebookGalleryPhoto(
                              store: widget.store,
                              reference: extra.reference,
                              label: extra.field.label.inContext(context),
                            ),
                          ),
                      ],
                    ),
                  ],
                ],
              );
            },
          );
        },
      ),
    );
  }
}

/// One photo of a pair: the picture itself when the library has it — the
/// same viewer the field opens — and the honest nothing when it does not,
/// with the reference kept visible so the person can tell a typed filename
/// from a photo that went missing.
class _NotebookGalleryPhoto extends StatelessWidget {
  const _NotebookGalleryPhoto({
    required this.store,
    required this.reference,
    required this.label,
  });

  final NexModuleStore store;
  final String reference;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final path = store.modulePhotoPath(reference);
    // The key rides on the photo itself rather than the tap that wraps a
    // real one: a reference that names no picture the library has is
    // still a photo of the record — the honest nothing a person should
    // be able to find, not a widget that quietly lost its name.
    final picture = Column(
      key: ValueKey('notebook-gallery-photo-$reference'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AspectRatio(
          aspectRatio: 1,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(NexRadius.md),
            child: path == null
                ? Container(
                    color: theme.colorScheme.surfaceContainerHighest,
                    child: Center(
                      child: Icon(
                        Icons.broken_image_outlined,
                        size: 32,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  )
                : Image.file(
                    File(path),
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stack) => Container(
                      color: theme.colorScheme.surfaceContainerHighest,
                      child: Center(
                        child: Icon(
                          Icons.broken_image_outlined,
                          size: 32,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ),
          ),
        ),
        Padding(
          padding: const EdgeInsetsDirectional.only(top: NexSpacing.xs),
          child: Text(
            label,
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
        if (path == null)
          Text(
            reference,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
      ],
    );
    if (path == null) return picture;
    return InkWell(
      borderRadius: BorderRadius.circular(NexRadius.md),
      onTap: () =>
          Navigator.of(context)
              .push(NexPhotoRoute(builder: (_) => NexPhotoViewer.file(path))),
      child: picture,
    );
  }
}
