import 'dart:math' as math;

import 'package:equatable/equatable.dart';

import '../../../core/ai/pronunciation_repository.dart';
import 'subscale1_catalog.dart';

/// Structured result produced by the primary AI speech & phonological evaluator
/// for a PAPS-II Subscale 1 item, designed for human-in-the-loop Specialist review.
class Subscale1AiEvaluationResult extends Equatable {
  /// Primary AI score per scale rules: `1` (صحيح), `0` (خطأ / غير مطابق),
  /// or `null` when [isTechnicalRetry] is true or item is unscored training.
  final int? evaluatedScore;

  /// True when digital silence, excessive noise, or insufficient acoustic certainty
  /// prevents fair clinical scoring (never penalizes the child with 0).
  final bool isTechnicalRetry;

  /// Overall acoustic / phonetic matching confidence (`0.0` .. `1.0`).
  final double confidence;

  /// Summary string persisted to `acousticSummary` and displayed in Specialist UI.
  final String summaryAr;

  /// Concise clinical explanation of how the AI arrived at [evaluatedScore].
  final String rationaleAr;

  /// Recognized IPA phoneme string (empty for pure card-selection evaluation).
  final String recognizedIpa;

  /// Optional auto-detected card choice ID when the child answered aloud.
  final String? matchedChoiceId;

  const Subscale1AiEvaluationResult({
    required this.evaluatedScore,
    required this.isTechnicalRetry,
    required this.confidence,
    required this.summaryAr,
    required this.rationaleAr,
    this.recognizedIpa = '',
    this.matchedChoiceId,
  });

  @override
  List<Object?> get props => [
    evaluatedScore,
    isTechnicalRetry,
    confidence,
    summaryAr,
    rationaleAr,
    recognizedIpa,
    matchedChoiceId,
  ];
}

/// Primary AI-driven clinical speech & phonological awareness evaluator for
/// PAPS-II Subscale 1 («تعرف الكلمة وتمييز الأصوات»).
///
/// Strictly implements the original instrument scoring methodology:
/// - **Stage A (الانتباه للكلمات ومعرفتها):** Evaluates spoken child audio against
///   accepted MSA + Egyptian Arabic pronunciations using Wav2Vec2-eSpeak IPA tokens.
/// - **Stage B (التمييز بين الأصوات):** Evaluates spoken or selected 2-card pairs
///   against the exact phonological start/end rule without forcing a single key.
/// - **Stage C (تذكر الأصوات):** Evaluates spoken word/phoneme or card selection
///   for `/ك/`, `/ص/`, inside-word `/خ/ أو /ف/` (`باخرة` / `سفينة`), and `/ط/`.
/// - **Stage D (الشكل والأرضية):** Uses short-phoneme VAD (`>= 60 ms`) + IPA
///   recognition to verify whether the child isolated the target phoneme.
/// - **Human-in-the-Loop:** Returns a primary score (`1` / `0`) or technical retry
///   that the Specialist («الأخصائي») can review and manually override at any time.
abstract final class Subscale1AiEvaluator {
  /// Accepted consonant skeletons (normalized IPA classes) for Subscale 1 words,
  /// supporting natural Egyptian Arabic & Modern Standard Arabic pronunciations.
  static const Map<String, List<List<String>>> _wordTargetConsonants = {
    's1_d1_t1': [
      ['k', 'b'], // كاب
      ['t', 'q', 'j'], // طاقية
      ['t', 'k', 'j'],
    ],
    's1_d1_t2': [
      ['b', 'd'], // بيض / بيضة
    ],
    's1_d1_01': [
      ['x', 'j', 'r'], // خيار / خيارة
      ['x', 'r'],
    ],
    's1_d1_02': [
      ['t', 'k', 't', 'k'], // توك توك / تكتك
      ['t', 'k', 'k'],
    ],
    's1_d1_03': [
      ['b', 'b'], // باب
    ],
    's1_d1_04': [
      ['t', 'f', 'h'], // تفاح / تفاحة
      ['t', 'f'],
    ],
    'd2_car': [
      ['a', 'r', 'b'], // عربية
      ['r', 'b', 'j'],
      ['s', 'j', 'r'], // سيارة
    ],
    'd2_lantern': [
      ['f', 'n', 's'], // فانوس
    ],
    'd2_mouse': [
      ['f', 'r'], // فأر / فار
    ],
    'd2_plane': [
      ['t', 'j', 'r'], // طيارة / طائرة
      ['t', 'r'],
    ],
    'd2_fish': [
      ['s', 'm', 'k'], // سمكة
    ],
    'd2_girl': [
      ['b', 'n', 't'], // بنت
    ],
    'd2_dates': [
      ['b', 'l', 'h'], // بلح
    ],
    'd2_book': [
      ['k', 't', 'b'], // كتاب
    ],
    'd3_cup': [
      ['k', 's'], // كأس
      ['k', 'b'], // كوب / كوباية
    ],
    'd3_shirt': [
      ['q', 'm', 's'], // قميص
      ['m', 's'], // أميص (Egyptian colloquial glottal stop)
    ],
    'd3_ship': [
      ['b', 'x', 'r'], // باخرة
      ['s', 'f', 'n'], // سفينة
    ],
    'd3_duck': [
      ['b', 't'], // بطة
    ],
    's1_d4_01': [
      ['m', 'sh', 't'], // مشط
    ],
    's1_d4_02': [
      ['k', 'l', 'b'], // كلب
    ],
    's1_d4_03': [
      ['b', 't'], // بطة
    ],
    's1_d4_04': [
      ['h', 'r', 'm'], // هرم
    ],
    's1_d4_05': [
      ['f', 'l'], // فيل
    ],
    's1_d4_06': [
      ['sh', 'k'], // شوكة
    ],
  };

  /// Phonological initial and final sound sets for the 8 Stage B cards
  /// (includes both MSA and Egyptian Arabic labels so no valid child pair is mis-scored).
  static const Map<String, ({Set<String> initials, Set<String> finals})>
  _stageBCardSounds = {
    'd2_car': (initials: {'ع', 'س'}, finals: {'ة', 'ه', 'ا'}),
    'd2_lantern': (initials: {'ف'}, finals: {'س'}),
    'd2_mouse': (initials: {'ف'}, finals: {'ر'}),
    'd2_plane': (initials: {'ط'}, finals: {'ة', 'ه', 'ا'}),
    'd2_fish': (initials: {'س'}, finals: {'ة', 'ه', 'ا'}),
    'd2_girl': (initials: {'ب'}, finals: {'ت'}),
    'd2_dates': (initials: {'ب'}, finals: {'ح'}),
    'd2_book': (initials: {'ك'}, finals: {'ب'}),
  };

  /// Maps canonical target Arabic phonemes to equivalent normalized IPA classes
  /// output by Wav2Vec2-eSpeak for pediatric Arabic speech.
  static const Map<String, Set<String>> _targetPhonemeIpaClasses = {
    'ك': {'k', 'q', 'g'},
    'ص': {'s'},
    'س': {'s'},
    'خ': {'x', 'h'},
    'ف': {'f'},
    'ط': {'t'},
    'ت': {'t'},
    'م': {'m'},
    'ب': {'b'},
    'هـ': {'h', 'x'},
    'ه': {'h', 'x'},
    'ح': {'h', 'x'},
    'ش': {'sh'},
    'ر': {'r'},
    'ل': {'l'},
    'ن': {'n'},
    'د': {'d'},
    'ض': {'d'},
    'ق': {'q', 'k'},
    'ج': {'g', 'sh'},
    'ز': {'z', 's'},
    'ع': {'a', 'h'},
    'ث': {'s', 't'},
  };

  /// Evaluates a live acoustic observation from [PronunciationRepository] against
  /// the exact clinical rules of [item].
  static Subscale1AiEvaluationResult evaluateAcousticObservation({
    required Subscale1ItemSpec item,
    required BlindAcousticObservation observation,
    String? currentSelectedChoice,
  }) {
    if (observation.errorMessage != null) {
      return Subscale1AiEvaluationResult(
        evaluatedScore: null,
        isTechnicalRetry: true,
        confidence: 0.0,
        summaryAr: observation.displaySummaryAr,
        rationaleAr:
            'تعذّر التحليل الصوتي التلقائي (${observation.errorMessage}) — يُنصح بإعادة التسجيل أو تقييم الأخصائي.',
      );
    }

    if (!observation.speechDetected ||
        observation.recognizedIpaTokens.isEmpty) {
      return Subscale1AiEvaluationResult(
        evaluatedScore: null,
        isTechnicalRetry: true,
        confidence: 0.0,
        summaryAr: 'لم يُكتشف صوت كلام واضح — إعادة تقنية بدون احتساب صفر.',
        rationaleAr:
            'لم يلتقط النموذج الصوتي كلامًا واضحًا؛ سُجّلت كإعادة تقنية دون خصم درجة من الطفل.',
      );
    }

    final meanConf = (observation.averageConfidence ?? 0.75).clamp(0.0, 1.0);
    final recognizedIpa = observation.recognizedIpaTokens.join(' ');
    final observedClasses = _extractConsonantClasses(
      observation.recognizedIpaTokens,
    );

    if (meanConf < 0.22 || observedClasses.isEmpty) {
      return Subscale1AiEvaluationResult(
        evaluatedScore: null,
        isTechnicalRetry: true,
        confidence: meanConf,
        recognizedIpa: recognizedIpa,
        summaryAr:
            'ثقة التحليل الصوتي منخفضة (${(meanConf * 100).round()}%) — إعادة تقنية.',
        rationaleAr:
            'وضوح الإشارة الصوتية غير كافٍ لاتخاذ قرار حاسم؛ يُنصح بإعادة التسجيل أو اعتماد تقييم الأخصائي.',
      );
    }

    switch (item.interactionKind) {
      case Subscale1InteractionKind.pictureNaming:
        return _evaluatePictureNaming(
          item: item,
          observedClasses: observedClasses,
          recognizedIpa: recognizedIpa,
          meanConf: meanConf,
        );

      case Subscale1InteractionKind.figureGroundIsolation:
        return _evaluateFigureGroundIsolation(
          item: item,
          observedClasses: observedClasses,
          recognizedIpa: recognizedIpa,
          meanConf: meanConf,
        );

      case Subscale1InteractionKind.shipInsideWordProbe:
        return _evaluateShipProbe(
          item: item,
          observedClasses: observedClasses,
          recognizedIpa: recognizedIpa,
          meanConf: meanConf,
          currentSelectedChoice: currentSelectedChoice,
        );

      case Subscale1InteractionKind.fourCardSoundMatch:
        return _evaluateFourCardSpokenMatch(
          item: item,
          observedClasses: observedClasses,
          recognizedIpa: recognizedIpa,
          meanConf: meanConf,
        );

      case Subscale1InteractionKind.eightCardPairSelection:
        return _evaluateEightCardSpokenPair(
          item: item,
          observedClasses: observedClasses,
          recognizedIpa: recognizedIpa,
          meanConf: meanConf,
          currentSelectedChoice: currentSelectedChoice,
        );
    }
  }

  /// Evaluates a direct card/choice selection on Stage B or Stage C according
  /// to the scale's exact phonological scoring rules.
  static Subscale1AiEvaluationResult? evaluateSelectionChoice({
    required Subscale1ItemSpec item,
    required String? selectedChoice,
  }) {
    if (selectedChoice == null || selectedChoice.trim().isEmpty) return null;

    if (item.interactionKind ==
        Subscale1InteractionKind.eightCardPairSelection) {
      final parts = selectedChoice
          .split(RegExp(r'[+,]'))
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList();
      if (parts.length < 2) return null;
      final a = _stageBCardSounds[parts[0]];
      final b = _stageBCardSounds[parts[1]];
      if (a == null || b == null) return null;

      final sameStart = a.initials.intersection(b.initials).isNotEmpty;
      final sameEnd = a.finals.intersection(b.finals).isNotEmpty;

      final bool isCorrect = switch (item.itemId) {
        's1_d2_01' => sameStart, // تبدآن بنفس الصوت
        's1_d2_02' => sameEnd, // تنتهيان بنفس الصوت
        's1_d2_03' => !sameStart, // تبدآن بصوت مختلف
        's1_d2_04' => !sameEnd, // تنتهيان بصوت مختلف
        _ => false,
      };
      final score = isCorrect ? 1 : 0;
      return Subscale1AiEvaluationResult(
        evaluatedScore: item.isTraining ? null : score,
        isTechnicalRetry: false,
        confidence: 1.0,
        summaryAr: isCorrect
            ? 'اقتراح تلقائي: صحيح (1) — الزوج المختار يحقق قاعدة البند.'
            : 'اقتراح تلقائي: خطأ (0) — الزوج المختار لا يحقق قاعدة البند.',
        rationaleAr: isCorrect
            ? 'تحقق الذكاء الاصطناعي من مطابقة الزوج المختار للقاعدة الصوتية (يمكن للأخصائي التعديل في أي وقت).'
            : 'الزوج المختار لا يطابق الشرط الصوتي المطلوب في البند (يمكن للأخصائي التعديل إذا نطق الطفل مسمىً مختلفاً).',
        matchedChoiceId: selectedChoice,
      );
    }

    if (item.interactionKind == Subscale1InteractionKind.fourCardSoundMatch) {
      final expectedCardId = switch (item.itemId) {
        's1_d3_01' => 'd3_cup',
        's1_d3_02' => 'd3_shirt',
        's1_d3_04' => 'd3_duck',
        _ => null,
      };
      if (expectedCardId == null) return null;
      final isCorrect = selectedChoice == expectedCardId;
      final score = isCorrect ? 1 : 0;
      return Subscale1AiEvaluationResult(
        evaluatedScore: item.isTraining ? null : score,
        isTechnicalRetry: false,
        confidence: 1.0,
        summaryAr: isCorrect
            ? 'اقتراح تلقائي: صحيح (1) — اختيار مطابق للصوت ${item.targetPhonemeDisplay ?? ''}.'
            : 'اقتراح تلقائي: خطأ (0) — البطاقة المختارة غير مطابقة للصوت ${item.targetPhonemeDisplay ?? ''}.',
        rationaleAr: isCorrect
            ? 'طابق اختيار الطفل البطاقة المرجعية للصوت المستهدف.'
            : 'لم يطابق الاختيار البطاقة المرجعية (${item.referenceTargetLabel ?? ''})؛ يمكن للأخصائي المراجعة والتعديل.',
        matchedChoiceId: selectedChoice,
      );
    }

    if (item.interactionKind == Subscale1InteractionKind.shipInsideWordProbe) {
      final isCorrect =
          selectedChoice == 'ship_baakhira_yes' ||
          selectedChoice == 'ship_safeena_yes';
      final score = isCorrect ? 1 : 0;
      return Subscale1AiEvaluationResult(
        evaluatedScore: item.isTraining ? null : score,
        isTechnicalRetry: false,
        confidence: 1.0,
        summaryAr: isCorrect
            ? 'اقتراح تلقائي: صحيح (1) — تمييز الصوت داخل الكلمة.'
            : 'اقتراح تلقائي: خطأ (0) — عدم تمييز الصوت داخل الكلمة.',
        rationaleAr: isCorrect
            ? 'تم التحقق من استجابة الطفل بوجود الصوت (/خ/ في باخرة أو /ف/ في سفينة).'
            : 'سُجّلت الاستجابة كغير دالة؛ يمكن للأخصائي التعديل.',
        matchedChoiceId: selectedChoice,
      );
    }

    return null;
  }

  static Subscale1AiEvaluationResult _evaluatePictureNaming({
    required Subscale1ItemSpec item,
    required List<String> observedClasses,
    required String recognizedIpa,
    required double meanConf,
  }) {
    final variants = _wordTargetConsonants[item.itemId] ?? const [];
    final double matchRatio = _bestVariantSimilarity(observedClasses, variants);
    final bool passed = matchRatio >= 0.65;
    final int? score = item.isTraining ? null : (passed ? 1 : 0);
    final pct = (matchRatio * 100).round();
    final targetLabel = item.referenceTargetLabel ?? item.stimulusLabelAr;

    final String summary = item.isTraining
        ? (passed
              ? 'تدريب — نطق مطابق لكلمة «$targetLabel» ($pct% • IPA: $recognizedIpa)'
              : 'تدريب — نطق غير مطابق تمامًا لكلمة «$targetLabel» ($pct% • IPA: $recognizedIpa)')
        : (passed
              ? 'اقتراح الذكاء الاصطناعي: صحيح (1) — تطابق «$targetLabel» بنسبة $pct% (IPA: $recognizedIpa)'
              : 'اقتراح الذكاء الاصطناعي: خطأ (0) — نسبة التطابق مع «$targetLabel» $pct% فقط (IPA: $recognizedIpa)');

    final String rationale = passed
        ? 'تطابقت الأصوات الساكنة المرصودة مع الكلمة الهدف «$targetLabel» بنسبة $pct%.'
        : 'الأصوات المرصودة ($recognizedIpa) لم تطابق بنية الكلمة الهدف «$targetLabel» ($pct%)؛ يمكن للأخصائي التعديل إذا لزم.';

    return Subscale1AiEvaluationResult(
      evaluatedScore: score,
      isTechnicalRetry: false,
      confidence: (meanConf * 0.4 + matchRatio * 0.6).clamp(0.0, 1.0),
      summaryAr: summary,
      rationaleAr: rationale,
      recognizedIpa: recognizedIpa,
    );
  }

  static Subscale1AiEvaluationResult _evaluateFigureGroundIsolation({
    required Subscale1ItemSpec item,
    required List<String> observedClasses,
    required String recognizedIpa,
    required double meanConf,
  }) {
    final targetRaw = (item.targetPhonemeDisplay ?? '')
        .replaceAll('/', '')
        .trim();
    final allowedIpa = _targetPhonemeIpaClasses[targetRaw] ?? const <String>{};

    final bool containsTarget = observedClasses.any(allowedIpa.contains);
    // Isolation means the target sound (figure) is produced without the rest
    // of the word (ground): no other consonant of the word may be heard.
    final groundConsonants = <String>{
      for (final variant in _wordTargetConsonants[item.itemId] ?? const [])
        ...variant,
    }..removeWhere((c) => allowedIpa.any((a) => _consonantMatch(a, c)));
    final bool isFocusedIsolation =
        containsTarget &&
        observedClasses.length <= 2 &&
        !observedClasses.any(
          (o) => groundConsonants.any((g) => _consonantMatch(o, g)),
        );
    final bool passed = isFocusedIsolation;
    final int? score = item.isTraining ? null : (passed ? 1 : 0);

    final String summary;
    final String rationale;
    if (passed) {
      summary =
          'اقتراح الذكاء الاصطناعي: صحيح (1) — عزل صوت ${item.targetPhonemeDisplay} بنجاح (IPA: $recognizedIpa)';
      rationale =
          'رصد النموذج الصوتي عزل الصوت المستهدف ${item.targetPhonemeDisplay} بوضوح.';
    } else if (containsTarget) {
      summary =
          'اقتراح الذكاء الاصطناعي: خطأ (0) — نُطقت الكلمة كاملة دون عزل الصوت ${item.targetPhonemeDisplay} (IPA: $recognizedIpa)';
      rationale =
          'ظهر الصوت ضمن سلسلة أصوات طويلة ولم يُعزل منفردًا؛ يمكن للأخصائي المراجعة والتعديل.';
    } else {
      summary =
          'اقتراح الذكاء الاصطناعي: خطأ (0) — لم يُرصد الصوت ${item.targetPhonemeDisplay} (IPA: $recognizedIpa)';
      rationale =
          'لم يطابق الصوت المرصود ($recognizedIpa) الصوت المستهدف ${item.targetPhonemeDisplay}؛ يمكن للأخصائي التعديل.';
    }

    return Subscale1AiEvaluationResult(
      evaluatedScore: score,
      isTechnicalRetry: false,
      confidence: meanConf.clamp(0.0, 1.0),
      summaryAr: summary,
      rationaleAr: rationale,
      recognizedIpa: recognizedIpa,
    );
  }

  static Subscale1AiEvaluationResult _evaluateShipProbe({
    required Subscale1ItemSpec item,
    required List<String> observedClasses,
    required String recognizedIpa,
    required double meanConf,
    String? currentSelectedChoice,
  }) {
    final hasKh = observedClasses.contains('x');
    final hasF = observedClasses.contains('f');
    final yesVariants = [
      ['n', 'a', 'm'], // نعم
      ['n', 'm'],
      ['j', 'w'], // أيوة
      ['w'],
    ];
    final noVariants = [
      ['l'], // لا
    ];
    final yesSim = _bestVariantSimilarity(observedClasses, yesVariants);
    final noSim = _bestVariantSimilarity(observedClasses, noVariants);

    final bool passed =
        hasKh ||
        hasF ||
        (yesSim >= 0.65 && yesSim > noSim) ||
        currentSelectedChoice == 'ship_baakhira_yes' ||
        currentSelectedChoice == 'ship_safeena_yes';

    final String autoChoice = hasKh
        ? 'ship_baakhira_yes'
        : (hasF
              ? 'ship_safeena_yes'
              : (passed
                    ? (currentSelectedChoice ?? 'ship_baakhira_yes')
                    : 'ship_no'));

    final int? score = item.isTraining ? null : (passed ? 1 : 0);
    return Subscale1AiEvaluationResult(
      evaluatedScore: score,
      isTechnicalRetry: false,
      confidence: meanConf.clamp(0.0, 1.0),
      summaryAr: passed
          ? 'اقتراح الذكاء الاصطناعي: صحيح (1) — رُصد تأكيد وجود الصوت داخل الكلمة (IPA: $recognizedIpa)'
          : 'اقتراح الذكاء الاصطناعي: خطأ (0) — لم يُرصد الصوت المستهدف أو تأكيد وجوده (IPA: $recognizedIpa)',
      rationaleAr: passed
          ? 'تعرّف النموذج على الصوت (/خ/ أو /ف/) أو إجابة التأكيد من الطفل.'
          : 'لم يطابق التسجيل إجابة وجود الصوت داخل الكلمة؛ يمكن للأخصائي التعديل.',
      recognizedIpa: recognizedIpa,
      matchedChoiceId: autoChoice,
    );
  }

  static Subscale1AiEvaluationResult _evaluateFourCardSpokenMatch({
    required Subscale1ItemSpec item,
    required List<String> observedClasses,
    required String recognizedIpa,
    required double meanConf,
  }) {
    String? bestCardId;
    double bestSim = 0.0;
    double runnerUpSim = 0.0;
    for (final card in item.cardOptions) {
      final variants = _wordTargetConsonants[card.id] ?? const [];
      final sim = _bestVariantSimilarity(observedClasses, variants);
      if (sim > bestSim) {
        runnerUpSim = bestSim;
        bestSim = sim;
        bestCardId = card.id;
      } else if (sim > runnerUpSim) {
        runnerUpSim = sim;
      }
    }
    // The recognizer often drops a word-final consonant (كوب → «ka»), so a
    // half match counts when it clearly singles out one of the four cards.
    final bool identified =
        bestSim >= 0.60 || (bestSim >= 0.5 && bestSim > runnerUpSim);

    final expectedCardId = switch (item.itemId) {
      's1_d3_01' => 'd3_cup',
      's1_d3_02' => 'd3_shirt',
      's1_d3_04' => 'd3_duck',
      _ => null,
    };

    final bool matchedExpected =
        identified && bestCardId != null && bestCardId == expectedCardId;
    final int? score = item.isTraining ? null : (matchedExpected ? 1 : 0);
    final pct = (bestSim * 100).round();

    return Subscale1AiEvaluationResult(
      evaluatedScore: score,
      isTechnicalRetry: false,
      confidence: (meanConf * 0.4 + bestSim * 0.6).clamp(0.0, 1.0),
      summaryAr: matchedExpected
          ? 'اقتراح الذكاء الاصطناعي: صحيح (1) — نُطقت الصورة المطابقة (${item.referenceTargetLabel ?? ''}) بنسبة $pct%'
          : 'اقتراح الذكاء الاصطناعي: خطأ (0) — لم تطابق الكلمة المنطوقة الهدف (${item.referenceTargetLabel ?? ''}) (IPA: $recognizedIpa)',
      rationaleAr: matchedExpected
          ? 'طابقت استجابة الطفل الصوتية البطاقة المرجعية للصوت ${item.targetPhonemeDisplay ?? ''}.'
          : 'لم يتطابق النطق مع البطاقة المستهدفة؛ يمكن للأخصائي المراجعة أو التعديل.',
      recognizedIpa: recognizedIpa,
      matchedChoiceId: identified ? bestCardId : null,
    );
  }

  static Subscale1AiEvaluationResult _evaluateEightCardSpokenPair({
    required Subscale1ItemSpec item,
    required List<String> observedClasses,
    required String recognizedIpa,
    required double meanConf,
    String? currentSelectedChoice,
  }) {
    // Score against any 2 cards currently selected, or identify top 2 spoken cards
    final selectionEval = evaluateSelectionChoice(
      item: item,
      selectedChoice: currentSelectedChoice,
    );
    if (selectionEval != null) {
      return Subscale1AiEvaluationResult(
        evaluatedScore: selectionEval.evaluatedScore,
        isTechnicalRetry: false,
        confidence: meanConf.clamp(0.0, 1.0),
        summaryAr: '${selectionEval.summaryAr} (IPA: $recognizedIpa)',
        rationaleAr: selectionEval.rationaleAr,
        recognizedIpa: recognizedIpa,
        matchedChoiceId: currentSelectedChoice,
      );
    }

    // Attempt to detect two card words inside the spoken consonant stream
    final scoredCards = <(String id, double sim)>[];
    for (final card in item.cardOptions) {
      final variants = _wordTargetConsonants[card.id] ?? const [];
      final sim = _bestSubsequenceSimilarity(observedClasses, variants);
      if (sim >= 0.65) {
        scoredCards.add((card.id, sim));
      }
    }
    scoredCards.sort((a, b) => b.$2.compareTo(a.$2));
    if (scoredCards.length >= 2) {
      final pairChoice = '${scoredCards[0].$1}+${scoredCards[1].$1}';
      final pairEval = evaluateSelectionChoice(
        item: item,
        selectedChoice: pairChoice,
      );
      if (pairEval != null) {
        return Subscale1AiEvaluationResult(
          evaluatedScore: pairEval.evaluatedScore,
          isTechnicalRetry: false,
          confidence: meanConf.clamp(0.0, 1.0),
          summaryAr: '${pairEval.summaryAr} (IPA: $recognizedIpa)',
          rationaleAr: pairEval.rationaleAr,
          recognizedIpa: recognizedIpa,
          matchedChoiceId: pairChoice,
        );
      }
    }

    return Subscale1AiEvaluationResult(
      evaluatedScore: null,
      isTechnicalRetry: true,
      confidence: meanConf.clamp(0.0, 1.0),
      summaryAr:
          'لم يتعرّف التحليل الصوتي على صورتين من الشبكة (IPA: $recognizedIpa) — إعادة تقنية بدون احتساب صفر.',
      rationaleAr:
          'يمكن للطفل اختيار الصورتين من الشبكة، أو يقيّم الأخصائي البند يدويًا.',
      recognizedIpa: recognizedIpa,
    );
  }

  static List<String> _extractConsonantClasses(List<String> tokens) {
    final result = <String>[];
    for (final raw in tokens) {
      final cls = _normalizeIpaToClass(raw);
      if (cls == null) continue;
      if (result.isEmpty || result.last != cls) {
        result.add(cls);
      }
    }
    return result;
  }

  static String? _normalizeIpaToClass(String raw) {
    final s = raw
        .replaceAll('ː', '')
        .replaceAll('ˤ', '')
        .replaceAll('̪', '')
        .replaceAll('ʰ', '')
        .replaceAll('ʲ', '')
        .replaceAll('[', '')
        .replaceAll('^', '')
        .trim()
        .toLowerCase();
    if (s.isEmpty) return null;
    // Drop pure vowels
    if (const {
      'a',
      'ɑ',
      'æ',
      'ə',
      'ʌ',
      'e',
      'ɛ',
      'i',
      'ɪ',
      'o',
      'ɔ',
      'u',
      'ʊ',
      'ɐ',
      'ɨ',
    }.contains(s)) {
      return null;
    }
    return switch (s) {
      'b' || 'p' || 'β' => 'b',
      't' || 'tˤ' || 'θ' => 't',
      'd' || 'dˤ' || 'ð' || 'ðˤ' => 'd',
      'k' || 'c' => 'k',
      'q' => 'q',
      'ɡ' || 'g' || 'dʒ' || 'ʒ' => 'g',
      'f' || 'v' => 'f',
      's' || 'sˤ' => 's',
      'z' => 'z',
      'ʃ' || 'ɕ' || 'tʃ' => 'sh',
      'x' || 'χ' || 'ɣ' => 'x',
      'h' || 'ħ' || 'ɦ' => 'h',
      'ʕ' || 'ʔ' => 'a',
      'm' => 'm',
      'n' || 'ŋ' => 'n',
      'l' || 'ɫ' => 'l',
      'r' || 'ɾ' || 'ɹ' || 'ʀ' => 'r',
      'j' => 'j',
      'w' => 'w',
      _ => null,
    };
  }

  static double _bestVariantSimilarity(
    List<String> observed,
    List<List<String>> variants,
  ) {
    if (observed.isEmpty || variants.isEmpty) return 0.0;
    double best = 0.0;
    for (final raw in variants) {
      // Observed classes collapse repeats across vowels (باب → [b]); do the
      // same to the target or a correct «باب» can never match.
      final v = [
        for (var i = 0; i < raw.length; i++)
          if (i == 0 || raw[i] != raw[i - 1]) raw[i],
      ];
      if (v.isEmpty) continue;
      final dist = _levenshtein(observed, v);
      final maxLen = math.max(observed.length, v.length);
      final sim = (1.0 - dist / maxLen).clamp(0.0, 1.0);
      if (sim > best) best = sim;
    }
    return best;
  }

  static double _bestSubsequenceSimilarity(
    List<String> observed,
    List<List<String>> variants,
  ) {
    if (observed.isEmpty || variants.isEmpty) return 0.0;
    double best = 0.0;
    for (final v in variants) {
      if (v.isEmpty) continue;
      var matched = 0;
      var obsIdx = 0;
      for (final target in v) {
        while (obsIdx < observed.length && observed[obsIdx] != target) {
          obsIdx++;
        }
        if (obsIdx < observed.length) {
          matched++;
          obsIdx++;
        }
      }
      final sim = matched / v.length;
      if (sim > best) best = sim;
    }
    return best;
  }

  static int _levenshtein(List<String> a, List<String> b) {
    final m = a.length;
    final n = b.length;
    final dp = List.generate(m + 1, (_) => List<int>.filled(n + 1, 0));
    for (var i = 0; i <= m; i++) {
      dp[i][0] = i;
    }
    for (var j = 0; j <= n; j++) {
      dp[0][j] = j;
    }
    for (var i = 1; i <= m; i++) {
      for (var j = 1; j <= n; j++) {
        final cost = _consonantMatch(a[i - 1], b[j - 1]) ? 0 : 1;
        dp[i][j] = math.min(
          math.min(dp[i - 1][j] + 1, dp[i][j - 1] + 1),
          dp[i - 1][j - 1] + cost,
        );
      }
    }
    return dp[m][n];
  }

  static bool _consonantMatch(String x, String y) {
    if (x == y) return true;
    // Pediatric Egyptian Arabic /k/ <-> /q/ and /h/ <-> /x/ proximity
    if ((x == 'k' && y == 'q') || (x == 'q' && y == 'k')) return true;
    if ((x == 'h' && y == 'a') || (x == 'a' && y == 'h')) return true;
    // wav2vec2-eSpeak confuses voicing and h/x on clear speech (توك → «dɔk»,
    // ه → «x»); treating them as distinct would mark correct naming wrong.
    const near = {('t', 'd'), ('k', 'g'), ('s', 'z'), ('h', 'x')};
    return near.contains((x, y)) || near.contains((y, x));
  }
}
