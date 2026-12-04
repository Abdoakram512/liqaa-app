import '../../../core/animation/yasser/yasser_viseme.dart';

/// Timed mouth articulation cue paired with an optional phoneme label.
class YasserVisemeCue {
  final int startMs;
  final YasserViseme pose;
  final String phoneme;

  const YasserVisemeCue(this.startMs, this.pose, [this.phoneme = '']);
}

/// Articulation cues annotated against bundled WAV prompts and dynamic Arabic words.
class YasserPrompt {
  final String assetPath;
  final List<(int, YasserViseme)> _cues;

  const YasserPrompt(this.assetPath, this._cues);

  List<(int, YasserViseme)> get cues => _cues;

  static const byWordId = {
    'word_samaka': YasserPrompt('pronunciation/prompts/samaka.wav', [
      (140, YasserViseme.teeth), // س
      (229, YasserViseme.open), // َ
      (324, YasserViseme.closed), // م
      (410, YasserViseme.open), // َ
      (523, YasserViseme.consonant), // ك
      (562, YasserViseme.midOpen), // ة
      (645, YasserViseme.rest),
    ]),
    'word_kora': YasserPrompt('pronunciation/prompts/kora.wav', [
      (188, YasserViseme.consonant), // ك
      (219, YasserViseme.rounded), // ُ
      (309, YasserViseme.consonant), // ر
      (330, YasserViseme.open), // َ
      (383, YasserViseme.rest),
    ]),
  };

  /// All 150 bundled ElevenLabs Egyptian Arabic WAV scripts (id -> durationMs).
  static const Map<String, int> bundledScriptDurationsMs = {
    'g01': 3581,
    'g02': 3367,
    'g03': 3609,
    'g04': 3606,
    'g05': 2801,
    'g06': 3626,
    'g07': 3274,
    'g08': 3070,
    'ob01': 3893,
    'ob02': 4000,
    'ob03': 3662,
    'ob04': 3489,
    'ob05': 4412,
    'ob06': 3729,
    'ob07': 3627,
    'ob08': 2310,
    'wi01': 4751,
    'wi02': 4630,
    'wi03': 3756,
    'wi04': 4372,
    'wi05': 4581,
    'wi06': 4489,
    'wi07': 4024,
    'wi08': 3026,
    'ex01': 4690,
    'ex02': 2677,
    'ex03': 3186,
    'ex04': 2229,
    'ex05': 2950,
    'ex06': 3176,
    'ex07': 3726,
    'ex08': 2617,
    'ai01': 3949,
    'ai02': 4070,
    'ai03': 4012,
    'ai04': 4685,
    'ai05': 3515,
    'ai06': 5054,
    'ai07': 3553,
    'ai08': 3563,
    'ev01': 2289,
    'ev02': 2582,
    'ev03': 2357,
    'ev04': 1465,
    'ev05': 2039,
    'ev06': 2485,
    'ev07': 1693,
    'ev08': 2234,
    'ev09': 1948,
    'ev10': 2319,
    'ev11': 2308,
    'ev12': 2948,
    'ev13': 2045,
    'ev14': 2307,
    'ev15': 1109,
    'ev16': 2081,
    'ev17': 2092,
    'ev18': 1916,
    'ev19': 2023,
    'ev20': 1707,
    'ev21': 1685,
    'ev22': 2147,
    'ev23': 2952,
    'ev24': 2319,
    'ev25': 1902,
    'ev26': 2454,
    'ev27': 2699,
    'ev28': 3008,
    'le01': 2850,
    'le02': 2583,
    'le03': 2613,
    'le04': 2736,
    'le05': 2121,
    'le06': 2981,
    'le07': 3415,
    'le08': 2884,
    'en01': 2055,
    'en02': 2482,
    'en03': 2442,
    'en04': 2936,
    'en05': 3232,
    'en06': 2668,
    'en07': 2160,
    'en08': 3715,
    'ca01': 3240,
    'ca02': 2836,
    'ca03': 3494,
    'ca04': 3505,
    'ca05': 3278,
    'ca06': 2600,
    'ca07': 3311,
    'ca08': 3155,
    'ic01': 3517,
    'ic02': 2598,
    'ic03': 4343,
    'ic04': 3456,
    'ic05': 3666,
    'ic06': 3030,
    'ic07': 3782,
    'ic08': 2855,
    'us01': 4728,
    'us02': 3882,
    'us03': 4234,
    'us04': 4376,
    'us05': 3833,
    'us06': 3314,
    'rp01': 4350,
    'rp02': 3609,
    'rp03': 3628,
    'rp04': 3886,
    'rp05': 3368,
    'rp06': 4918,
    'rw01': 2927,
    'rw02': 3685,
    'rw03': 2543,
    'rw04': 3258,
    'rw05': 2468,
    'rw06': 2880,
    'rw07': 2608,
    'rw08': 2458,
    'ss01': 4243,
    'ss02': 4334,
    'ss03': 3711,
    'ss04': 3344,
    'ss05': 3027,
    'ss06': 3289,
    'rg01': 4005,
    'rg02': 3859,
    'rg03': 3432,
    'rg04': 3862,
    'rg05': 4701,
    'rg06': 4427,
    'rg07': 3686,
    'rg08': 3119,
    'fw01': 3626,
    'fw02': 3128,
    'fw03': 3901,
    'fw04': 2829,
    'fw05': 2648,
    'fw06': 3704,
    'fw07': 3342,
    'fw08': 2169,
    'st01': 4275,
    'st02': 4537,
    'st03': 3742,
    'st04': 4196,
    'st05': 4577,
    'st06': 4926,
    'st07': 4143,
    'st08': 4489,
    'map01': 4042,
    'map02': 4189,
    'map03': 4965,
    'map04': 5060,
    'map05': 4441,
    'paps01': 5766,
    'paps02': 4125,
    'paps03': 3621,
    'paps04': 4469,
    'paps05': 3673,
    'paps06': 4531,
    'ob_paps01': 7783,
    'ob_paps02': 6401,
    'ob_paps03': 5784,
    'react01': 3586,
    'react02': 2988,
    'react03': 3789,
    'react04': 3901,
    'react05': 4300,
    'react06': 4838,
    'react07': 2942,
    'react08': 4184,
    // 24 Subscale 1 standalone words (Ashraf eleven_v4, 24kHz mono PCM16)
    's1w_cap': 570,
    's1w_eggs': 610,
    's1w_cucumber': 590,
    's1w_tuktuk': 630,
    's1w_door': 570,
    's1w_apples': 810,
    's1w_car': 850,
    's1w_lantern': 830,
    's1w_mouse': 710,
    's1w_plane': 670,
    's1w_fish': 630,
    's1w_girl': 690,
    's1w_dates': 730,
    's1w_book': 670,
    's1w_cup': 690,
    's1w_shirt': 830,
    's1w_ship': 730,
    's1w_safeena': 710,
    's1w_duck': 590,
    's1w_comb': 630,
    's1w_dog': 570,
    's1w_pyramid': 630,
    's1w_elephant': 630,
    's1w_fork': 610,
    // 22 Isolated Arabic phonemes (pure phonetic sounds, never letter names)
    'ph_k': 310,
    'ph_sad': 470,
    'ph_kh': 450,
    'ph_f': 490,
    'ph_ta': 290,
    'ph_m': 470,
    'ph_b': 330,
    'ph_h': 430,
    'ph_sh': 490,
    'ph_s': 570,
    'ph_r': 550,
    'ph_q': 250,
    'ph_l': 450,
    'ph_g': 410,
    'ph_z': 530,
    'ph_t': 290,
    'ph_d': 330,
    'ph_n': 570,
    'ph_dad': 370,
    'ph_ayn': 370,
    'ph_ha': 570,
    'ph_th': 490,
  };

  /// Maps vocabulary word IDs and Adventure Book aliases to their bundled
  /// ElevenLabs word-introduction WAV ID (`ev01`..`ev28`).
  static const Map<String, String> bundledWordScriptIds = {
    'word_kora': 'ev01',
    'word_samaka': 'ev02',
    'word_batta': 'ev03',
    'word_2etta': 'ev04',
    'word_qetta': 'ev04',
    'word_arnab': 'ev05',
    'word_shams': 'ev06',
    'word_kalb': 'ev07',
    'word_tofa7a': 'ev08',
    'word_tuffaha': 'ev08',
    'word_moza': 'ev09',
    'word_gamal': 'ev10',
    'word_7osan': 'ev11',
    'word_feel': 'ev12',
    'word_fil': 'ev12',
    'word_alam': 'ev13',
    'word_qalam': 'ev13',
    'word_ketab': 'ev14',
    'word_beit': 'ev15',
    'word_3arabeya': 'ev16',
    'word_sayara': 'ev16',
    'word_bab': 'ev17',
    'word_tayara': 'ev18',
    'word_walad': 'ev19',
    'word_bent': 'ev20',
    'word_3ein': 'ev21',
    'word_eed': 'ev22',
    'word_regl': 'ev23',
    'word_ta3lab': 'ev24',
    'word_dahab': 'ev25',
    'word_zarafa': 'ev26',
    'word_zerafa': 'ev26',
    'word_hodhod': 'ev27',
    'word_farasha': 'ev28',
    'map_welcome_word_awareness': 'map01',
    'map_coming_soon_cue': 'map02',
    's1_intro_friendly': 'map03',
    's1_training_to_scored': 'map04',
    's1_completion_praise': 'map05',
    'paps2_welcome_scale': 'paps01',
    's1_stage_b_intro': 'paps02',
    's1_stage_c_intro': 'paps03',
    's1_stage_d_intro': 'paps04',
    'yasser_mic_prompt': 'paps05',
    's1_stage_complete_praise': 'paps06',
    'onboarding_paps_welcome': 'ob_paps01',
    'onboarding_paps_explore': 'ob_paps02',
    'onboarding_paps_ready': 'ob_paps03',
    'yasser_praise_1': 'react01',
    'yasser_praise_2': 'react02',
    'yasser_praise_3': 'react03',
    'yasser_praise_4': 'react04',
    'yasser_retry_1': 'react05',
    'yasser_retry_2': 'react06',
    'yasser_tap_1': 'react07',
    'yasser_tap_2': 'react08',
    // Subscale 1 item & card aliases -> standalone word WAVs
    's1_d1_t1': 's1w_cap',
    'train_cap': 's1w_cap',
    's1_d1_t2': 's1w_eggs',
    'train_eggs': 's1w_eggs',
    's1_d1_01': 's1w_cucumber',
    'd1_cucumber': 's1w_cucumber',
    's1_d1_02': 's1w_tuktuk',
    'd1_tuktuk': 's1w_tuktuk',
    's1_d1_03': 's1w_door',
    'd1_door': 's1w_door',
    's1_d1_04': 's1w_apples',
    'd1_apples': 's1w_apples',
    'd2_car': 's1w_car',
    'd2_lantern': 's1w_lantern',
    'd2_mouse': 's1w_mouse',
    'd2_plane': 's1w_plane',
    'd2_fish': 's1w_fish',
    'd2_girl': 's1w_girl',
    'd2_dates': 's1w_dates',
    'd2_book': 's1w_book',
    'd3_cup': 's1w_cup',
    'd3_shirt': 's1w_shirt',
    'd3_ship': 's1w_ship',
    'd3_ship_safeena': 's1w_safeena',
    'd3_duck': 's1w_duck',
    's1_d4_01': 's1w_comb',
    'd4_comb': 's1w_comb',
    's1_d4_02': 's1w_dog',
    'd4_dog': 's1w_dog',
    's1_d4_03': 's1w_duck',
    'd4_duck': 's1w_duck',
    's1_d4_04': 's1w_pyramid',
    'd4_pyramid': 's1w_pyramid',
    's1_d4_05': 's1w_elephant',
    'd4_elephant': 's1w_elephant',
    's1_d4_06': 's1w_fork',
    'd4_fork': 's1w_fork',
  };

  /// Maps Arabic phoneme symbols (e.g. `ك`, `/ك/`, `هـ`, `/ص/`) to their
  /// bundled isolated-phoneme WAV script ID.
  static const Map<String, String> bundledPhonemeScriptIds = {
    'ك': 'ph_k',
    'ص': 'ph_sad',
    'خ': 'ph_kh',
    'ف': 'ph_f',
    'ط': 'ph_ta',
    'م': 'ph_m',
    'ب': 'ph_b',
    'ه': 'ph_h',
    'هـ': 'ph_h',
    'ش': 'ph_sh',
    'س': 'ph_s',
    'ر': 'ph_r',
    'ق': 'ph_q',
    'ل': 'ph_l',
    'ج': 'ph_g',
    'ز': 'ph_z',
    'ت': 'ph_t',
    'د': 'ph_d',
    'ن': 'ph_n',
    'ض': 'ph_dad',
    'ع': 'ph_ayn',
    'ح': 'ph_ha',
    'ث': 'ph_th',
  };

  /// Resolves an Arabic phoneme symbol (with or without `/.../` slashes) to its
  /// bundled isolated-phoneme script ID, or null if unsupported.
  static String? scriptIdForPhoneme(String phonemeDisplay) {
    final cleaned = phonemeDisplay.replaceAll('/', '').trim();
    return bundledPhonemeScriptIds[cleaned];
  }

  /// Returns the bundled relative AssetSource path for any of the 150 script
  /// IDs or mapped vocabulary word IDs, or null if not bundled.
  static String? bundledAssetPathForScript(String scriptId) {
    final resolvedId = bundledScriptDurationsMs.containsKey(scriptId)
        ? scriptId
        : bundledWordScriptIds[scriptId];
    if (resolvedId == null) return null;
    return 'pronunciation/prompts/$resolvedId.wav';
  }

  /// Resolves a bundled [YasserPrompt] with timed visemes for studio word WAVs
  /// and all 150 synthesized Egyptian Arabic prompt WAVs.
  static YasserPrompt? resolvePrompt({
    required String scriptId,
    required String arabicText,
    String? explicitAssetPath,
  }) {
    final directWord = byWordId[scriptId];
    if (directWord != null) return directWord;

    final resolvedId = bundledScriptDurationsMs.containsKey(scriptId)
        ? scriptId
        : bundledWordScriptIds[scriptId];
    if (resolvedId != null) {
      final durationMs = bundledScriptDurationsMs[resolvedId] ?? 1800;
      final cues = cuesForWord(
        arabicWord: arabicText,
        duration: Duration(milliseconds: durationMs),
      ).map((c) => (c.startMs, c.pose)).toList(growable: false);
      return YasserPrompt('pronunciation/prompts/$resolvedId.wav', cues);
    }

    if (explicitAssetPath != null && explicitAssetPath.isNotEmpty) {
      final cleaned = explicitAssetPath.startsWith('assets/')
          ? explicitAssetPath.substring('assets/'.length)
          : explicitAssetPath;
      for (final sid in bundledScriptDurationsMs.keys) {
        if (cleaned == 'pronunciation/prompts/$sid.wav') {
          final durationMs = bundledScriptDurationsMs[sid] ?? 1800;
          final cues = cuesForWord(
            arabicWord: arabicText,
            duration: Duration(milliseconds: durationMs),
          ).map((c) => (c.startMs, c.pose)).toList(growable: false);
          return YasserPrompt(cleaned, cues);
        }
      }
    }
    return null;
  }

  /// Returns hand-tuned cues when a bundled studio WAV exists, or generates
  /// deterministic Arabic phoneme-approximate cues for any Arabic vocabulary word.
  static List<YasserVisemeCue> cuesForWord({
    String? wordId,
    required String arabicWord,
    Duration duration = const Duration(milliseconds: 900),
  }) {
    if (wordId != null && byWordId.containsKey(wordId)) {
      return byWordId[wordId]!._cues
          .map((e) => YasserVisemeCue(e.$1, e.$2))
          .toList(growable: false);
    }

    final clean = arabicWord.trim();
    if (clean.isEmpty) {
      return const [YasserVisemeCue(0, YasserViseme.rest)];
    }

    final parsed = <(String, YasserViseme)>[];
    for (final rune in clean.runes) {
      final ch = String.fromCharCode(rune);
      if (ch.trim().isEmpty) continue;
      parsed.add((ch, _visemeForArabicRune(ch)));
    }
    if (parsed.isEmpty) {
      return const [YasserVisemeCue(0, YasserViseme.rest)];
    }

    final totalMs = duration.inMilliseconds.clamp(250, 5000);
    final stepMs = mathMax(65, (totalMs * 0.84 / parsed.length).round());
    final out = <YasserVisemeCue>[];
    var cursor = 60;
    for (final item in parsed) {
      out.add(YasserVisemeCue(cursor, item.$2, item.$1));
      cursor += stepMs;
    }
    out.add(YasserVisemeCue(cursor, YasserViseme.rest, ''));
    return out;
  }

  static int mathMax(int a, int b) => a > b ? a : b;

  static YasserViseme _visemeForArabicRune(String ch) {
    switch (ch) {
      case 'م':
      case 'ب':
      case 'ْ':
        return YasserViseme.closed;
      case 'ف':
        return YasserViseme.labiodental;
      case 'و':
      case 'ؤ':
      case 'ُ':
      case 'ٌ':
        return YasserViseme.rounded;
      case 'س':
      case 'ص':
      case 'ز':
      case 'ذ':
      case 'ث':
      case 'ظ':
        return YasserViseme.teeth;
      case 'ا':
      case 'أ':
      case 'إ':
      case 'آ':
      case 'ى':
      case 'ع':
      case 'ح':
      case 'خ':
      case 'ق':
      case 'َ':
      case 'ً':
        return YasserViseme.wideOpen;
      case 'ي':
      case 'ئ':
      case 'ش':
      case 'ج':
      case 'ض':
      case 'ِ':
      case 'ٍ':
        return YasserViseme.midOpen;
      default:
        return YasserViseme.consonant;
    }
  }

  YasserViseme poseAt(Duration position) {
    for (var i = _cues.length - 1; i >= 0; i--) {
      final (startMs, pose) = _cues[i];
      if (position.inMilliseconds >= startMs) return pose;
    }
    return YasserViseme.rest;
  }
}
