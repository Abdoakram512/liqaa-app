import 'package:flutter_test/flutter_test.dart';
import 'package:liqaa_app/features/assessment/data/subscale1_catalog.dart';
import 'package:liqaa_app/features/assessment/data/subscale1_scoring.dart';
import 'package:liqaa_app/features/specialist/data/models/specialist_models.dart';

void main() {
  test(
    'catalog holds exact 2 unscored training cards and 18 scored tasks (4+4+4+6)',
    () {
      expect(Subscale1Catalog.trainingItems.length, 2);
      expect(Subscale1Catalog.trainingItems.every((e) => e.isTraining), true);

      expect(Subscale1Catalog.scoredItems.length, 18);
      expect(
        Subscale1Catalog.scoredItems
            .where((e) => e.dimension == Subscale1DimensionId.attentionToWords)
            .length,
        4,
      );
      expect(
        Subscale1Catalog.scoredItems
            .where(
              (e) => e.dimension == Subscale1DimensionId.soundDiscrimination,
            )
            .length,
        4,
      );
      expect(
        Subscale1Catalog.scoredItems
            .where((e) => e.dimension == Subscale1DimensionId.soundRecall)
            .length,
        4,
      );
      expect(
        Subscale1Catalog.scoredItems
            .where((e) => e.dimension == Subscale1DimensionId.figureGround)
            .length,
        6,
      );

      // Dimension 4 keeps كلب /ك/ author example distinct from the 5 fixed project mappings
      final d4 = Subscale1Catalog.scoredItems
          .where((e) => e.dimension == Subscale1DimensionId.figureGround)
          .toList();
      expect(d4.where((e) => !e.fixedProjectMapping).single.itemId, 's1_d4_02');
      expect(d4.where((e) => e.fixedProjectMapping).length, 5);
    },
  );

  test(
    'training and technical retries never inflate or zero-penalize scored totals',
    () {
      final responses = <SubscaleItemResponse>[
        for (final t in Subscale1Catalog.trainingItems)
          SubscaleItemResponse(
            itemId: t.itemId,
            dimensionId: t.dimension.id,
            isTraining: true,
            examinerScore: 1, // must be ignored
            updatedAt: DateTime(2026),
          ),
        SubscaleItemResponse(
          itemId: 's1_d1_01',
          dimensionId: 'd1',
          examinerScore: 1,
          updatedAt: DateTime(2026),
        ),
        SubscaleItemResponse(
          itemId: 's1_d1_02',
          dimensionId: 'd1',
          isTechnicalRetry: true,
          updatedAt: DateTime(2026),
        ),
      ];

      final summary = Subscale1Scoring.computeSummary(responses);
      expect(summary.totalRawScore, 1);
      expect(summary.confirmedScoredCount, 1);
      expect(summary.technicalRetryCount, 1);
      expect(summary.pendingCount, 16);
      expect(summary.isComplete, false);
      expect(summary.conversionLookup, isNull);
      expect(summary.subscaleResultEntry.rawScore, isNull);
    },
  );

  test(
    'complete 18-item run computes exact sum (4+3+4+6=17) and Table 18 lookup',
    () {
      final responses = <SubscaleItemResponse>[
        for (final s in Subscale1Catalog.scoredItems)
          SubscaleItemResponse(
            itemId: s.itemId,
            dimensionId: s.dimension.id,
            examinerScore: s.itemId == 's1_d2_04' ? 0 : 1,
            updatedAt: DateTime(2026),
          ),
      ];

      final summary = Subscale1Scoring.computeSummary(responses);
      expect(summary.isComplete, true);
      expect(summary.totalRawScore, 17);
      expect(
        summary.dimensionRawScores[Subscale1DimensionId.attentionToWords],
        4,
      );
      expect(
        summary.dimensionRawScores[Subscale1DimensionId.soundDiscrimination],
        3,
      );
      expect(summary.dimensionRawScores[Subscale1DimensionId.soundRecall], 4);
      expect(summary.dimensionRawScores[Subscale1DimensionId.figureGround], 6);
      expect(summary.conversionLookup?.percentileLabel, '85');
      expect(summary.conversionLookup?.tScoreLabel, '61–63');
      expect(summary.conversionLookup?.weightedScore, 9);
      // Ranges stay null in single-int fields rather than fabricating midpoints
      expect(summary.subscaleResultEntry.rawScore, 17);
      expect(summary.subscaleResultEntry.tScore, isNull);
    },
  );

  test(
    'Table 18 preserves printed ambiguity for 0-1 and never creates composite index',
    () {
      final zero = Subscale1Scoring.lookupTable18Column1(0)!;
      final one = Subscale1Scoring.lookupTable18Column1(1)!;
      expect(zero.isAmbiguousSpan, true);
      expect(one.isAmbiguousSpan, true);
      expect(zero.tScore, isNull);
      expect(zero.weightedScore, isNull);

      final merged = Subscale1Scoring.mergeSubscale1Result(
        SubscaleResultEntry.emptyDefaults(),
        const SubscaleResultEntry(
          subscale: PhonologicalSubscaleKey.wordRecognition,
          rawScore: 18,
          percentileRank: '96',
          tScore: 64,
          weightedScore: 9,
        ),
      );
      expect(merged.length, 4);
      expect(merged[1].hasAnyScore, false);
      expect(merged[2].hasAnyScore, false);
      expect(merged[3].hasAnyScore, false);
    },
  );
}
