import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:practice_tracker/models/rewards.dart';
import 'package:practice_tracker/ui/widgets/reward_glyphs.dart';

void main() {
  testWidgets('every tier glyph paints lit and unlit without throwing', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Row(
          children: [
            for (final g in RewardGlyph.values) ...[
              TierGlyph(glyph: g, lit: true, size: 32),
              TierGlyph(glyph: g, lit: false, size: 32),
            ],
            const BeatsNote(size: 24),
            const BeatsNote(size: 12, color: Colors.white),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.byType(TierGlyph),
      findsNWidgets(RewardGlyph.values.length * 2),
    );
    expect(find.byType(BeatsNote), findsNWidgets(2));
    expect(tester.takeException(), isNull);
  });

  test('every ladder tier carries a glyph', () {
    expect(
      kRewardTiers.map((t) => t.glyph).toSet().length,
      kRewardTiers.length,
    );
  });
}
