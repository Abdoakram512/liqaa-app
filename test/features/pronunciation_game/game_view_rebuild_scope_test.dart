import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' as widgets;
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liqaa_app/app/dependency_injection/service_locator.dart';
import 'package:liqaa_app/core/ai/models/vocabulary_word.dart';
import 'package:liqaa_app/core/animation/yasser/yasser_interaction_engine.dart';
import 'package:liqaa_app/core/animation/yasser/yasser_viseme.dart';
import 'package:liqaa_app/core/theme/app_theme.dart';
import 'package:liqaa_app/core/widgets/yasser_avatar.dart';
import 'package:liqaa_app/core/widgets/yasser_character.dart';
import 'package:liqaa_app/features/pronunciation_game/cubits/pronunciation_game_cubit.dart';
import 'package:liqaa_app/features/pronunciation_game/cubits/pronunciation_game_state.dart';
import 'package:liqaa_app/features/pronunciation_game/views/pronunciation_game_view.dart';
import 'package:mocktail/mocktail.dart';

class _MockGameCubit extends MockCubit<PronunciationGameState>
    implements PronunciationGameCubit {}

const _word = VocabularyWord(
  id: 'word_kora',
  wordArabic: 'كورة',
  wordTransliteration: 'Koora',
  meaningEn: 'Ball',
  targetPhoneme: 'ك',
  targetPhonemeIpa: 'k',
  phonemeCategory: 'Velar Plosive',
  difficultyLevel: 1,
  expectedPhonemes: ['k', 'uː', 'r', 'a'],
  expectedArabicPhonemes: ['ك', 'و', 'ر', 'ة'],
  yasserTip: 'كـ كـ كورة',
  commonChildErrors: [],
);

/// While a child records, the cubit emits the mic amplitude ~20 times a second.
/// Those ticks must only rebuild the waveform and the mic orb, not the screen.
Future<ByteData> _font(String path) async =>
    ByteData.sublistView(Uint8List.fromList(File(path).readAsBytesSync()));

void main() {
  setUpAll(() async {
    await (FontLoader(
      'BalooBhaijaan2',
    )..addFont(_font('assets/fonts/BalooBhaijaan2.ttf'))).load();
    await (FontLoader('Tajawal')
          ..addFont(_font('assets/fonts/Tajawal-Regular.ttf'))
          ..addFont(_font('assets/fonts/Tajawal-Medium.ttf'))
          ..addFont(_font('assets/fonts/Tajawal-Bold.ttf')))
        .load();
  });

  setUp(() async {
    await sl.reset();
    YasserCharacter.enableRiveRuntime = false;
    YasserAvatar.enableRepeatingAnimations = false;
    YasserInteractionEngine.enableBlinkTimer = false;
  });

  tearDown(() async {
    YasserCharacter.enableRiveRuntime = true;
    YasserAvatar.enableRepeatingAnimations = true;
    YasserInteractionEngine.enableBlinkTimer = true;
    widgets.debugOnRebuildDirtyWidget = null;
  });

  Future<int> rebuildsPerTick(
    WidgetTester tester,
    PronunciationGameState Function(PronunciationGameState s, int i) next,
  ) async {
    const listening = PronunciationGameState(
      status: GameStatus.readyToSpeak,
      words: [_word],
      currentWord: _word,
      isListening: true,
      yasserMessage: 'يلا!',
    );
    final cubit = _MockGameCubit();
    when(() => cubit.state).thenReturn(listening);
    when(() => cubit.initializeGame()).thenAnswer((_) async {});
    final controller = _whenListenController(cubit, listening);

    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ScreenUtilInit(
        designSize: const Size(390, 844),
        builder: (_, _) => MaterialApp(
          theme: AppTheme.lightTheme,
          builder: (_, inner) => Directionality(
            textDirection: ui.TextDirection.rtl,
            child: MediaQuery(
              data: const MediaQueryData(
                size: Size(390, 844),
                disableAnimations: true,
              ),
              child: inner!,
            ),
          ),
          home: BlocProvider<PronunciationGameCubit>.value(
            value: cubit,
            child: const PronunciationGameView(),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));

    int rebuilds = 0;
    widgets.debugOnRebuildDirtyWidget = (_, _) => rebuilds++;
    const ticks = 20;
    var state = listening;
    for (int i = 1; i <= ticks; i++) {
      state = next(state, i);
      when(() => cubit.state).thenReturn(state);
      controller(state);
      await tester.pump(const Duration(milliseconds: 50));
    }
    widgets.debugOnRebuildDirtyWidget = null;
    await tester.pumpWidget(const SizedBox());
    return rebuilds ~/ ticks;
  }

  testWidgets('mic amplitude ticks rebuild only amplitude widgets', (
    tester,
  ) async {
    final perTick = await rebuildsPerTick(
      tester,
      (s, i) => s.copyWith(liveAmplitude: (i % 10) / 10 + 0.05),
    );
    // ignore: avoid_print
    print('[REBUILD] element rebuilds per amplitude tick: $perTick');
    expect(perTick, lessThan(40));
  });

  testWidgets('prompt viseme changes rebuild only the Yasser card', (
    tester,
  ) async {
    final perTick = await rebuildsPerTick(
      tester,
      (s, i) => s.copyWith(
        promptViseme: YasserViseme.values[i % YasserViseme.values.length],
      ),
    );
    // ignore: avoid_print
    print('[REBUILD] element rebuilds per viseme change: $perTick');
    expect(perTick, lessThan(60));
  });
}

/// Lets the test push states into a [MockCubit] stream on demand.
void Function(PronunciationGameState) _whenListenController(
  _MockGameCubit cubit,
  PronunciationGameState initial,
) {
  final controller = StreamController<PronunciationGameState>.broadcast();
  when(() => cubit.stream).thenAnswer((_) => controller.stream);
  return controller.add;
}
