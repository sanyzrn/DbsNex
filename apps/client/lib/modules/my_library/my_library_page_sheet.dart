import 'package:flutter/material.dart';
import 'package:nex_client/modules/module_api.dart';

/// The sheet that moves a bookmark: the page a book is on, its own steps,
/// and a place to type a number — saved straight to the record, keeping
/// every other value the record holds. When the number reaches the book's
/// last page the shelf it has earned is one more tap.
class MyLibraryPageSheet extends StatefulWidget {
  const MyLibraryPageSheet({
    super.key,
    required this.strings,
    required this.book,
    required this.progress,
    required this.onSave,
  });

  final NexModuleStrings strings;
  final ModuleRecord book;
  final ({int current, int total, double percent})? progress;
  final Future<void> Function(int page, bool finish) onSave;

  @override
  State<MyLibraryPageSheet> createState() => MyLibraryPageSheetState();
}

class MyLibraryPageSheetState extends State<MyLibraryPageSheet> {
  late final TextEditingController _page;
  bool _error = false;

  @override
  void initState() {
    super.initState();
    _page = TextEditingController(text: '${widget.progress?.current ?? 0}');
  }

  @override
  void dispose() {
    _page.dispose();
    super.dispose();
  }

  int? get _typed => notebookWholeRial(notebookText(_page.text), money: false);

  void _step(int by) {
    final progress = widget.progress;
    final base = (_typed ?? progress?.current ?? 0) + by;
    // A page number stays a page in the book: never below the cover, and
    // never past the last page of a book that says how many it holds.
    final clamped = progress == null
        ? base.clamp(0, 100000)
        : base.clamp(0, progress.total);
    _page.text = '$clamped';
    setState(() => _error = false);
  }

  @override
  Widget build(BuildContext context) {
    final words = widget.strings;
    final progress = widget.progress;
    final title = notebookText(widget.book.body['title']);
    final author = notebookText(widget.book.body['author']);
    final reachedEnd = progress != null && (_typed ?? 0) >= progress.total;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsetsDirectional.all(NexSpacing.md),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            NexShelfHeading(
              icon: Icons.bookmark_added_outlined,
              title: title,
              note: [
                if (author.isNotEmpty) author,
                if (progress != null)
                  words(context, 'progressLine', {
                    'current': progress.current,
                    'total': progress.total,
                    'percent': (progress.percent * 100).round(),
                  }),
              ].join(' · '),
            ),
            const SizedBox(height: NexSpacing.md),
            Row(
              children: [
                Tooltip(
                  message: words(context, 'pageMinusTen'),
                  child: TextButton(
                    key: const ValueKey('library-page-minus-ten'),
                    style: TextButton.styleFrom(
                      minimumSize: const Size(44, 48),
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                    ),
                    onPressed: () => _step(-10),
                    child: Text(
                      nexDigits(
                        '−10',
                        persian: NexModuleStrings.persian(context),
                      ),
                    ),
                  ),
                ),
                IconButton(
                  key: const ValueKey('library-page-minus'),
                  tooltip: words(context, 'pageLess'),
                  onPressed: () => _step(-1),
                  icon: const Icon(Icons.remove),
                ),
                Expanded(
                  child: NexTextField(
                    key: const ValueKey('library-page-field'),
                    controller: _page,
                    autofocus: true,
                    keyboardType: TextInputType.number,
                    textDirection: TextDirection.ltr,
                    autocorrect: false,
                    enableSuggestions: false,
                    enableIMEPersonalizedLearning: false,
                    decoration: InputDecoration(
                      labelText: words(context, 'currentPage'),
                      errorText: _error
                          ? words(context, 'pageNumberError')
                          : null,
                    ),
                    onChanged: (_) => setState(() => _error = false),
                  ),
                ),
                IconButton(
                  key: const ValueKey('library-page-plus'),
                  tooltip: words(context, 'pageMore'),
                  onPressed: () => _step(1),
                  icon: const Icon(Icons.add),
                ),
                Tooltip(
                  message: words(context, 'pagePlusTen'),
                  child: TextButton(
                    key: const ValueKey('library-page-plus-ten'),
                    style: TextButton.styleFrom(
                      minimumSize: const Size(44, 48),
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                    ),
                    onPressed: () => _step(10),
                    child: Text(
                      nexDigits(
                        '+10',
                        persian: NexModuleStrings.persian(context),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            if (progress != null) ...[
              const SizedBox(height: NexSpacing.xs),
              ClipRRect(
                borderRadius: BorderRadius.circular(NexRadius.xs),
                child: LinearProgressIndicator(
                  key: const ValueKey('library-page-progress'),
                  minHeight: 6,
                  value: ((_typed ?? 0) / progress.total).clamp(0, 1),
                ),
              ),
            ],
            const SizedBox(height: NexSpacing.md),
            if (reachedEnd)
              Padding(
                padding: const EdgeInsetsDirectional.only(
                  bottom: NexSpacing.sm,
                ),
                child: FilledButton.icon(
                  key: const ValueKey('library-page-finish'),
                  onPressed: () => _save(finish: true),
                  icon: const Icon(Icons.task_alt_outlined),
                  label: Text(words(context, 'saveAndFinish')),
                ),
              ),
            FilledButton.tonal(
              key: const ValueKey('library-page-save'),
              onPressed: () => _save(),
              child: Text(words(context, 'savePage')),
            ),
          ],
        ),
      ),
    );
  }

  /// The page as typed, saved to the record — and to the read shelf too when
  /// that is the button that asked. A number that is not a whole page is
  /// said so, and nothing is written.
  Future<void> _save({bool finish = false}) async {
    final page = _typed;
    if (page == null) {
      setState(() => _error = true);
      return;
    }
    await widget.onSave(page, finish);
  }
}
