/// Bibliographic facts about the instrument this app delivers.
///
/// Every string below is taken from the printed cover and the printed
/// introduction of the examiner's manual (الدليل) supplied with the project.
/// Nothing here is invented: if a fact is not printed on the manual it must
/// not be added to this file.
abstract final class ScaleInfo {
  /// Arabic scale name – also the application name.
  static const String titleAr = 'مقياس الوعي الصوتي المصوّر';

  /// Population line printed under the title.
  static const String populationAr = 'للأطفال العاديين وذوي الإعاقات';

  /// Full Arabic name as printed on the cover.
  static const String fullTitleAr =
      'مقياس الوعي الصوتي المصوّر للأطفال العاديين وذوي الإعاقات';

  static const String titleEn =
      'Phonological Awareness Pictorial Scale for Children without and with Disabilities';

  static const String abbreviation = 'PAPS-II';

  static const String editionAr = 'الإصدار الثاني ٢٠٢٦';

  static const String manualAr = 'دليل المقياس';

  // ── Author (as printed on the cover) ─────────────────────────────────────
  static const String authorHonorific = 'الأستاذ الدكتور';
  static const String authorName = 'عادل عبدالله محمد';
  static const String authorShortName = 'أ.د. عادل عبدالله محمد';

  /// The three role lines printed under the author's name on the cover.
  static const String authorRoleLine1 = 'أستاذ التربية الخاصة';
  static const String authorRoleLine2 =
      'والعميد الأسبق والمؤسس لكلية علوم الإعاقة والتأهيل';
  static const String authorRoleLine3 = 'جامعة الزقازيق';

  static const String authorRole =
      '$authorRoleLine1 • $authorRoleLine2 — $authorRoleLine3';

  /// One-paragraph biography built only from the cover credentials.
  static const String authorBio =
      'الأستاذ الدكتور عادل عبدالله محمد هو مؤلف ومُعِدّ المقياس. يعمل أستاذًا '
      'للتربية الخاصة، وهو العميد الأسبق والمؤسس لكلية علوم الإعاقة والتأهيل '
      'بجامعة الزقازيق. وقد أعدّ هذا الدليل بإصداره الثاني لقياس الوعي الصوتي '
      '(الفونولوجي) لدى الأطفال العاديين وذوي الإعاقات.';

  // ── Scale overview (paraphrased from the printed introduction/guide) ─────
  static const String purpose =
      'يهدف المقياس إلى تحديد مستوى الوعي الفونولوجي (الصوتي) لدى الطفل وتقييمه، '
      'عبر مجموعة من المهام المصوّرة التي تعين على فهم قدراته الصوتية واللغوية، '
      'وهو ما يساعده على التهجي والقراءة مستقبلًا.';

  static const String structure =
      'يتضمن المقياس مستويين عامين هما «الوعي بالكلمة» و«الوعي الفونيمي»، '
      'ويندرج تحتهما أربعة مقاييس فرعية: تعرّف الكلمة وتمييز الأصوات، '
      'والوعي بالمقاطع، والوعي بالسجع والجناس، والوعي الفونيمي. '
      'وتُمنح درجة واحدة للاستجابة الصحيحة وصفر للاستجابة الخاطئة أو عدم الاستجابة.';

  static const String subscale1 =
      'المقياس الفرعي الأول (تعرّف الكلمة وتمييز الأصوات) مُفعّل في هذا التطبيق '
      'بأبعاده الأربعة: الانتباه للكلمات ومعرفتها، والتمييز بين الأصوات، '
      'وتذكّر الأصوات، والشكل والأرضية — بدرجة قصوى ١٨.';

  static const String confidentiality =
      'المعلومات التي تُجمع بواسطة المقياس سرية، ولا تُستخدم إلا لأغراض البحث '
      'العلمي والتقييم التربوي.';

  static const String examinerNote =
      'يقوم محرك الذكاء الاصطناعي الصوتي بالتقييم الأولي لاستجابات الطفل وفق '
      'قواعد المقياس، مع إتاحة المراجعة والتعديل المباشر للأخصائي لاعتماد '
      'الدرجة النهائية.';
}
