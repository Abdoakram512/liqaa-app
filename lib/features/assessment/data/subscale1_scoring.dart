import 'package:equatable/equatable.dart';

import '../../specialist/data/models/specialist_models.dart';
import 'subscale1_catalog.dart';

/// Verified Table 18 (Page 54, Column 1) conversion lookup entry.
/// Preserves ranges, ambiguous multi-row spans, and illegible cells (`غير مقروء`)
/// verbatim instead of fabricating single integers.
class Subscale1ConversionLookup extends Equatable {
  final int rawScore;
  final int? percentileRank;
  final String percentileLabel;
  final int? tScore;
  final String tScoreLabel;
  final int? weightedScore;
  final String weightedScoreLabel;
  final bool isAmbiguousSpan;
  final String? caveatAr;

  const Subscale1ConversionLookup({
    required this.rawScore,
    required this.percentileRank,
    required this.percentileLabel,
    required this.tScore,
    required this.tScoreLabel,
    required this.weightedScore,
    required this.weightedScoreLabel,
    this.isAmbiguousSpan = false,
    this.caveatAr,
  });

  @override
  List<Object?> get props => [
    rawScore,
    percentileRank,
    percentileLabel,
    tScore,
    tScoreLabel,
    weightedScore,
    weightedScoreLabel,
    isAmbiguousSpan,
    caveatAr,
  ];
}

class Subscale1ScoreSummary extends Equatable {
  final Map<Subscale1DimensionId, int> dimensionRawScores;
  final int totalRawScore;
  final int confirmedScoredCount;
  final int pendingCount;
  final int technicalRetryCount;
  final bool isComplete;
  final Subscale1ConversionLookup? conversionLookup;
  final SubscaleResultEntry subscaleResultEntry;

  const Subscale1ScoreSummary({
    required this.dimensionRawScores,
    required this.totalRawScore,
    required this.confirmedScoredCount,
    required this.pendingCount,
    required this.technicalRetryCount,
    required this.isComplete,
    required this.conversionLookup,
    required this.subscaleResultEntry,
  });

  @override
  List<Object?> get props => [
    dimensionRawScores,
    totalRawScore,
    confirmedScoredCount,
    pendingCount,
    technicalRetryCount,
    isComplete,
    conversionLookup,
    subscaleResultEntry,
  ];
}

abstract final class Subscale1Scoring {
  static const int maxTotalRawScore = 18;

  static const String table18SourceCaveat =
      'ملاحظة مصدرية (جدول 18 ص54): القيم منقولة عن صور الهاتف وتحتاج مراجعة على الأصل المطبوع؛ الصف 17 في العمود (1) مكتوب فيه «غير مقروء»، وحاشية جدول 19 غير مقروءة بالكامل، ولا يجوز استخراج الدرجة المركبة من المقياس الفرعي الأول وحده.';

  /// Exact verified Table 18 Column 1 conversion lookup for [rawScore] (0..18).
  static Subscale1ConversionLookup? lookupTable18Column1(int rawScore) {
    if (rawScore < 0 || rawScore > maxTotalRawScore) return null;

    if (rawScore == 0 || rawScore == 1) {
      return Subscale1ConversionLookup(
        rawScore: rawScore,
        percentileRank: 1,
        percentileLabel: '1',
        tScore: null,
        tScoreLabel: '20 أو 21–26',
        weightedScore: null,
        weightedScoreLabel: 'أقل من 1 أو 1',
        isAmbiguousSpan: true,
        caveatAr:
            'تتكرر القيمة «1-0» في الصفين 1 و2 بالعمود (1) من جدول 18؛ لذا تُعرض القيم المطبوعة كنطاق دون اختيار رقم واحد.',
      );
    }

    return switch (rawScore) {
      2 => const Subscale1ConversionLookup(
        rawScore: 2,
        percentileRank: 1,
        percentileLabel: '1',
        tScore: null,
        tScoreLabel: '27–28',
        weightedScore: 1,
        weightedScoreLabel: '1',
      ),
      3 => const Subscale1ConversionLookup(
        rawScore: 3,
        percentileRank: 1,
        percentileLabel: '1',
        tScore: null,
        tScoreLabel: '29–35',
        weightedScore: 1,
        weightedScoreLabel: '1',
      ),
      4 || 5 => Subscale1ConversionLookup(
        rawScore: rawScore,
        percentileRank: 1,
        percentileLabel: '1',
        tScore: 35,
        tScoreLabel: '35',
        weightedScore: 1,
        weightedScoreLabel: '1',
        isAmbiguousSpan: true,
        caveatAr: 'نطاق الدرجة الخام المطبوع في الصف الخامس هو «4–5».',
      ),
      6 || 7 => Subscale1ConversionLookup(
        rawScore: rawScore,
        percentileRank: 17,
        percentileLabel: '17',
        tScore: null,
        tScoreLabel: '36–38',
        weightedScore: 2,
        weightedScoreLabel: '2',
        isAmbiguousSpan: true,
        caveatAr: 'نطاق الدرجة الخام المطبوع في الصف السادس هو «6–7».',
      ),
      8 => const Subscale1ConversionLookup(
        rawScore: 8,
        percentileRank: 26,
        percentileLabel: '26',
        tScore: null,
        tScoreLabel: '39–41',
        weightedScore: 3,
        weightedScoreLabel: '3',
      ),
      9 || 10 => Subscale1ConversionLookup(
        rawScore: rawScore,
        percentileRank: 40,
        percentileLabel: '40',
        tScore: null,
        tScoreLabel: '42–45',
        weightedScore: 4,
        weightedScoreLabel: '4',
        isAmbiguousSpan: true,
        caveatAr: 'نطاق الدرجة الخام المطبوع في الصف الثامن هو «9–10».',
      ),
      11 => const Subscale1ConversionLookup(
        rawScore: 11,
        percentileRank: 55,
        percentileLabel: '55',
        tScore: null,
        tScoreLabel: '46–48',
        weightedScore: 5,
        weightedScoreLabel: '5',
      ),
      12 => const Subscale1ConversionLookup(
        rawScore: 12,
        percentileRank: 66,
        percentileLabel: '66',
        tScore: null,
        tScoreLabel: '49–52',
        weightedScore: 6,
        weightedScoreLabel: '6',
      ),
      13 || 14 => Subscale1ConversionLookup(
        rawScore: rawScore,
        percentileRank: 79,
        percentileLabel: '79',
        tScore: null,
        tScoreLabel: '53–55',
        weightedScore: 7,
        weightedScoreLabel: '7',
        isAmbiguousSpan: true,
        caveatAr: 'نطاق الدرجة الخام المطبوع في الصف الحادي عشر هو «13–14».',
      ),
      15 => const Subscale1ConversionLookup(
        rawScore: 15,
        percentileRank: 82,
        percentileLabel: '82',
        tScore: null,
        tScoreLabel: '56–57',
        weightedScore: 8,
        weightedScoreLabel: '8',
      ),
      16 => const Subscale1ConversionLookup(
        rawScore: 16,
        percentileRank: 84,
        percentileLabel: '84',
        tScore: null,
        tScoreLabel: '58–60',
        weightedScore: 9,
        weightedScoreLabel: '9',
      ),
      17 => const Subscale1ConversionLookup(
        rawScore: 17,
        percentileRank: 85,
        percentileLabel: '85',
        tScore: null,
        tScoreLabel: '61–63',
        weightedScore: 9,
        weightedScoreLabel: '9',
      ),
      18 => const Subscale1ConversionLookup(
        rawScore: 18,
        percentileRank: 96,
        percentileLabel: '96',
        tScore: 64,
        tScoreLabel: '64',
        weightedScore: 9,
        weightedScoreLabel: '9',
        caveatAr:
            'الصف 15 في العمود (1) يطابق الدرجة 18، بينما الصف 16 («-») والصف 17 («غير مقروء») يستلزمان التحقق على الأصل المطبوع لجدول 18.',
      ),
      _ => null,
    };
  }

  /// Evaluates Subscale 1 scores from [responses], strictly ignoring any
  /// training item (`isTraining == true`) and any technical retry or pending item.
  static Subscale1ScoreSummary computeSummary(
    List<SubscaleItemResponse> responses,
  ) {
    final byItemId = <String, SubscaleItemResponse>{
      for (final r in responses)
        if (!r.isTraining) r.itemId: r,
    };

    final dimScores = <Subscale1DimensionId, int>{
      for (final dim in Subscale1DimensionId.values) dim: 0,
    };

    var confirmedCount = 0;
    var pendingCount = 0;
    var technicalCount = 0;

    for (final spec in Subscale1Catalog.scoredItems) {
      final response = byItemId[spec.itemId];
      if (response == null) {
        pendingCount += 1;
        continue;
      }
      if (response.isTechnicalRetry) {
        technicalCount += 1;
        continue;
      }
      if (response.examinerScore == 0 || response.examinerScore == 1) {
        confirmedCount += 1;
        if (response.examinerScore == 1) {
          final current = dimScores[spec.dimension] ?? 0;
          final clamped = (current + 1).clamp(0, spec.dimension.maxScore);
          dimScores[spec.dimension] = clamped;
        }
      } else {
        pendingCount += 1;
      }
    }

    final totalRaw = dimScores.values.fold<int>(0, (sum, v) => sum + v);
    final isComplete = confirmedCount == Subscale1Catalog.scoredItems.length;
    final lookup = isComplete ? lookupTable18Column1(totalRaw) : null;

    return Subscale1ScoreSummary(
      dimensionRawScores: dimScores,
      totalRawScore: totalRaw,
      confirmedScoredCount: confirmedCount,
      pendingCount: pendingCount,
      technicalRetryCount: technicalCount,
      isComplete: isComplete,
      conversionLookup: lookup,
      subscaleResultEntry: SubscaleResultEntry(
        subscale: PhonologicalSubscaleKey.wordRecognition,
        rawScore: isComplete ? totalRaw : null,
        percentileRank: lookup?.percentileLabel,
        tScore: lookup?.tScore,
        weightedScore: lookup?.weightedScore,
      ),
    );
  }

  /// Updates an existing list of 4 subscale results with Subscale 1 without
  /// modifying Subscales 2–4 and NEVER computing composite index from Subscale 1 alone.
  static List<SubscaleResultEntry> mergeSubscale1Result(
    List<SubscaleResultEntry> existing,
    SubscaleResultEntry subscale1Entry,
  ) {
    final normalized = <PhonologicalSubscaleKey, SubscaleResultEntry>{
      for (final k in PhonologicalSubscaleKey.values)
        k:
            existing.where((e) => e.subscale == k).firstOrNull ??
            SubscaleResultEntry(subscale: k),
    };
    normalized[PhonologicalSubscaleKey.wordRecognition] = subscale1Entry;
    return [for (final k in PhonologicalSubscaleKey.values) normalized[k]!];
  }
}
