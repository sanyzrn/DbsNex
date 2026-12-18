import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_ui/nex_ui.dart';

void main() {
  test('the fixed opening meets both ends at the card gutters and radius', () {
    const size = Size(390, 580);
    for (final (inset, radius) in [
      (NexSpacing.md, NexRadius.lg),
      (NexSpacing.md, NexRadius.xl),
      (NexRadius.xl, NexRadius.md),
    ]) {
      final opening = nexScrollOpening(
        size,
        cardInset: inset,
        cardRadius: radius,
      );
      for (final y in [2.0, size.height - 2]) {
        expect(opening.contains(Offset(inset + 1, y)), isFalse);
        expect(opening.contains(Offset(size.width - inset - 1, y)), isFalse);
        expect(opening.contains(Offset(inset + radius + 1, y)), isTrue);
        expect(
          opening.contains(Offset(size.width - inset - radius - 1, y)),
          isTrue,
        );
      }
      expect(opening.contains(Offset(1, size.height / 2)), isTrue);
    }
  });

  test('a short opening remains bounded with two mirrored ends', () {
    const size = Size(60, 19);
    final opening = nexScrollOpening(
      size,
      cardInset: NexSpacing.md,
      cardRadius: NexRadius.lg,
    );
    expect(opening.getBounds(), Offset.zero & size);
    for (var y = 0.5; y < size.height / 2; y++) {
      for (var x = 0.5; x < size.width; x++) {
        expect(
          opening.contains(Offset(x, y)),
          opening.contains(Offset(x, size.height - y)),
        );
      }
    }
  });
}
