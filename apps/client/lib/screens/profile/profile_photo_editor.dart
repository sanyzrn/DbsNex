import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:nex_ui/nex_ui.dart';

import '../../l10n/app_localizations.dart';
import '../../platform/crash_reporter.dart';
import '../../platform/photo_encoding.dart';
import '../../widgets/nex_banner.dart';
import '../../widgets/photo_editor_theme.dart';
import '../photo_crop_image.dart';

/// The guide stays fixed. All gestures and edits operate on one decoded
/// preview, and only confirmation touches the original pixels.
class ProfilePhotoEditor extends StatefulWidget {
  const ProfilePhotoEditor({super.key, required this.image});
  final Uint8List image;

  @override
  State<ProfilePhotoEditor> createState() => _ProfilePhotoEditorState();
}

class _ProfilePhotoEditorState extends State<ProfilePhotoEditor>
    with SingleTickerProviderStateMixin {
  PhotoCropPreview? _preview;
  late final _motion = AnimationController(vsync: this);
  bool _saving = false;
  bool _mirroring = false;
  bool _editing = false;
  int _turns = 0;
  bool _flipped = false;

  // Oriented original pixels relative to the centre of the guide.
  final _frame = ValueNotifier((pan: Offset.zero, zoom: 1.0));
  Offset get _pan => _frame.value.pan;
  double get _zoom => _frame.value.zoom;
  double _startZoom = 1;
  Offset _anchor = Offset.zero;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final preview = await PhotoCropPreview.decode(widget.image);
      if (!mounted) {
        preview.dispose();
        return;
      }
      setState(() => _preview = preview);
    } catch (error) {
      unawaited(NexCrashLog.handled('profile.preview', error));
      if (!mounted) return;
      Navigator.of(context).pop();
      _failed();
    }
  }

  void _failed() => nexShowBanner(
    context,
    kind: NexBannerKind.failed,
    message: AppLocalizations.of(context).photoEditFailed,
  );

  @override
  void dispose() {
    _frame.dispose();
    _motion.dispose();
    _preview?.dispose();
    super.dispose();
  }

  Size get _size {
    final original = _preview!.originalSize;
    return _turns.isOdd ? original.flipped : original;
  }

  double get _side => _size.shortestSide / _zoom;

  void _move(ScaleUpdateDetails event, Size viewport, double diameter) {
    final zoom = (_startZoom * event.scale).clamp(
      1.0,
      math.min(8.0, _size.shortestSide),
    );
    final side = _size.shortestSide / zoom;
    final focal = event.localFocalPoint - viewport.center(Offset.zero);
    final pan = focal * (side / diameter) - _anchor;
    final dx = (_size.width - side) / 2;
    final dy = (_size.height - side) / 2;
    _frame.value = (
      zoom: zoom.toDouble(),
      pan: Offset(pan.dx.clamp(-dx, dx), pan.dy.clamp(-dy, dy)),
    );
  }

  Future<void> _edit({required bool mirror}) async {
    if (_editing || _saving || _preview == null) return;
    final duration = NexMotion.of(
      context,
      mirror ? NexMotion.standard : NexMotion.pop,
    );
    if (duration != Duration.zero) {
      setState(() {
        _editing = true;
        _mirroring = mirror;
      });
      _motion.duration = duration;
      try {
        await _motion.forward(from: 0).orCancel;
      } on TickerCanceled {
        return;
      }
    }
    if (!mounted) return;
    setState(() {
      if (mirror) {
        // Screen-space mirror after rotation: F R(t) = R(-t) F.
        _turns = (-_turns) % 4;
        _flipped = !_flipped;
        _frame.value = (zoom: _zoom, pan: Offset(-_pan.dx, _pan.dy));
      } else {
        _turns = (_turns + 1) % 4;
        _frame.value = (zoom: _zoom, pan: Offset(-_pan.dy, _pan.dx));
      }
      _editing = false;
    });
  }

  Future<void> _save() async {
    if (_saving || _editing || _preview == null) return;
    setState(() => _saving = true);
    final side = _side.round().clamp(1, _size.shortestSide.toInt());
    final center = _size.center(Offset.zero) - _pan;
    try {
      final result = await compute(_export, (
        bytes: widget.image,
        turns: _turns,
        flip: _flipped,
        x: (center.dx - side / 2).round().clamp(0, _size.width.toInt() - side),
        y: (center.dy - side / 2).round().clamp(0, _size.height.toInt() - side),
        side: side,
      ));
      if (mounted) Navigator.of(context).pop(result);
    } catch (error) {
      unawaited(NexCrashLog.handled('profile.crop', error));
      if (!mounted) return;
      setState(() => _saving = false);
      _failed();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final preview = _preview;
    final blocked = _saving || _editing;
    return NexPhotoEditorTheme(
      child: PopScope(
        canPop: !_saving,
        child: Scaffold(
          backgroundColor: Colors.black,
          appBar: NexAppBar(
            backgroundColor: Colors.transparent,
            foregroundColor: Colors.white,
            title: Text(
              l.profilePhotoTitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            leading: IconButton(
              tooltip: l.cropCancel,
              icon: const Icon(Icons.close),
              onPressed: _saving ? null : () => Navigator.pop(context),
            ),
          ),
          body: SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: NexSpacing.lg,
                vertical: NexSpacing.sm,
              ),
              child: preview == null
                  ? const Center(child: CircularProgressIndicator())
                  : LayoutBuilder(
                      builder: (context, constraints) {
                        final viewport = constraints.biggest;
                        final diameter = viewport.shortestSide * .94;
                        if (diameter <= 0) return const SizedBox.shrink();
                        return IgnorePointer(
                          ignoring: blocked,
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onScaleStart: (event) {
                              _startZoom = _zoom;
                              _anchor =
                                  (event.localFocalPoint -
                                          viewport.center(Offset.zero)) *
                                      (_side / diameter) -
                                  _pan;
                            },
                            onScaleUpdate: (event) =>
                                _move(event, viewport, diameter),
                            child: RepaintBoundary(
                              key: const ValueKey('profile-photo-frame'),
                              child: CustomPaint(
                                size: viewport,
                                painter: _AvatarPainter(
                                  preview,
                                  _turns,
                                  _flipped,
                                  _frame,
                                  diameter,
                                  _editing
                                      ? _motion
                                      : kAlwaysDismissedAnimation,
                                  _mirroring,
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ),
          bottomNavigationBar: SafeArea(
            top: false,
            minimum: const EdgeInsets.all(NexSpacing.md),
            child: _AvatarTools(
              enabled: preview != null && !_saving,
              saving: _saving,
              flipped: _flipped,
              onRotate: () => _edit(mirror: false),
              onMirror: () => _edit(mirror: true),
              onSave: blocked ? null : _save,
            ),
          ),
        ),
      ),
    );
  }
}

Uint8List _export(
  ({Uint8List bytes, int turns, bool flip, int x, int y, int side}) job,
) => cropPhoto(
  job.bytes,
  turns: job.turns,
  flip: job.flip,
  x: job.x,
  y: job.y,
  width: job.side,
  height: job.side,
);

class _AvatarPainter extends CustomPainter {
  _AvatarPainter(
    this.preview,
    this.turns,
    this.flipped,
    this.frame,
    this.diameter,
    this.motion,
    this.mirror,
  ) : super(repaint: Listenable.merge([motion, frame]));
  final PhotoCropPreview preview;
  final int turns;
  final bool flipped;
  final ValueNotifier<({Offset pan, double zoom})> frame;
  final double diameter;
  final Animation<double> motion;
  final bool mirror;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final t = NexMotion.moveCurve.transform(motion.value);
    final image = preview.image;
    final original = preview.originalSize;
    final (:pan, :zoom) = frame.value;
    final scale = diameter * zoom / original.shortestSide;
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.translate(center.dx, center.dy);
    canvas.scale(scale);
    if (!mirror && t > 0) canvas.rotate(t * math.pi / 2);
    void draw(bool reflect, double opacity) {
      canvas.save();
      if (reflect) canvas.scale(-1, 1);
      canvas.translate(pan.dx, pan.dy);
      canvas.rotate(turns * math.pi / 2);
      if (flipped) canvas.scale(-1, 1);
      canvas.drawImageRect(
        image,
        Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
        Rect.fromCenter(
          center: Offset.zero,
          width: original.width,
          height: original.height,
        ),
        Paint()
          ..filterQuality = FilterQuality.low
          ..color = Colors.white.withValues(alpha: opacity),
      );
      canvas.restore();
    }

    // Crossfade the same texture into its reflection. Scaling through
    // zero would make the face disappear at the midpoint.
    draw(false, 1);
    if (mirror && t > 0) draw(true, t);
    canvas.restore();
    final circle = Rect.fromCircle(center: center, radius: diameter / 2);
    canvas.drawPath(
      Path()
        ..fillType = PathFillType.evenOdd
        ..addRect(Offset.zero & size)
        ..addOval(circle),
      Paint()..color = Colors.black.withValues(alpha: .60),
    );
    canvas.drawOval(
      circle,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = Colors.white30,
    );
  }

  @override
  bool shouldRepaint(_AvatarPainter old) =>
      preview != old.preview ||
      turns != old.turns ||
      flipped != old.flipped ||
      frame != old.frame ||
      diameter != old.diameter ||
      motion != old.motion ||
      mirror != old.mirror;
}

class _AvatarTools extends StatelessWidget {
  const _AvatarTools({
    required this.enabled,
    required this.saving,
    required this.flipped,
    required this.onRotate,
    required this.onMirror,
    required this.onSave,
  });
  final bool enabled, saving, flipped;
  final VoidCallback onRotate, onMirror;
  final VoidCallback? onSave;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Center(
      heightFactor: 1,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: LayoutBuilder(
          builder: (context, box) {
            final wide =
                box.maxWidth >= 320 &&
                MediaQuery.textScalerOf(context).scale(14) <= 17;
            Widget action(
              IconData icon,
              String label,
              VoidCallback run, {
              bool selected = false,
            }) {
              final color = selected ? scheme.primary : Colors.white;
              return Expanded(
                child: Semantics(
                  selected: selected,
                  child: Tooltip(
                    message: label,
                    excludeFromSemantics: wide,
                    child: TextButton(
                      style: TextButton.styleFrom(
                        foregroundColor: color,
                        padding: const EdgeInsets.symmetric(
                          horizontal: NexSpacing.xs,
                        ),
                      ),
                      onPressed: enabled ? run : null,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(icon, size: 22),
                          if (wide) ...[
                            const SizedBox(width: NexSpacing.xs),
                            Flexible(
                              child: Text(
                                label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              );
            }

            return SizedBox(
              height: nexMinTapTarget + NexSpacing.xs,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    flex: 2,
                    child: Material(
                      color: scheme.surfaceContainerHigh,
                      shape: const StadiumBorder(),
                      clipBehavior: Clip.antiAlias,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          action(
                            Icons.rotate_90_degrees_cw_outlined,
                            l.cropRotate,
                            onRotate,
                          ),
                          const VerticalDivider(
                            width: 1,
                            thickness: 1,
                            indent: NexSpacing.md,
                            endIndent: NexSpacing.md,
                            color: Colors.white24,
                          ),
                          action(
                            Icons.flip_outlined,
                            l.cropFlip,
                            onMirror,
                            selected: flipped,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: NexSpacing.sm),
                  Expanded(
                    child: Tooltip(
                      message: l.cropConfirm,
                      child: FilledButton(
                        key: const ValueKey('profile-photo-confirm'),
                        style: FilledButton.styleFrom(
                          shape: const StadiumBorder(),
                          disabledBackgroundColor: enabled
                              ? scheme.primary
                              : null,
                          disabledForegroundColor: enabled
                              ? scheme.onPrimary
                              : null,
                          padding: const EdgeInsets.symmetric(
                            horizontal: NexSpacing.sm,
                          ),
                        ),
                        onPressed: enabled ? onSave : null,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            if (saving)
                              const SizedBox.square(
                                dimension: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            else
                              const Icon(Icons.check_rounded, size: 22),
                            if (wide) ...[
                              const SizedBox(width: NexSpacing.xs),
                              Flexible(
                                child: Text(
                                  l.save,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
