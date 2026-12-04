import '../animation/yasser/yasser_animation_state.dart';

/// A single natural spoken reaction paired with its bundled ElevenLabs script ID
/// and expressive character pose.
class YasserDynamicLine {
  final String scriptId;
  final String arabicText;
  final YasserAnimationState pose;

  const YasserDynamicLine({
    required this.scriptId,
    required this.arabicText,
    required this.pose,
  });
}

/// Non-repetitive dynamic pool of natural Egyptian Arabic encouragement,
/// gentle retry, listening cues, and interactive Yasser tap reactions.
///
/// Designed specifically to avoid robotic/repetitive templates (such as
/// overusing "يا بطل") so every response feels authentic, warm, and spontaneous.
class YasserEncouragementPool {
  YasserEncouragementPool._();

  static final YasserEncouragementPool instance = YasserEncouragementPool._();

  int _praiseIdx = 0;
  int _retryIdx = 0;
  int _tapIdx = 0;
  int _listenIdx = 0;
  int _readyIdx = 0;

  /// Varied celebratory/praise lines paired with dedicated ElevenLabs WAVs.
  static const List<YasserDynamicLine> praiseLines = [
    YasserDynamicLine(
      scriptId: 'yasser_praise_1',
      arabicText: 'يا سلام عليك! صوتك طالع واضح وجميل قوي!',
      pose: YasserAnimationState.celebrating,
    ),
    YasserDynamicLine(
      scriptId: 'yasser_praise_2',
      arabicText: 'إيه الشطارة دي كلها! فرحتني بصوتك العسل!',
      pose: YasserAnimationState.happy,
    ),
    YasserDynamicLine(
      scriptId: 'yasser_praise_3',
      arabicText: 'هايل جداً! نطقتها صح من أول مرة، كمّل كده!',
      pose: YasserAnimationState.celebrating,
    ),
    YasserDynamicLine(
      scriptId: 'yasser_praise_4',
      arabicText: 'الله ينوّر عليك! بتتقدم بسرعة وشغلك رائع!',
      pose: YasserAnimationState.encouraging,
    ),
  ];

  /// Varied gentle retry lines paired with dedicated ElevenLabs WAVs.
  static const List<YasserDynamicLine> gentleRetryLines = [
    YasserDynamicLine(
      scriptId: 'yasser_retry_1',
      arabicText: 'قريب أوي! تعالَ نجرب تاني بالراحة، وهتطلع زي العسل!',
      pose: YasserAnimationState.gentleRetry,
    ),
    YasserDynamicLine(
      scriptId: 'yasser_retry_2',
      arabicText: 'ولا يهمك خالص! خد نفس هادي، اسمعني كويس، وقولها معايا!',
      pose: YasserAnimationState.encouraging,
    ),
  ];

  /// Playful interactive lines when the child taps Yasser on screen.
  static const List<YasserDynamicLine> tapReactionLines = [
    YasserDynamicLine(
      scriptId: 'yasser_tap_1',
      arabicText: 'ههه! أنا هنا معاك على طول! جاهز نلعب بالأصوات؟',
      pose: YasserAnimationState.waving,
    ),
    YasserDynamicLine(
      scriptId: 'yasser_tap_2',
      arabicText:
          'مبسوط إنك بتضغط عليّا! يلا ندوس على المايك ونسمع صوتك الجميل!',
      pose: YasserAnimationState.happy,
    ),
  ];

  static const List<String> _listeningLines = [
    'أنا سامعك كويس.. اتكلم براحتك وبصوت واضح!',
    'وداني معاك! يلا نسمع صوتك الجميل.',
    'هادي خالص وأنا بسمعك دلوقتي!',
  ];

  static const List<String> _readyPrompts = [
    'جاهز تسمّعني صوتك الجميل؟ اضغط على المايك ونطق سوا!',
    'دورك دلوقتي! اضغط على المايك وقول الكلمة براحتك.',
    'يلا نجرب سوا! دوس على المايك لما تكون جاهز.',
  ];

  YasserDynamicLine nextPraise() {
    final line = praiseLines[_praiseIdx % praiseLines.length];
    _praiseIdx++;
    return line;
  }

  String nextWordPraise(String wordArabic) {
    final idx = _praiseIdx % 4;
    _praiseIdx++;
    return switch (idx) {
      0 => 'يا سلام عليك! نطقت كلمة "$wordArabic" واضحة وجميلة قوي!',
      1 => 'إيه الشطارة دي كلها! كلمة "$wordArabic" طلعت منك عسل!',
      2 => 'هايل جداً! نطقت "$wordArabic" صح من أول مرة!',
      _ => 'الله ينوّر عليك! نطقك لكلمة "$wordArabic" رائع ومظبوط!',
    };
  }

  YasserDynamicLine nextGentleRetry() {
    final line = gentleRetryLines[_retryIdx % gentleRetryLines.length];
    _retryIdx++;
    return line;
  }

  YasserDynamicLine nextTapReaction() {
    final line = tapReactionLines[_tapIdx % tapReactionLines.length];
    _tapIdx++;
    return line;
  }

  String nextListeningCue() {
    final line = _listeningLines[_listenIdx % _listeningLines.length];
    _listenIdx++;
    return line;
  }

  String nextReadyPrompt() {
    final line = _readyPrompts[_readyIdx % _readyPrompts.length];
    _readyIdx++;
    return line;
  }

  /// Resets rotation counters (useful in deterministic unit tests).
  void reset() {
    _praiseIdx = 0;
    _retryIdx = 0;
    _tapIdx = 0;
    _listenIdx = 0;
    _readyIdx = 0;
  }
}
