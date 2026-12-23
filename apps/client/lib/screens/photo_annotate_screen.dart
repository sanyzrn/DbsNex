import '../platform/crash_reporter.dart';

import 'dart:async';
import 'dart:io' show Platform;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show compute;
import 'package:flutter/material.dart';
import 'package:nex_core/nex_core.dart' show nexDigits;
import 'package:nex_ui/nex_ui.dart';
import 'package:flutter/rendering.dart';

import '../l10n/app_localizations.dart';
import '../platform/editor_drafts.dart';
import '../platform/photo_encoding.dart';

import 'package:crypto/crypto.dart';

import '../widgets/draft_guard.dart';
import '../widgets/nex_banner.dart';
import '../widgets/nex_dialog.dart';
import '../widgets/photo_editor_theme.dart';

part 'photo_annotation_painter.dart';

enum _Mode { draw, text }

const _palette = [
  Colors.white,
  Colors.black,
  Color(0xFFEF4444),
  Color(0xFFFACC15),
  Color(0xFF22C55E),
  Color(0xFF3B82F6),
];

sealed class _Mark {
  const _Mark();
}

String _sha256Hex(Uint8List bytes) => sha256.convert(bytes).toString();

class _Stroke extends _Mark {
  _Stroke({required this.color, required this.width}) : points = [];
  final Color color;
  final double width;
  final List<Offset> points;

  Path? _curve;
  int _builtCount = 0;

  void addPoint(Offset point) {
    points.add(point);
    final count = points.length;
    if (count == 2) {
      _curve = Path()..moveTo(points[0].dx, points[0].dy);
      _builtCount = 1;
    } else if (count >= 3) {
      final curve = _curve!;
      final prev = points[count - 2];
      final mid = (prev + point) / 2;
      curve.quadraticBezierTo(prev.dx, prev.dy, mid.dx, mid.dy);
      _builtCount = count - 1;
    }
  }

  void draw(Canvas canvas, Paint paint) {
    final count = points.length;
    if (count == 0) return;
    paint
      ..color = color
      ..strokeWidth = width;
    if (count == 1) {
      paint.style = PaintingStyle.fill;
      canvas.drawCircle(points.first, width / 2, paint);
      return;
    }
    if (_curve == null || _builtCount != count - 1) {
      final curve = Path()..moveTo(points.first.dx, points.first.dy);
      for (var i = 1; i < count - 1; i++) {
        final mid = (points[i] + points[i + 1]) / 2;
        curve.quadraticBezierTo(points[i].dx, points[i].dy, mid.dx, mid.dy);
      }
      _curve = curve;
      _builtCount = count - 1;
    }
    paint.style = PaintingStyle.stroke;
    // Draw the cached curve plus the final short segment to the latest point
    // without copying or rebuilding the whole path on every pan update.
    canvas.drawPath(_curve!, paint);
    final lastMid = count == 2
        ? points.first
        : (points[count - 2] + points[count - 1]) / 2;
    canvas.drawLine(lastMid, points.last, paint);
  }
}

class _TextMark extends _Mark {
  _TextMark({
    required this.text,
    required Offset position,
    required this.color,
    this.size = _defaultTextSize,
  }) : positionNotifier = ValueNotifier<Offset>(position);
  String text;
  final ValueNotifier<Offset> positionNotifier;

  /// Where the middle of the label is: where the finger was.
  Offset get position => positionNotifier.value;
  set position(Offset value) => positionNotifier.value = value;
  final Color color;
  final double size;

  void dispose() => positionNotifier.dispose();
}

const _defaultTextSize = 24.0;

/// Freehand drawing and draggable text labels on top of a photo, reached
/// optionally from [PhotoCropScreen] after the crop is confirmed — cropping
/// first means a stroke never ends up outside the frame a later crop removes.
///
/// Returns the composited photo in JPEG for a JPEG crop and PNG otherwise.
/// With no marks, returns the plain crop.
class PhotoAnnotateScreen extends StatefulWidget {
  const PhotoAnnotateScreen({
    super.key,
    required this.image,
    this.drafts,
    this.draftKey = 'photo-new',
    this.legacyCrop = false,
  });

  final Uint8List image;
  final EditorDrafts? drafts;
  final String draftKey;

  /// Keeps the recovered crop byte-identical when its marks are saved again.
  final bool legacyCrop;

  @override
  State<PhotoAnnotateScreen> createState() => _PhotoAnnotateScreenState();
}

class _PhotoAnnotateScreenState extends State<PhotoAnnotateScreen>
    with NexDraftGuard<PhotoAnnotateScreen> {
  @override
  bool get hasUnsavedChanges => _hasChanges;
  String get _draftKey => '${widget.draftKey}-annotation';
  String? _imageHash;
  Future<String>? _imageHashFuture;

  Future<String> _ensureImageHash() {
    if (_imageHash != null) return Future.value(_imageHash!);
    return _imageHashFuture ??= Platform.environment.containsKey('FLUTTER_TEST')
        ? Future.value(_imageHash = _sha256Hex(widget.image))
        : compute(_sha256Hex, widget.image).then((hash) => _imageHash = hash);
  }

  @override
  void discardDraft() => widget.drafts?.clear(_draftKey);
  void _snapshot() {
    final drafts = widget.drafts;
    if (drafts == null) return;
    final box = _boundaryKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || box.size.width <= 0) return;
    final width = box.size.width;
    final hash = _imageHash;
    if (hash == null) {
      unawaited(
        _ensureImageHash().then((_) {
          if (mounted) _snapshot();
        }),
      );
      return;
    }
    drafts.writeSoon(_draftKey, {
      'version': 2,
      if (widget.legacyCrop) 'legacyCrop': true,
      'image': hash,
      'marks': [
        for (final mark in _marks)
          switch (mark) {
            _Stroke() => {
              'kind': 'stroke',
              'color': mark.color.toARGB32(),
              'width': mark.width / width,
              'points': [
                for (final point in mark.points)
                  [point.dx / width, point.dy / width],
              ],
            },
            _TextMark() => {
              'kind': 'text',
              'color': mark.color.toARGB32(),
              'text': mark.text,
              'x': mark.position.dx / width,
              'y': mark.position.dy / width,
              'size': mark.size / width,
            },
          },
      ],
    });
  }

  Future<void> _restoreMarks() async {
    final drafts = widget.drafts;
    if (drafts == null) return;
    final d = drafts.read(_draftKey);
    final box = _boundaryKey.currentContext?.findRenderObject() as RenderBox?;
    if (d == null || box == null) return;
    final hash = await _ensureImageHash();
    if (!mounted || d['image'] != hash) return;
    final width = box.size.width;
    final marks = <_Mark>[];
    try {
      for (final mark in d['marks'] as List) {
        final color = Color(mark['color'] as int);
        if (mark['kind'] == 'stroke') {
          final stroke = _Stroke(
            color: color,
            width: (mark['width'] as num).toDouble() * width,
          );
          for (final point in mark['points'] as List) {
            stroke.addPoint(
              Offset(
                (point[0] as num).toDouble() * width,
                (point[1] as num).toDouble() * width,
              ),
            );
          }
          marks.add(stroke);
        } else {
          final size = (mark['size'] as num?)?.toDouble();
          marks.add(
            _TextMark(
              text: mark['text'] as String,
              color: color,
              size: size == null ? _defaultTextSize : size * width,
              position: Offset(
                (mark['x'] as num).toDouble() * width,
                (mark['y'] as num).toDouble() * width,
              ),
            ),
          );
        }
      }
      if (mounted) {
        setState(() {
          _marks.addAll(marks);
          _strokes.addAll(marks.whereType<_Stroke>());
        });
      }
    } catch (_) {
      for (final mark in marks) {
        if (mark is _TextMark) mark.dispose();
      }
      /* Preserve unreadable draft for recovery. */
    }
  }

  final _boundaryKey = GlobalKey();
  _Mode _mode = _Mode.draw;
  Color _color = _palette.first;
  final _strokeWidth = ValueNotifier<double>(6);
  final _textSize = ValueNotifier<double>(_defaultTextSize);
  final List<_Mark> _marks = [];
  final List<_Stroke> _strokes = [];

  /// What undo took, newest last, for redo. Emptied by any new mark.
  final List<_Mark> _undone = [];

  /// Repaints the strokes as a finger moves, without rebuilding the screen:
  /// every movement used to rebuild everything, the photo and the controls
  /// included.
  final _ink = ValueNotifier<int>(0);

  void _disposeUndone() {
    for (final mark in _undone) {
      if (mark is _TextMark) mark.dispose();
    }
    _undone.clear();
  }

  @override
  void dispose() {
    for (final mark in _marks) {
      if (mark is _TextMark) mark.dispose();
    }
    _disposeUndone();
    _strokeWidth.dispose();
    _textSize.dispose();
    _ink.dispose();
    super.dispose();
  }

  bool _saving = false;
  int? _nativeWidth;
  int? _nativeHeight;

  @override
  void initState() {
    super.initState();
    if (widget.drafts != null) {
      unawaited(_ensureImageHash());
    }
    unawaited(
      _readNativeSize().then((_) {
        if (mounted) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) unawaited(_restoreMarks());
          });
        }
      }),
    );
  }

  Future<void> _readNativeSize() async {
    ui.ImmutableBuffer? buffer;
    ui.ImageDescriptor? descriptor;
    try {
      buffer = await ui.ImmutableBuffer.fromUint8List(widget.image);
      descriptor = await ui.ImageDescriptor.encoded(buffer);
      if (!mounted) return;
      setState(() {
        _nativeWidth = descriptor!.width;
        _nativeHeight = descriptor.height;
      });
    } catch (error) {
      unawaited(NexCrashLog.handled('photo.annotate.open', error));
      if (mounted) {
        nexShowBanner(
          context,
          kind: NexBannerKind.failed,
          message: AppLocalizations.of(context).photoEditFailed,
        );
      }
    } finally {
      descriptor?.dispose();
      buffer?.dispose();
    }
  }

  bool get _hasChanges => _marks.isNotEmpty;

  @override
  Future<void> requestDiscard() async {
    if (_saving) return;
    await super.requestDiscard();
  }

  void _onPanStart(DragStartDetails details) {
    final stroke = _Stroke(color: _color, width: _strokeWidth.value)
      ..addPoint(details.localPosition);
    setState(() {
      _disposeUndone();
      _marks.add(stroke);
      _strokes.add(stroke);
    });
  }

  void _onPanUpdate(DragUpdateDetails details) {
    if (_marks.isEmpty) return;
    final last = _marks.last;
    if (last is! _Stroke) return;
    last.addPoint(details.localPosition);
    _ink.value++;
  }

  /// A tap with the pen is a dot. It used to be nothing: a stroke only
  /// began once a finger moved.
  void _dot(Offset position) {
    final stroke = _Stroke(color: _color, width: _strokeWidth.value)
      ..addPoint(position);
    setState(() {
      _disposeUndone();
      _marks.add(stroke);
      _strokes.add(stroke);
    });
    _snapshot();
  }

  Future<void> _placeText(Offset position) async {
    final text = await nexShowDialog<String>(
      context: context,
      builder: (_) => const _AnnotationTextDialog(),
    );
    if (!mounted || text == null || text.trim().isEmpty) return;
    setState(() {
      _disposeUndone();
      _marks.add(
        _TextMark(
          text: text.trim(),
          position: position,
          color: _color,
          size: _textSize.value,
        ),
      );
    });
    _snapshot();
  }

  /// A label held: change its words, or take it off.
  Future<void> _editText(_TextMark mark) async {
    final text = await nexShowDialog<String>(
      context: context,
      builder: (_) => _AnnotationTextDialog(initial: mark.text),
    );
    if (!mounted || text == null) return;
    setState(() {
      if (text.trim().isEmpty) {
        _marks.remove(mark);
        mark.dispose();
      } else {
        mark.text = text.trim();
      }
    });
    _snapshot();
  }

  void _undo() {
    if (_marks.isEmpty) return;
    setState(() {
      final removed = _marks.removeLast();
      if (removed is _Stroke) _strokes.removeLast();
      _undone.add(removed);
    });
    _snapshot();
  }

  void _redo() {
    if (_undone.isEmpty) return;
    setState(() {
      final restored = _undone.removeLast();
      _marks.add(restored);
      if (restored is _Stroke) _strokes.add(restored);
    });
    _snapshot();
  }

  Future<void> _clear() async {
    if (_marks.isEmpty) return;
    final l10n = AppLocalizations.of(context);
    final confirmed = await nexShowDialog<bool>(
      context: context,
      builder: (context) => NexAlertDialog(
        title: Text(l10n.annotateClear),
        content: NexDialogBody(child: Text(l10n.annotateClearConfirm)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: TextButton.styleFrom(
              foregroundColor: Theme.of(context).colorScheme.error,
            ),
            child: Text(l10n.annotateClear),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    setState(() {
      _disposeUndone();
      for (final mark in _marks) {
        if (mark is _TextMark) mark.dispose();
      }
      _marks.clear();
      _strokes.clear();
    });
    _snapshot();
  }

  Future<void> _done() async {
    if (_saving || _nativeWidth == null || _nativeHeight == null) return;
    if (!_hasChanges) {
      Navigator.of(context).pop(widget.image);
      return;
    }
    setState(() => _saving = true);
    ui.Image? rendered;
    try {
      // A fast tap after drawing can arrive before the last stroke is painted.
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted) return;
      final boundary =
          _boundaryKey.currentContext!.findRenderObject()
              as RenderRepaintBoundary;
      // Captured at the source photo's own resolution, not the screen's —
      // otherwise every annotated photo would be downgraded to whatever the
      // device happened to render it at.
      //
      // A hair under the exact ratio: the capture is sized by rounding
      // width × ratio *up*, and a ratio that came out a rounding error high
      // gave a photo one pixel wider than it went in.
      final pixelRatio = (_nativeWidth! - 0.01) / boundary.size.width;
      rendered = await boundary.toImage(pixelRatio: pixelRatio);
      final jpeg = photoExtension(widget.image) == '.jpg';
      final data = await rendered.toByteData(
        format: jpeg
            ? ui.ImageByteFormat.rawStraightRgba
            : ui.ImageByteFormat.png,
      );
      final pixels = data!.buffer.asUint8List(
        data.offsetInBytes,
        data.lengthInBytes,
      );
      final bytes = jpeg
          ? await compute(encodeAnnotatedJpeg, (
              rgba: pixels,
              width: rendered.width,
              height: rendered.height,
            ))
          : pixels;
      if (!mounted) return;
      Navigator.of(context).pop(bytes);
    } catch (error) {
      unawaited(NexCrashLog.handled('photo.annotate.save', error));
      if (mounted) {
        nexShowBanner(
          context,
          kind: NexBannerKind.failed,
          message: AppLocalizations.of(context).photoEditFailed,
        );
      }
    } finally {
      rendered?.dispose();
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final ratio = _nativeWidth == null || _nativeHeight == null
        ? 1.0
        : _nativeWidth! / _nativeHeight!;
    final drawing = _mode == _Mode.draw;
    return NexPhotoEditorTheme(
      child: guardDraft(
        AbsorbPointer(
          absorbing: _saving,
          child: Scaffold(
            backgroundColor: Colors.black,
            appBar: AppBar(
              backgroundColor: Colors.transparent,
              foregroundColor: Colors.white,
              elevation: 0,
              title: Text(l10n.annotateTitle),
              leading: IconButton(
                tooltip: l10n.closeLabel,
                onPressed: requestDiscard,
                icon: const Icon(Icons.close),
              ),
              actions: [
                IconButton(
                  tooltip: l10n.annotateUndo,
                  icon: const Icon(Icons.undo),
                  onPressed: _marks.isEmpty ? null : _undo,
                ),
                IconButton(
                  tooltip: l10n.annotateRedo,
                  icon: const Icon(Icons.redo),
                  onPressed: _undone.isEmpty ? null : _redo,
                ),
                IconButton(
                  tooltip: l10n.annotateClear,
                  icon: const Icon(Icons.delete_outline),
                  onPressed: _marks.isEmpty ? null : _clear,
                ),
              ],
            ),
            body: Column(
              children: [
                Expanded(
                  child: Center(
                    child: AspectRatio(
                      aspectRatio: ratio,
                      child: RepaintBoundary(
                        key: _boundaryKey,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            RepaintBoundary(
                              child: Image.memory(
                                widget.image,
                                fit: BoxFit.contain,
                              ),
                            ),
                            GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onPanStart: drawing ? _onPanStart : null,
                              onPanUpdate: drawing ? _onPanUpdate : null,
                              onPanEnd: (_) => _snapshot(),
                              onPanCancel: _snapshot,
                              onTapUp: (d) => drawing
                                  ? _dot(d.localPosition)
                                  : unawaited(_placeText(d.localPosition)),
                              child: RepaintBoundary(
                                child: CustomPaint(
                                  key: const ValueKey('annotate-canvas'),
                                  painter: _StrokePainter(
                                    _strokes,
                                    repaint: _ink,
                                  ),
                                ),
                              ),
                            ),
                            for (final mark in _marks.whereType<_TextMark>())
                              ValueListenableBuilder<Offset>(
                                valueListenable: mark.positionNotifier,
                                builder: (context, position, child) =>
                                    Positioned(
                                      left: position.dx,
                                      top: position.dy,
                                      // Centred on where the finger was, not hung
                                      // below and beside it.
                                      child: child!,
                                    ),
                                child: FractionalTranslation(
                                  translation: const Offset(-0.5, -0.5),
                                  child: GestureDetector(
                                    onLongPress: () =>
                                        unawaited(_editText(mark)),
                                    onPanEnd: (_) => _snapshot(),
                                    onPanUpdate: (d) {
                                      final boundary =
                                          _boundaryKey.currentContext
                                                  ?.findRenderObject()
                                              as RenderBox?;
                                      if (boundary == null) return;
                                      final next = mark.position + d.delta;
                                      mark.position = Offset(
                                        next.dx.clamp(0, boundary.size.width),
                                        next.dy.clamp(0, boundary.size.height),
                                      );
                                    },
                                    child: Text(
                                      mark.text,
                                      textDirection: nexDirectionOf(mark.text),
                                      style: TextStyle(
                                        color: mark.color,
                                        fontSize: mark.size,
                                        fontWeight: FontWeight.w700,
                                        shadows: const [
                                          Shadow(
                                            blurRadius: 4,
                                            color: Colors.black87,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                if (!drawing)
                  Padding(
                    padding: const EdgeInsets.all(NexSpacing.sm),
                    child: Text(
                      _marks.any((mark) => mark is _TextMark)
                          ? l10n.annotateEditTextHint
                          : l10n.annotateTapToPlaceText,
                      style: const TextStyle(color: Colors.white70),
                    ),
                  ),
                SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(
                      NexSpacing.md,
                      NexSpacing.sm,
                      NexSpacing.md,
                      NexSpacing.md,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: SegmentedButton<_Mode>(
                                segments: [
                                  ButtonSegment(
                                    value: _Mode.draw,
                                    icon: const Icon(Icons.brush_outlined),
                                    label: Text(l10n.annotateDraw),
                                  ),
                                  ButtonSegment(
                                    value: _Mode.text,
                                    icon: const Icon(Icons.text_fields),
                                    label: Text(l10n.annotateText),
                                  ),
                                ],
                                selected: {_mode},
                                onSelectionChanged: (selection) =>
                                    setState(() => _mode = selection.first),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: NexSpacing.sm),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            for (final (index, swatch) in _palette.indexed)
                              Semantics(
                                button: true,
                                selected: _color == swatch,
                                label: l10n.annotateColor(
                                  const [
                                    'white',
                                    'black',
                                    'red',
                                    'yellow',
                                    'green',
                                    'blue',
                                  ][index],
                                ),
                                child: InkResponse(
                                  onTap: () => setState(() => _color = swatch),
                                  child: SizedBox.square(
                                    dimension: nexMinTapTarget,
                                    child: Center(
                                      child: AnimatedContainer(
                                        duration: NexMotion.fast,
                                        width: _color == swatch ? 32 : 26,
                                        height: _color == swatch ? 32 : 26,
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          color: swatch,
                                          border: Border.all(
                                            color: _color == swatch
                                                ? Colors.white
                                                : Colors.white24,
                                            width: _color == swatch ? 3 : 1,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                        // One slider for both: the pen's width while
                        // drawing, the size of new text while placing it —
                        // with the mark it makes drawn beside it.
                        ValueListenableBuilder<double>(
                          valueListenable: drawing ? _strokeWidth : _textSize,
                          builder: (context, value, _) => Row(
                            children: [
                              SizedBox.square(
                                dimension: 44,
                                child: Center(
                                  child: drawing
                                      ? AnimatedContainer(
                                          duration: NexMotion.fast,
                                          width: value + 2,
                                          height: value + 2,
                                          decoration: BoxDecoration(
                                            shape: BoxShape.circle,
                                            color: _color,
                                            border: Border.all(
                                              color: Colors.white38,
                                            ),
                                          ),
                                        )
                                      : Text(
                                          'Aa',
                                          style: TextStyle(
                                            color: _color,
                                            fontSize: value * 0.7,
                                            fontWeight: FontWeight.w700,
                                            shadows: const [
                                              Shadow(
                                                blurRadius: 3,
                                                color: Colors.black,
                                              ),
                                            ],
                                          ),
                                        ),
                                ),
                              ),
                              Expanded(
                                child: Slider(
                                  semanticFormatterCallback: (v) =>
                                      '${drawing ? l10n.annotateStrokeWidth : l10n.annotateSize}: '
                                      '${nexDigits('${v.round()}', persian: l10n.localeName == 'fa')}',
                                  value: value,
                                  min: drawing ? 2 : 14,
                                  max: drawing ? 24 : 56,
                                  onChanged: (v) {
                                    if (drawing) {
                                      _strokeWidth.value = v;
                                    } else {
                                      _textSize.value = v;
                                    }
                                  },
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: NexSpacing.xs),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton.icon(
                            onPressed: _saving || _nativeWidth == null
                                ? null
                                : _done,
                            icon: _saving
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(Icons.check),
                            label: Text(l10n.annotateDone),
                            style: FilledButton.styleFrom(
                              minimumSize: const Size.fromHeight(52),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AnnotationTextDialog extends StatefulWidget {
  const _AnnotationTextDialog({this.initial});

  /// The label's words when one is being changed; null for a new one.
  final String? initial;

  @override
  State<_AnnotationTextDialog> createState() => _AnnotationTextDialogState();
}

class _AnnotationTextDialogState extends State<_AnnotationTextDialog> {
  late final _text = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return NexAlertDialog(
      content: NexAutoDirection(
        controller: _text,
        builder: (context, direction) => TextField(
          controller: _text,
          autofocus: true,
          textDirection: direction,
          textAlign: TextAlign.start,
          selectionWidthStyle: ui.BoxWidthStyle.tight,
          contextMenuBuilder: nexReadingMenu,
          decoration: InputDecoration(hintText: l10n.annotateTextHint),
        ),
      ),
      actions: [
        // Changing a label can also take it off; an empty answer does too.
        if (widget.initial != null)
          TextButton(
            onPressed: () => Navigator.pop(context, ''),
            child: Text(l10n.annotateDelete),
          ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, _text.text),
          child: Text(l10n.save),
        ),
      ],
    );
  }
}
