import 'package:equatable/equatable.dart';

/// Scientific source identifier & content version locked to
/// `docs/subscale1_source_to_item_spec.md`.
const String kSubscale1ContentVersion = 'subscale1_v2_2026';

enum Subscale1DimensionId {
  attentionToWords(
    id: 'd1',
    arabicPrefix: 'أ',
    titleAr: 'الانتباه للكلمات ومعرفتها',
    maxScore: 4,
    instructionAr:
        'تُعرض صورة واحدة في كل مرة بالتتابع؛ يتعرف الطفل عليها وينطق بالكلمة الدالة عليها.',
  ),
  soundDiscrimination(
    id: 'd2',
    arabicPrefix: 'ب',
    titleAr: 'التمييز بين الأصوات',
    maxScore: 4,
    instructionAr:
        'تُعرض شبكة الصور الثماني على الطفل لتحديد صورتين حسب صوت البداية أو النهاية دون فرض مفتاح إجابة حصري.',
  ),
  soundRecall(
    id: 'd3',
    arabicPrefix: 'ج',
    titleAr: 'تذكر الأصوات',
    maxScore: 4,
    instructionAr:
        'يُنطق الصوت المطلوب (/صوت/ وليس اسم الحرف) ويشير الطفل إلى الصورة المناسبة أو يجيب بحسب ما ينطقها.',
  ),
  figureGround(
    id: 'd4',
    arabicPrefix: 'د',
    titleAr: 'الشكل والأرضية',
    maxScore: 6,
    instructionAr:
        'تُعرض الصورة ويُطلب من الطفل تعيين صوت محدد من الكلمة الدالة عليها (شكل) وعزله عن باقي أصوات الكلمة (أرضية).',
  );

  final String id;
  final String arabicPrefix;
  final String titleAr;
  final int maxScore;
  final String instructionAr;

  const Subscale1DimensionId({
    required this.id,
    required this.arabicPrefix,
    required this.titleAr,
    required this.maxScore,
    required this.instructionAr,
  });

  String get displayHeading => '$arabicPrefix- $titleAr';
}

enum Subscale1InteractionKind {
  pictureNaming,
  eightCardPairSelection,
  fourCardSoundMatch,
  shipInsideWordProbe,
  figureGroundIsolation,
}

class Subscale1CardOption extends Equatable {
  final String id;
  final String labelAr;
  final String assetPath;

  const Subscale1CardOption({
    required this.id,
    required this.labelAr,
    required this.assetPath,
  });

  @override
  List<Object?> get props => [id, labelAr, assetPath];
}

class Subscale1ItemSpec extends Equatable {
  final String itemId;
  final Subscale1DimensionId dimension;
  final bool isTraining;
  final int orderInDimension;
  final String sourcePageNote;
  final String stimulusLabelAr;
  final String primaryAssetPath;
  final String examinerPromptAr;
  final String childResponseInstructionAr;
  final Subscale1InteractionKind interactionKind;
  final List<Subscale1CardOption> cardOptions;
  final String? referenceTargetLabel;
  final String? targetPhonemeDisplay;
  final bool fixedProjectMapping;
  final bool hasExclusivePrintedAnswer;
  final String? sourceCaveatAr;

  const Subscale1ItemSpec({
    required this.itemId,
    required this.dimension,
    required this.isTraining,
    required this.orderInDimension,
    required this.sourcePageNote,
    required this.stimulusLabelAr,
    required this.primaryAssetPath,
    required this.examinerPromptAr,
    required this.childResponseInstructionAr,
    required this.interactionKind,
    this.cardOptions = const [],
    this.referenceTargetLabel,
    this.targetPhonemeDisplay,
    this.fixedProjectMapping = false,
    this.hasExclusivePrintedAnswer = true,
    this.sourceCaveatAr,
  });

  @override
  List<Object?> get props => [
    itemId,
    dimension,
    isTraining,
    orderInDimension,
    sourcePageNote,
    stimulusLabelAr,
    primaryAssetPath,
    examinerPromptAr,
    childResponseInstructionAr,
    interactionKind,
    cardOptions,
    referenceTargetLabel,
    targetPhonemeDisplay,
    fixedProjectMapping,
    hasExclusivePrintedAnswer,
    sourceCaveatAr,
  ];
}

abstract final class Subscale1Catalog {
  /// Preliminary familiarity check items (manual, optional, skippable, unscored).
  static const List<String> preliminaryFamiliarityChecklist = [
    'التحقق من هدوء المكان ووضوح الصور والأصوات للطفل.',
    'التأكد من معرفة الطفل بمفهوم «الصورة / الكلمة» قبل عرض التدريب.',
    'الانتباه إلى عدم نطق أسماء الحروف (مثل «كاف») بدلاً من الصوت (/ك/).',
  ];

  static const List<Subscale1CardOption> dimension2EightCards = [
    Subscale1CardOption(
      id: 'd2_car',
      labelAr: 'عربية / سيارة',
      assetPath: 'assets/assessment/subscale1/d2_car.png',
    ),
    Subscale1CardOption(
      id: 'd2_lantern',
      labelAr: 'فانوس',
      assetPath: 'assets/assessment/subscale1/d2_lantern.png',
    ),
    Subscale1CardOption(
      id: 'd2_mouse',
      labelAr: 'فأر',
      assetPath: 'assets/assessment/subscale1/d2_mouse.png',
    ),
    Subscale1CardOption(
      id: 'd2_plane',
      labelAr: 'طائرة / طيارة',
      assetPath: 'assets/assessment/subscale1/d2_plane.png',
    ),
    Subscale1CardOption(
      id: 'd2_fish',
      labelAr: 'سمكة',
      assetPath: 'assets/assessment/subscale1/d2_fish.png',
    ),
    Subscale1CardOption(
      id: 'd2_girl',
      labelAr: 'بنت',
      assetPath: 'assets/assessment/subscale1/d2_girl.png',
    ),
    Subscale1CardOption(
      id: 'd2_dates',
      labelAr: 'بلح',
      assetPath: 'assets/assessment/subscale1/d2_dates.png',
    ),
    Subscale1CardOption(
      id: 'd2_book',
      labelAr: 'كتاب',
      assetPath: 'assets/assessment/subscale1/d2_book.png',
    ),
  ];

  static const List<Subscale1CardOption> dimension3FourCards = [
    Subscale1CardOption(
      id: 'd3_cup',
      labelAr: 'كأس / كوب',
      assetPath: 'assets/assessment/subscale1/d3_cup.png',
    ),
    Subscale1CardOption(
      id: 'd3_shirt',
      labelAr: 'قميص',
      assetPath: 'assets/assessment/subscale1/d3_shirt.png',
    ),
    Subscale1CardOption(
      id: 'd3_ship',
      labelAr: 'باخرة / سفينة',
      assetPath: 'assets/assessment/subscale1/d3_ship.png',
    ),
    Subscale1CardOption(
      id: 'd3_duck',
      labelAr: 'بطة',
      assetPath: 'assets/assessment/subscale1/d3_duck.png',
    ),
  ];

  /// 2 unscored training cards shown before Dimension 1 scored cards.
  static const List<Subscale1ItemSpec> trainingItems = [
    Subscale1ItemSpec(
      itemId: 's1_d1_t1',
      dimension: Subscale1DimensionId.attentionToWords,
      isTraining: true,
      orderInDimension: 1,
      sourcePageNote: 'استمارة ص6',
      stimulusLabelAr: 'كاب',
      primaryAssetPath: 'assets/assessment/subscale1/train_cap.png',
      examinerPromptAr:
          'بطاقة تدريب (1/2) — اعرض الصورة للطفل ليتعرف عليها ويسميها («كاب» / المسمى المألوف) دون احتساب درجة.',
      childResponseInstructionAr: 'يسمي الطفل ما تتضمنه الصورة.',
      interactionKind: Subscale1InteractionKind.pictureNaming,
      referenceTargetLabel: 'كاب',
    ),
    Subscale1ItemSpec(
      itemId: 's1_d1_t2',
      dimension: Subscale1DimensionId.attentionToWords,
      isTraining: true,
      orderInDimension: 2,
      sourcePageNote: 'استمارة ص6',
      stimulusLabelAr: 'بيض',
      primaryAssetPath: 'assets/assessment/subscale1/train_eggs.png',
      examinerPromptAr:
          'بطاقة تدريب (2/2) — استكمل تدريب الطفل على تسمية الصورة («بيض») قبل الانتقال للصور المحسوبة.',
      childResponseInstructionAr: 'يسمي الطفل ما تتضمنه الصورة.',
      interactionKind: Subscale1InteractionKind.pictureNaming,
      referenceTargetLabel: 'بيض',
    ),
  ];

  /// 18 scored items (`4 + 4 + 4 + 6 = 18`).
  static const List<Subscale1ItemSpec> scoredItems = [
    // Dimension 1 (4 items): خيار، توك توك، باب، تفاح
    Subscale1ItemSpec(
      itemId: 's1_d1_01',
      dimension: Subscale1DimensionId.attentionToWords,
      isTraining: false,
      orderInDimension: 1,
      sourcePageNote: 'استمارة ص6–7',
      stimulusLabelAr: 'خيار',
      primaryAssetPath: 'assets/assessment/subscale1/d1_cucumber.png',
      examinerPromptAr:
          'اعرض الصورة منفردة واطلب من الطفل أن يتعرف عليها وينطق بالكلمة الدالة عليها.',
      childResponseInstructionAr: 'ينطق الطفل الكلمة الدالة على الصورة (خيار).',
      interactionKind: Subscale1InteractionKind.pictureNaming,
      referenceTargetLabel: 'خيار',
      sourceCaveatAr:
          'تعتمد الاستمارة ترتيب (خيار، توك توك، باب، تفاح) عند الاختلاف مع التسجيل الصوتي الثالث.',
    ),
    Subscale1ItemSpec(
      itemId: 's1_d1_02',
      dimension: Subscale1DimensionId.attentionToWords,
      isTraining: false,
      orderInDimension: 2,
      sourcePageNote: 'استمارة ص6–7',
      stimulusLabelAr: 'توك توك',
      primaryAssetPath: 'assets/assessment/subscale1/d1_tuktuk.png',
      examinerPromptAr:
          'اعرض الصورة منفردة واطلب من الطفل أن يتعرف عليها وينطق بالكلمة الدالة عليها.',
      childResponseInstructionAr:
          'ينطق الطفل الكلمة الدالة على الصورة (توك توك).',
      interactionKind: Subscale1InteractionKind.pictureNaming,
      referenceTargetLabel: 'توك توك',
    ),
    Subscale1ItemSpec(
      itemId: 's1_d1_03',
      dimension: Subscale1DimensionId.attentionToWords,
      isTraining: false,
      orderInDimension: 3,
      sourcePageNote: 'استمارة ص6–7',
      stimulusLabelAr: 'باب',
      primaryAssetPath: 'assets/assessment/subscale1/d1_door.png',
      examinerPromptAr:
          'اعرض الصورة منفردة واطلب من الطفل أن يتعرف عليها وينطق بالكلمة الدالة عليها.',
      childResponseInstructionAr: 'ينطق الطفل الكلمة الدالة على الصورة (باب).',
      interactionKind: Subscale1InteractionKind.pictureNaming,
      referenceTargetLabel: 'باب',
    ),
    Subscale1ItemSpec(
      itemId: 's1_d1_04',
      dimension: Subscale1DimensionId.attentionToWords,
      isTraining: false,
      orderInDimension: 4,
      sourcePageNote: 'استمارة ص6–7',
      stimulusLabelAr: 'تفاح',
      primaryAssetPath: 'assets/assessment/subscale1/d1_apples.png',
      examinerPromptAr:
          'اعرض الصورة منفردة واطلب من الطفل أن يتعرف عليها وينطق بالكلمة الدالة عليها.',
      childResponseInstructionAr: 'ينطق الطفل الكلمة الدالة على الصورة (تفاح).',
      interactionKind: Subscale1InteractionKind.pictureNaming,
      referenceTargetLabel: 'تفاح',
    ),

    // Dimension 2 (4 scored pair tasks across the 8 cards; NO forced exclusive answer key)
    Subscale1ItemSpec(
      itemId: 's1_d2_01',
      dimension: Subscale1DimensionId.soundDiscrimination,
      isTraining: false,
      orderInDimension: 1,
      sourcePageNote: 'استمارة ص7–8',
      stimulusLabelAr: 'تحديد صورتين تبدآن بنفس الصوت',
      primaryAssetPath: 'assets/assessment/subscale1/d2_lantern.png',
      examinerPromptAr:
          'تأكد من تعرف الطفل على الصور الثماني أولاً، ثم اطلب منه: «أن يحدد صورتين تبدآن بنفس الصوت».',
      childResponseInstructionAr:
          'يحدد الطفل صورتين من الشبكة تبدآن بنفس الصوت (مثل فانوس وفار).',
      interactionKind: Subscale1InteractionKind.eightCardPairSelection,
      cardOptions: dimension2EightCards,
      hasExclusivePrintedAnswer: false,
      sourceCaveatAr:
          'لا يفرض المقياس مفتاح إجابة حصريًا؛ يُسجل الزوج المختار فعليًا وتقدير الأخصائي.',
    ),
    Subscale1ItemSpec(
      itemId: 's1_d2_02',
      dimension: Subscale1DimensionId.soundDiscrimination,
      isTraining: false,
      orderInDimension: 2,
      sourcePageNote: 'استمارة ص7–8',
      stimulusLabelAr: 'تحديد صورتين تنتهيان بنفس الصوت',
      primaryAssetPath: 'assets/assessment/subscale1/d2_lantern.png',
      examinerPromptAr:
          'اطلب من الطفل: «أن يحدد صورتين تنتهيان بنفس الصوت» من شبكة الصور الثماني.',
      childResponseInstructionAr:
          'يحدد الطفل صورتين من الشبكة تنتهيان بنفس الصوت.',
      interactionKind: Subscale1InteractionKind.eightCardPairSelection,
      cardOptions: dimension2EightCards,
      hasExclusivePrintedAnswer: false,
      sourceCaveatAr:
          'لا يفرض المقياس مفتاح إجابة حصريًا؛ يُسجل الزوج المختار فعليًا وتقدير الأخصائي.',
    ),
    Subscale1ItemSpec(
      itemId: 's1_d2_03',
      dimension: Subscale1DimensionId.soundDiscrimination,
      isTraining: false,
      orderInDimension: 3,
      sourcePageNote: 'استمارة ص7–8',
      stimulusLabelAr: 'تحديد صورتين تبدآن بصوت مختلف',
      primaryAssetPath: 'assets/assessment/subscale1/d2_lantern.png',
      examinerPromptAr:
          'اطلب من الطفل: «أن يحدد صورتين تبدآن بصوت مختلف» من شبكة الصور الثماني.',
      childResponseInstructionAr:
          'يحدد الطفل صورتين من الشبكة تبدآن بصوتين مختلفين.',
      interactionKind: Subscale1InteractionKind.eightCardPairSelection,
      cardOptions: dimension2EightCards,
      hasExclusivePrintedAnswer: false,
      sourceCaveatAr:
          'لا يفرض المقياس مفتاح إجابة حصريًا؛ يُسجل الزوج المختار فعليًا وتقدير الأخصائي.',
    ),
    Subscale1ItemSpec(
      itemId: 's1_d2_04',
      dimension: Subscale1DimensionId.soundDiscrimination,
      isTraining: false,
      orderInDimension: 4,
      sourcePageNote: 'استمارة ص7–8',
      stimulusLabelAr: 'تحديد صورتين تنتهيان بصوت مختلف',
      primaryAssetPath: 'assets/assessment/subscale1/d2_lantern.png',
      examinerPromptAr:
          'اطلب من الطفل: «أن يحدد صورتين تنتهيان بصوت مختلف» من شبكة الصور الثماني.',
      childResponseInstructionAr:
          'يحدد الطفل صورتين من الشبكة تنتهيان بصوتين مختلفين.',
      interactionKind: Subscale1InteractionKind.eightCardPairSelection,
      cardOptions: dimension2EightCards,
      hasExclusivePrintedAnswer: false,
      sourceCaveatAr:
          'لا يفرض المقياس مفتاح إجابة حصريًا؛ يُسجل الزوج المختار فعليًا وتقدير الأخصائي.',
    ),

    // Dimension 3 (4 items): /ك/ -> كأس، /ص/ -> قميص، /خ/ أو /ف/ في باخرة/سفينة، /ط/ -> بطة
    Subscale1ItemSpec(
      itemId: 's1_d3_01',
      dimension: Subscale1DimensionId.soundRecall,
      isTraining: false,
      orderInDimension: 1,
      sourcePageNote: 'استمارة ص9',
      stimulusLabelAr: 'أين الصورة التي تبدأ بصوت /ك/؟',
      primaryAssetPath: 'assets/assessment/subscale1/d3_cup.png',
      examinerPromptAr:
          'ينطق الأخصائي الصوت /ك/ (وليس اسم الحرف) ويسأل الطفل: «أين الصورة التي تبدأ بصوت /ك/»؟',
      childResponseInstructionAr:
          'يشير الطفل إلى الصورة التي تبدأ بصوت /ك/ (كأس).',
      interactionKind: Subscale1InteractionKind.fourCardSoundMatch,
      cardOptions: dimension3FourCards,
      referenceTargetLabel: 'كأس / كوب',
      targetPhonemeDisplay: '/ك/',
    ),
    Subscale1ItemSpec(
      itemId: 's1_d3_02',
      dimension: Subscale1DimensionId.soundRecall,
      isTraining: false,
      orderInDimension: 2,
      sourcePageNote: 'استمارة ص9',
      stimulusLabelAr: 'وأين الصورة التي تنتهي بصوت /ص/؟',
      primaryAssetPath: 'assets/assessment/subscale1/d3_shirt.png',
      examinerPromptAr:
          'ينطق الأخصائي الصوت /ص/ ويسأل الطفل: «وأين الصورة التي تنتهي بصوت /ص/»؟',
      childResponseInstructionAr:
          'يشير الطفل إلى الصورة التي تنتهي بصوت /ص/ (قميص).',
      interactionKind: Subscale1InteractionKind.fourCardSoundMatch,
      cardOptions: dimension3FourCards,
      referenceTargetLabel: 'قميص',
      targetPhonemeDisplay: '/ص/',
    ),
    Subscale1ItemSpec(
      itemId: 's1_d3_03',
      dimension: Subscale1DimensionId.soundRecall,
      isTraining: false,
      orderInDimension: 3,
      sourcePageNote: 'استمارة ص9',
      stimulusLabelAr:
          'هل يوجد صوت /خ/ أو /ف/ في الكلمة الدالة على هذه الصورة؟',
      primaryAssetPath: 'assets/assessment/subscale1/d3_ship.png',
      examinerPromptAr:
          '«وهل يوجد صوت /خ/ أو /ف/ في الكلمة الدالة على هذه الصورة (باخرة- سفينة) بعد أن نحددها له وذلك بحسب ما ينطقها»',
      childResponseInstructionAr:
          'يحدد الطفل وجود الصوت (/خ/ في باخرة أو /ف/ في سفينة) داخل الكلمة بحسب تسميته لها.',
      interactionKind: Subscale1InteractionKind.shipInsideWordProbe,
      cardOptions: dimension3FourCards,
      referenceTargetLabel: 'باخرة (/خ/) أو سفينة (/ف/)',
      targetPhonemeDisplay: '/خ/ أو /ف/ في الكلمة',
      sourceCaveatAr:
          'تحذير مصدري: الاستمارة تنص على وجود الصوت داخل الكلمة («في الكلمة») لا في آخرها (بخلاف تسجيل 4)، ويُعتمد نص الاستمارة.',
    ),
    Subscale1ItemSpec(
      itemId: 's1_d3_04',
      dimension: Subscale1DimensionId.soundRecall,
      isTraining: false,
      orderInDimension: 4,
      sourcePageNote: 'استمارة ص9',
      stimulusLabelAr: 'وأين الصورة التي فيها صوت /ط/؟',
      primaryAssetPath: 'assets/assessment/subscale1/d3_duck.png',
      examinerPromptAr:
          'ينطق الأخصائي الصوت /ط/ ويسأل الطفل: «وأين الصورة التي فيها صوت /ط/»؟',
      childResponseInstructionAr:
          'يشير الطفل إلى الصورة التي فيها صوت /ط/ (بطة).',
      interactionKind: Subscale1InteractionKind.fourCardSoundMatch,
      cardOptions: dimension3FourCards,
      referenceTargetLabel: 'بطة',
      targetPhonemeDisplay: '/ط/',
    ),

    // Dimension 4 (6 items): كلب /ك/ مثال المؤلف، والبنود الـ5 الأخرى تعيين مشروع ثابت
    Subscale1ItemSpec(
      itemId: 's1_d4_01',
      dimension: Subscale1DimensionId.figureGround,
      isTraining: false,
      orderInDimension: 1,
      sourcePageNote: 'استمارة ص9',
      stimulusLabelAr: 'مشط',
      primaryAssetPath: 'assets/assessment/subscale1/d4_comb.png',
      examinerPromptAr:
          'حدد صورة «مشط» واطلب من الطفل أن يعيّن الصوت /م/ كشكل ويعزله عن باقي أصوات الكلمة كأرضية (ينطق الأخصائي الصوت لا اسم الحرف).',
      childResponseInstructionAr: 'يعين الطفل الصوت المطلوب معزولاً (/م/).',
      interactionKind: Subscale1InteractionKind.figureGroundIsolation,
      referenceTargetLabel: 'مشط',
      targetPhonemeDisplay: '/م/',
      fixedProjectMapping: true,
      hasExclusivePrintedAnswer: false,
      sourceCaveatAr:
          'تعيين مشروع ثابت (/م/): الاستمارة لم تنص على صوت حصري واحد لهذا البند، والتثبيت المرجعي يتم بقرار الأخصائي.',
    ),
    Subscale1ItemSpec(
      itemId: 's1_d4_02',
      dimension: Subscale1DimensionId.figureGround,
      isTraining: false,
      orderInDimension: 2,
      sourcePageNote: 'استمارة ص9 + التسجيل الصوتي 5 للمؤلف',
      stimulusLabelAr: 'كلب',
      primaryAssetPath: 'assets/assessment/subscale1/d4_dog.png',
      examinerPromptAr:
          'حدد صورة «كلب» واطلب من الطفل أن يعين الصوت /ك/ كشكل ويعزله عن باقي أصوات الكلمة كأرضية (مثال المؤلف في التسجيل الخامس).',
      childResponseInstructionAr: 'يعين الطفل الصوت /ك/ معزولاً عن كلمة «كلب».',
      interactionKind: Subscale1InteractionKind.figureGroundIsolation,
      referenceTargetLabel: 'كلب',
      targetPhonemeDisplay: '/ك/',
      fixedProjectMapping: false,
      hasExclusivePrintedAnswer: true,
    ),
    Subscale1ItemSpec(
      itemId: 's1_d4_03',
      dimension: Subscale1DimensionId.figureGround,
      isTraining: false,
      orderInDimension: 3,
      sourcePageNote: 'استمارة ص9 + بطاقات البُعد الرابع المرفقة',
      stimulusLabelAr: 'بطة',
      primaryAssetPath: 'assets/assessment/subscale1/d4_duck.png',
      examinerPromptAr:
          'حدد صورة «بطة» واطلب من الطفل تعيين الصوت /ب/ كشكل وعزله عن باقي أصوات الكلمة كأرضية.',
      childResponseInstructionAr: 'يعين الطفل الصوت المطلوب معزولاً (/ب/).',
      interactionKind: Subscale1InteractionKind.figureGroundIsolation,
      referenceTargetLabel: 'بطة',
      targetPhonemeDisplay: '/ب/',
      fixedProjectMapping: true,
      hasExclusivePrintedAnswer: false,
      sourceCaveatAr:
          'تعيين مشروع ثابت (/ب/): لم يرد مفتاح إجابة منشور لهذا البند، والاعتماد النهائي بيد الأخصائي.',
    ),
    Subscale1ItemSpec(
      itemId: 's1_d4_04',
      dimension: Subscale1DimensionId.figureGround,
      isTraining: false,
      orderInDimension: 4,
      sourcePageNote: 'البطاقات الأربع المنفصلة للبُعد الرابع',
      stimulusLabelAr: 'هرم',
      primaryAssetPath: 'assets/assessment/subscale1/d4_pyramid.png',
      examinerPromptAr:
          'حدد صورة «هرم» واطلب من الطفل تعيين الصوت /هـ/ كشكل وعزله عن باقي أصوات الكلمة كأرضية.',
      childResponseInstructionAr: 'يعين الطفل الصوت المطلوب معزولاً (/هـ/).',
      interactionKind: Subscale1InteractionKind.figureGroundIsolation,
      referenceTargetLabel: 'هرم',
      targetPhonemeDisplay: '/هـ/',
      fixedProjectMapping: true,
      hasExclusivePrintedAnswer: false,
      sourceCaveatAr:
          'تعيين مشروع ثابت (/هـ/): لم يرد مفتاح إجابة منشور لهذا البند، والاعتماد النهائي بيد الأخصائي.',
    ),
    Subscale1ItemSpec(
      itemId: 's1_d4_05',
      dimension: Subscale1DimensionId.figureGround,
      isTraining: false,
      orderInDimension: 5,
      sourcePageNote: 'البطاقات الأربع المنفصلة للبُعد الرابع',
      stimulusLabelAr: 'فيل',
      primaryAssetPath: 'assets/assessment/subscale1/d4_elephant.png',
      examinerPromptAr:
          'حدد صورة «فيل» واطلب من الطفل تعيين الصوت /ف/ كشكل وعزله عن باقي أصوات الكلمة كأرضية.',
      childResponseInstructionAr: 'يعين الطفل الصوت المطلوب معزولاً (/ف/).',
      interactionKind: Subscale1InteractionKind.figureGroundIsolation,
      referenceTargetLabel: 'فيل',
      targetPhonemeDisplay: '/ف/',
      fixedProjectMapping: true,
      hasExclusivePrintedAnswer: false,
      sourceCaveatAr:
          'تعيين مشروع ثابت (/ف/): لم يرد مفتاح إجابة منشور لهذا البند، والاعتماد النهائي بيد الأخصائي.',
    ),
    Subscale1ItemSpec(
      itemId: 's1_d4_06',
      dimension: Subscale1DimensionId.figureGround,
      isTraining: false,
      orderInDimension: 6,
      sourcePageNote: 'البطاقات الأربع المنفصلة للبُعد الرابع',
      stimulusLabelAr: 'شوكة',
      primaryAssetPath: 'assets/assessment/subscale1/d4_fork.png',
      examinerPromptAr:
          'حدد صورة «شوكة» واطلب من الطفل تعيين الصوت /ش/ كشكل وعزله عن باقي أصوات الكلمة كأرضية.',
      childResponseInstructionAr: 'يعين الطفل الصوت المطلوب معزولاً (/ش/).',
      interactionKind: Subscale1InteractionKind.figureGroundIsolation,
      referenceTargetLabel: 'شوكة',
      targetPhonemeDisplay: '/ش/',
      fixedProjectMapping: true,
      hasExclusivePrintedAnswer: false,
      sourceCaveatAr:
          'تعيين مشروع ثابت (/ش/): لم يرد مفتاح إجابة منشور لهذا البند، والاعتماد النهائي بيد الأخصائي.',
    ),
  ];

  static List<Subscale1ItemSpec> itemsForDimension(
    Subscale1DimensionId dimension,
  ) => [
    for (final item in scoredItems)
      if (item.dimension == dimension) item,
  ];
}
