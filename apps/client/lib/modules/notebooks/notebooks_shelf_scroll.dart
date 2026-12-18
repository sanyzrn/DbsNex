part of 'notebooks_home.dart';

/// Keep a surviving shelf row at the same position when stored content moves
/// or changes height. Apply the measured correction in layout before paint.
class _NotebookShelfSliver extends SliverToBoxAdapter {
  const _NotebookShelfSliver({required this.revision, required super.child});

  final Object revision;

  @override
  RenderSliverToBoxAdapter createRenderObject(BuildContext context) =>
      _RenderNotebookShelf(revision);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderNotebookShelf renderObject,
  ) {
    renderObject.revision = revision;
  }
}

class _RenderNotebookShelf extends RenderSliverToBoxAdapter {
  _RenderNotebookShelf(this._revision);

  Object _revision;
  Object? _laidOutRevision;
  Map<Object, (double, double)> _rows = const {};

  set revision(Object value) {
    if (value == _revision) return;
    _revision = value;
    markNeedsLayout();
  }

  @override
  void performLayout() {
    final previous = _rows;
    final changed = _laidOutRevision != _revision;
    super.performLayout();
    final column = child! as RenderFlex;
    final children = column.getChildrenAsList();
    final edges = [
      for (final child in children)
        (child.parentData! as FlexParentData).offset.dy,
      column.size.height,
    ];
    _rows = {
      for (final (i, row) in children.indexed)
        if (row is RenderMetaData)
          row.metaData as Object: (edges[i], edges[i + 1]),
    };
    _laidOutRevision = _revision;

    final start = constraints.scrollOffset;
    if (!changed || start <= 0) return;
    final end = start + constraints.remainingPaintExtent;
    final middle = (start + end) / 2;
    double? nearest;
    double correction = 0;
    for (final MapEntry(key: id, value: (top, bottom)) in previous.entries) {
      final next = _rows[id];
      if (next == null || top >= end || bottom <= start) continue;
      final distance = ((top + bottom) / 2 - middle).abs();
      if (nearest != null && distance >= nearest) continue;
      nearest = distance;
      correction = next.$1 - top;
    }
    correction = correction.clamp(-start, double.infinity).toDouble();
    if (correction.abs() > precisionErrorTolerance) {
      geometry = SliverGeometry(scrollOffsetCorrection: correction);
    }
  }
}
