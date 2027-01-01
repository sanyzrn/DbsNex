part of '../note_detail_sheet.dart';

/// A checklist, where ticking is the point.
///
/// Rows in their stored order here, unlike the card, which floats what is
/// still to do to the top: on the card you want the next thing, in the sheet
/// you want the list you wrote.
/// A checklist's lines, ticked with a touch.
///
/// The touch that ticks the last open line is marked: the list glows once in
/// the accent and settles, and the progress line says it is all done. Only
/// on that touch — not when a finished list is opened, nor while ticking
/// lines back and forth.
class _ChecklistBody extends StatefulWidget {
  const _ChecklistBody({required this.items, required this.onToggle});

  final List<ChecklistItem> items;
  final ValueChanged<int>? onToggle;

  @override
  State<_ChecklistBody> createState() => _ChecklistBodyState();
}

class _ChecklistBodyState extends State<_ChecklistBody>
    with SingleTickerProviderStateMixin {
  late final AnimationController _glow = AnimationController(
    vsync: this,
    duration: NexMotion.receipt,
  );

  static bool _finished(List<ChecklistItem> items) =>
      items.isNotEmpty && items.every((item) => item.done);

  @override
  void didUpdateWidget(_ChecklistBody old) {
    super.didUpdateWidget(old);
    // Same list, one more tick, and now nothing left open.
    if (old.items.length == widget.items.length &&
        !_finished(old.items) &&
        _finished(widget.items)) {
      _glow.duration = NexMotion.of(context, NexMotion.receipt);
      unawaited(_glow.forward(from: 0));
    }
  }

  @override
  void dispose() {
    _glow.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return AnimatedBuilder(
      animation: _glow,
      builder: (context, child) {
        // Up quickly, down slowly: a breath, not a flash.
        final t = _glow.value;
        final strength = t < 0.3
            ? Curves.easeOut.transform(t / 0.3)
            : 1 - Curves.easeInOut.transform((t - 0.3) / 0.7);
        if (strength <= 0) return child!;
        return DecoratedBox(
          decoration: BoxDecoration(
            color: scheme.primary.withValues(alpha: 0.10 * strength),
            borderRadius: BorderRadius.circular(NexRadius.md),
            boxShadow: [
              BoxShadow(
                color: scheme.primary.withValues(alpha: 0.22 * strength),
                blurRadius: 18 * strength,
              ),
            ],
          ),
          child: child,
        );
      },
      child: _lines(context),
    );
  }

  Widget _lines(BuildContext context) {
    final items = widget.items;
    final onToggle = widget.onToggle;
    final theme = Theme.of(context);
    final progress = checklistProgress(items);
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (progress.total > 0)
          Padding(
            padding: const EdgeInsets.only(bottom: NexSpacing.sm),
            child: Text(
              progress.done == progress.total
                  ? '${l10n.checklistAllDone} · '
                        '${l10n.checklistProgress(progress.done, progress.total)}'
                  : l10n.checklistProgress(progress.done, progress.total),
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        for (var i = 0; i < items.length; i++)
          InkWell(
            onTap: onToggle == null ? null : () => onToggle(i),
            borderRadius: BorderRadius.circular(NexRadius.sm),
            // A line is the tick target itself, so the row is at least a full
            // tap tall; the content stays centred in it, and a wrapped line
            // still grows past it.
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: nexMinTapTarget),
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: NexSpacing.xs),
                  child: Row(
                    // The line's own direction, so the checkbox sits at the
                    // start of the words it belongs to in mixed-language lists
                    // — the same reason the card's checklist line does it.
                    textDirection:
                        nexDirectionOf(items[i].text) ??
                        Directionality.of(context),
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // A real checkbox, sized to the text beside it. The whole
                      // row is the target, so this is the mark rather than the
                      // control.
                      Icon(
                        items[i].done
                            ? Icons.check_box
                            : Icons.check_box_outline_blank,
                        size: 22,
                        color: items[i].done
                            ? theme.colorScheme.primary
                            : theme.colorScheme.onSurfaceVariant,
                      ),
                      const SizedBox(width: NexSpacing.sm),
                      Expanded(
                        child: NexTextSurface(
                          items[i].text,
                          // Not selectable, unlike the note body above. The
                          // whole row is the tick target, and a `SelectionArea`
                          // sits deeper than the `InkWell` around it — so the
                          // tap that ticks the item would be claimed by the
                          // text instead. Ticking is the point of this list;
                          // copying one line of it is not.
                          style: theme.textTheme.bodyLarge?.copyWith(
                            decoration: items[i].done
                                ? TextDecoration.lineThrough
                                : null,
                            color: items[i].done
                                ? theme.colorScheme.onSurfaceVariant
                                : null,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// A link note: the page's description if one was read, the address card that
/// opens it in the browser, and the on-demand in-app Read action.
class _LinkBody extends StatelessWidget {
  const _LinkBody({
    required this.note,
    required this.onOpen,
    required this.onRead,
    required this.store,
  });

  final Note note;
  final VoidCallback onOpen;
  final VoidCallback onRead;
  final NexArticleStore store;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final url = note.linkUrl ?? '';
    final host = urlHost(url);
    final video = NexYouTubePlayer.supported ? nexYouTubeVideo(url) : null;
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (note.linkExcerpt != null) ...[
          NexTextSurface(
            note.linkExcerpt!,
            style: theme.textTheme.bodyLarge?.copyWith(height: 1.5),
            selectable: true,
          ),
          const SizedBox(height: NexSpacing.md),
        ],
        if (video != null) ...[
          Padding(
            padding: const EdgeInsets.only(top: NexSpacing.sm),
            child: NexYouTubePlayer(video: video, noteId: note.id),
          ),
          const SizedBox(height: NexSpacing.sm),
        ],
        NexSurface(
          key: const ValueKey('link-detail-card'),
          color: scheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(NexRadius.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              InkWell(
                key: const ValueKey('link-detail-open'),
                onTap: onOpen,
                child: Padding(
                  padding: const EdgeInsets.all(NexSpacing.md),
                  child: Row(
                    children: [
                      Icon(Icons.public, size: 18, color: scheme.primary),
                      const SizedBox(width: NexSpacing.sm),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (host != null)
                              Text(
                                video == null ? host : l10n.openOnYouTube,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textDirection: video == null
                                    ? TextDirection.ltr
                                    : null,
                                style: theme.textTheme.titleSmall,
                              ),
                            // The full address under the host, so it is possible to
                            // see where a link actually goes before following it.
                            Text(
                              url,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              textDirection: TextDirection.ltr,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Icon(
                        Icons.open_in_new,
                        size: 18,
                        color: scheme.onSurfaceVariant,
                      ),
                    ],
                  ),
                ),
              ),
              if (url.trim().isNotEmpty)
                Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(
                    NexSpacing.sm,
                    0,
                    NexSpacing.sm,
                    NexSpacing.xs,
                  ),
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: ListenableBuilder(
                      listenable: store,
                      builder: (context, _) {
                        final hasOffline = store.has(note.id);
                        return TextButton(
                          key: const ValueKey('link-detail-read'),
                          onPressed: onRead,
                          style: TextButton.styleFrom(
                            minimumSize: const Size(0, nexMinTapTarget),
                            padding: const EdgeInsetsDirectional.symmetric(
                              horizontal: NexSpacing.sm,
                              vertical: NexSpacing.xs,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(NexRadius.md),
                            ),
                          ),
                          child: Wrap(
                            crossAxisAlignment: WrapCrossAlignment.center,
                            alignment: WrapAlignment.start,
                            spacing: NexSpacing.sm,
                            runSpacing: NexSpacing.xs,
                            children: [
                              Icon(
                                hasOffline
                                    ? Icons.menu_book
                                    : Icons.menu_book_outlined,
                                size: 19,
                              ),
                              Text(l10n.readArticle),
                              if (hasOffline)
                                DecoratedBox(
                                  key: const ValueKey(
                                    'link-detail-offline-badge',
                                  ),
                                  decoration: BoxDecoration(
                                    color: scheme.surface.withValues(
                                      alpha: 0.72,
                                    ),
                                    borderRadius: BorderRadius.circular(
                                      NexRadius.pill,
                                    ),
                                  ),
                                  child: Padding(
                                    padding:
                                        const EdgeInsetsDirectional.symmetric(
                                          horizontal: NexSpacing.sm,
                                          vertical: 2,
                                        ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          Icons.offline_pin,
                                          size: 13,
                                          color: scheme.primary,
                                        ),
                                        const SizedBox(width: NexSpacing.xs),
                                        Text(
                                          l10n.readArticleOfflineBadge,
                                          style: theme.textTheme.labelSmall
                                              ?.copyWith(
                                                color: scheme.onSurface,
                                                fontWeight: FontWeight.w600,
                                              ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Everything a file note can show beyond its own name.
///
/// A file note stores a filename and a path, and for most of this app's life
/// that was all the sheet did with one: print the name, hand the path to the
/// operating system. Markdown was the single exception, rendered by a widget
/// wired to that one format by a predicate that could answer exactly one
/// question.
///
/// This is the generalisation. [NexFileKind] answers what the file is; this
/// answers what to do about it. A kind it has no answer for renders nothing
/// and leaves the row above untouched — which is the old behaviour, and the
/// right one for a format nobody here can draw.
class _FileBody extends StatelessWidget {
  final String? filename;
  const _FileBody({
    this.filename,
    required this.path,
    required this.kind,
    required this.player,
    required this.onOpen,
    this.mimeType,
    this.playerFailed = false,
  });

  final String path;
  final NexFileKind kind;
  final String? mimeType;

  /// An audio file that would not open. Said under the player, as it is for
  /// a voice note ([_DetailTypeBody]), rather than leaving the dimmed button
  /// with no reason.
  final bool playerFailed;

  /// Hands the file to the operating system — the same thing the row above
  /// does when tapped. A preview is a picture of the file, and tapping the
  /// picture should do what tapping its name does.
  final VoidCallback onOpen;

  /// Non-null once the sheet has loaded this file into the audio player.
  ///
  /// Owned by the sheet rather than created here: the player outlives any one
  /// rebuild, and a second one on the same note would play the file twice.
  final NexSteadyPosition? player;

  @override
  Widget build(BuildContext context) {
    if (kind.isText) {
      return _FileTextBody(
        path: path,
        kind: kind,
        filename: filename,
        mime: mimeType,
      );
    }
    if (kind == NexFileKind.document) {
      // DOCX becomes Markdown; PDF uses the bounded native page reader.
      if (mimeType?.split(';').first.trim().toLowerCase() ==
          'application/pdf') {
        return NexPdfReader(path: path, onOpen: onOpen);
      }
      return switch (NexFileKinds.extensionOf(path)) {
        'docx' => _DocumentBody(path: path),
        'pdf' => NexPdfReader(path: path, onOpen: onOpen),
        _ => const SizedBox.shrink(),
      };
    }
    if (kind == NexFileKind.image) return _ImageFileBody(path: path);
    if (kind == NexFileKind.video) {
      return NexVideoPlayer(path: path, onOpen: onOpen);
    }
    if (kind == NexFileKind.audio) {
      final theme = Theme.of(context);
      return Padding(
        padding: const EdgeInsets.only(top: NexSpacing.sm),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            NexVoicePlayer(path: path, steady: player),
            if (playerFailed) ...[
              const SizedBox(height: NexSpacing.xs),
              Text(
                AppLocalizations.of(context).mediaUnavailable,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.error,
                ),
              ),
            ],
          ],
        ),
      );
    }
    return const SizedBox.shrink();
  }
}

/// Reads a file off disk and shows it as what it is.
///
/// The words are not in the note. A file note stores its filename and a path,
/// so this is the one place in the app that reads a note's media back as text.
///
/// Text files supply their folded preview in the opening frame. Large tables
/// already reserve their final height while the sheet rises. Read and parse
/// those in a worker isolate so this work cannot block the movement. The
/// result is retained across ordinary sheet rebuilds.
///
/// Three outcomes, all of them said out loud. A file too large is named but
/// not rendered, and says why. A file that cannot be read reports the
/// runtime's own words: a preview that silently shows nothing is
/// indistinguishable from a file that genuinely has nothing in it, and this
/// project has paid for that confusion before.
class _FileTextBody extends StatefulWidget {
  final String? filename, mime;
  const _FileTextBody({
    this.filename,
    this.mime,
    required this.path,
    required this.kind,
  });

  final String path;

  /// One of the four [NexFileKind.isText] kinds. Each is read the same way and
  /// drawn differently — and the difference matters: a `.txt` must not go
  /// through a Markdown parser, or a shopping list whose line starts with `#`
  /// acquires a heading nobody typed.
  final NexFileKind kind;

  /// Past this, the file is named but not rendered.
  static const maxBytes = 512 * 1024;

  /// Past this many rows a table is drawn short and says so.
  static const maxRows = 200;

  @override
  State<_FileTextBody> createState() => _FileTextBodyState();
}

class _FileTextPreview {
  const _FileTextPreview({
    this.text,
    this.error,
    this.tooLarge = false,
    this.missing = false,
    this.rows = const [],
    this.omittedRows = 0,
  });

  final String? text;
  final String? error;
  final bool tooLarge;
  final bool missing;
  final List<List<String>> rows;
  final int omittedRows;
}

_FileTextPreview _readFileText(
  String path,
  NexFileKind kind, {
  bool skipStat = false,
}) {
  try {
    if (!skipStat) {
      final stat = FileStat.statSync(path);
      if (stat.type == FileSystemEntityType.notFound) {
        return const _FileTextPreview(missing: true);
      }
      if (stat.size > _FileTextBody.maxBytes) {
        return const _FileTextPreview(tooLarge: true);
      }
    }
    final text = File(path).readAsStringSync();
    if (kind != NexFileKind.table) return _FileTextPreview(text: text);
    final rows = NexDelimitedText.parse(
      text,
      delimiter: NexDelimitedText.delimiterFor(NexFileKinds.extensionOf(path)),
    );
    return _FileTextPreview(
      text: text,
      rows: rows.take(_FileTextBody.maxRows).toList(),
      omittedRows: math.max(0, rows.length - _FileTextBody.maxRows),
    );
  } catch (error) {
    return _FileTextPreview(error: '$error');
  }
}

Future<_FileTextPreview> _readLargeFileText(
  String path,
  NexFileKind kind,
) async {
  try {
    return await Isolate.run(() => _readFileText(path, kind));
  } catch (error) {
    return _FileTextPreview(error: '$error');
  }
}

class _FileTextBodyState extends State<_FileTextBody> {
  _FileTextPreview? _preview;
  int _generation = 0;
  bool _deferred = false;

  /// Large tables are read out of the UI isolate, keeping their reserved
  /// height until the opening animation has ended.
  static const _workerAbove = 8 * 1024;

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void didUpdateWidget(_FileTextBody old) {
    super.didUpdateWidget(old);
    if (old.path != widget.path || old.kind != widget.kind) _start();
  }

  void _start() {
    final generation = ++_generation;
    final path = widget.path;
    final kind = widget.kind;
    _deferred = false;
    final FileStat stat;
    try {
      stat = FileStat.statSync(path);
    } catch (error) {
      _preview = _FileTextPreview(error: '$error');
      return;
    }
    if (stat.type == FileSystemEntityType.notFound) {
      _preview = const _FileTextPreview(missing: true);
      return;
    }
    if (stat.size > _FileTextBody.maxBytes) {
      _preview = const _FileTextPreview(tooLarge: true);
      return;
    }
    if (kind != NexFileKind.table || stat.size <= _workerAbove) {
      _preview = _readFileText(path, kind, skipStat: true);
      return;
    }
    _preview = null;
    _deferred = true;
    final read = _readLargeFileText(path, kind);
    // Start the read now, but wait for the route for the expensive layout.
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted || generation != _generation) return;
      await nexRouteOpened(context);
      final result = await read;
      if (!mounted || generation != _generation) return;
      setState(() {
        _deferred = false;
        _preview = result;
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final quiet = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    if (_deferred) {
      // The height the table will take, more or less: a big table fills
      // the sheet, so the sheet rises at the size it will stay.
      return SizedBox(height: MediaQuery.sizeOf(context).height);
    }
    final preview = _preview!;
    if (preview.missing) {
      return Padding(
        padding: const EdgeInsets.only(top: NexSpacing.sm),
        child: Text(l10n.mediaUnavailable, style: quiet),
      );
    }
    if (preview.tooLarge) {
      return Padding(
        padding: const EdgeInsets.only(top: NexSpacing.sm),
        child: Text(l10n.filePreviewTooLarge, style: quiet),
      );
    }
    if (preview.error != null) {
      return Padding(
        padding: const EdgeInsets.only(top: NexSpacing.sm),
        child: Text(l10n.filePreviewUnreadable(preview.error!), style: quiet),
      );
    }
    // Check meaningful content without altering the file's original text:
    // slicing relies on preserving leading/trailing whitespace and blank lines.
    final text = preview.text ?? '';
    if (!_hasNonWhitespace(text)) return const SizedBox.shrink();
    return _FadeIn(
      child: Padding(
        padding: const EdgeInsets.only(top: NexSpacing.sm),
        child: switch (widget.kind) {
          NexFileKind.plainText when NexCodeLanguage.looksLikeDiff(text) =>
            _CodeBlock(text, NexCodeLanguage.diff),
          NexFileKind.markdown || NexFileKind.plainText => FoldedNote(
            text: text,
            markdown: widget.kind == NexFileKind.markdown,
            onTapLink: _openHref,
            onHoldLink: (href, at) =>
                unawaited(_showLinkMenu(context, href, at)),
            onCopyCode: (code) => unawaited(_copyCodeSpan(context, code)),
          ),
          NexFileKind.table when preview.rows.isNotEmpty => _DelimitedTable(
            rows: preview.rows,
            omitted: preview.omittedRows,
          ),
          // A table whose parse produced nothing is still a text file, and
          // showing its source beats showing an empty frame.
          NexFileKind.table => _CodeBlock(text, NexCodeLanguage.plainText),
          NexFileKind.code => _CodeBlock(
            text,
            NexCodeLanguage.forSource(
                  text,
                  NexFileKinds.extensionOf(widget.filename ?? widget.path),
                  widget.mime,
                ) ??
                nexSuggestCodeLanguage(text) ??
                NexCodeLanguage.plainText,
          ),
          _ => const SizedBox.shrink(),
        },
      ),
    );
  }
}

/// Completes once the route [context] sits in has finished its opening
/// animation — at once if it already has, or if there is none.
Future<void> nexRouteOpened(BuildContext context) {
  final animation = ModalRoute.of(context)?.animation;
  if (animation == null || !animation.isAnimating) return Future.value();
  final done = Completer<void>();
  late final AnimationStatusListener listener;
  listener = (status) {
    if (status == AnimationStatus.forward) return;
    animation.removeStatusListener(listener);
    if (!done.isCompleted) done.complete();
  };
  animation.addStatusListener(listener);
  return done.future;
}

/// A short fade, so text that arrives after the sheet has opened eases in
/// rather than appearing in a single frame.
class _FadeIn extends StatelessWidget {
  const _FadeIn({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: 1),
    duration: NexMotion.of(context, NexMotion.standard),
    curve: NexMotion.curve,
    builder: (context, value, child) => Opacity(opacity: value, child: child),
    child: child,
  );
}

/// Copies a tapped `code` span and says so.
///
/// Silently would not do: a tap that copied and a tap that missed look exactly
/// the same, and the second is the more likely of the two on a span two
/// characters wide.
Future<void> _copyCodeSpan(BuildContext context, String code) async {
  final message = AppLocalizations.of(context).copied;
  await Clipboard.setData(ClipboardData(text: code));
  if (!context.mounted) return;
  nexShowBanner(context, message: message);
}

/// The schemes a tapped link in a note may hand to the system.
@visibleForTesting
const nexFollowableLinkSchemes = {'http', 'https', 'mailto', 'tel'};

enum _LinkAction { open, copy }

Future<void> _showLinkMenu(BuildContext context, String href, Offset at) async {
  final l10n = AppLocalizations.of(context);
  final overlay = Overlay.of(context).context.findRenderObject()! as RenderBox;
  final point = overlay.globalToLocal(at);
  final canOpen = nexFollowableLinkSchemes.contains(Uri.tryParse(href)?.scheme);
  final action = await nexShowContextMenu<_LinkAction>(
    context: context,
    position: RelativeRect.fromRect(
      Rect.fromLTWH(point.dx, point.dy, 1, 1),
      Offset.zero & overlay.size,
    ),
    items: [
      nexMenuItem(
        value: _LinkAction.open,
        enabled: canOpen,
        icon: Icons.open_in_new,
        label: l10n.openLink,
      ),
      nexMenuItem(
        value: _LinkAction.copy,
        icon: Icons.copy_outlined,
        label: l10n.copyLink,
      ),
    ],
  );
  if (!context.mounted) return;
  switch (action) {
    case _LinkAction.open:
      await _openHref(href);
    case _LinkAction.copy:
      await _copyCodeSpan(context, href);
    case null:
      break;
  }
}

/// Follows a link out of rendered Markdown — a note's own body, or a file
/// shown inside one.
///
/// A schemeless href is ignored rather than guessed at: `[x](notes/plan.md)`
/// is a relative path in somebody's repository, and handing it to the OS as a
/// URL opens nothing at best.
///
/// Only web, mail and phone links are followed (SEC-05) — the rule the
/// sponsor card already keeps for remote content. A note's text can arrive
/// from a share, a fetched page or a converted file, and an `intent://` or
/// app deep link dressed as `[a website](…)` launches an installed app, not
/// a page.
Future<void> _openHref(String href) async {
  final uri = Uri.tryParse(href);
  if (uri == null || !nexFollowableLinkSchemes.contains(uri.scheme)) return;
  try {
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  } catch (_) {
    // No handler for this scheme on this device. The link stays a link.
  }
}
