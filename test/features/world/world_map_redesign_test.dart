import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liqaa_app/features/world/data/child_world_repository.dart';
import 'package:liqaa_app/features/world/presentation/cubits/child_world_cubit.dart';
import 'package:liqaa_app/features/world/presentation/views/world_map_view.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets(
    'WorldMapView shows Page-26 regions, coming-soon preview sheet, separated free practice strip, and specialist banner',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final cubit = ChildWorldCubit(ChildWorldRepository(prefs));
      addTearDown(cubit.close);

      var returnedToCase = false;

      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(
        ScreenUtilInit(
          designSize: const Size(390, 844),
          builder: (_, _) => MaterialApp(
            home: Directionality(
              textDirection: TextDirection.rtl,
              child: BlocProvider<ChildWorldCubit>.value(
                value: cubit,
                child: MediaQuery(
                  data: const MediaQueryData(
                    size: Size(390, 844),
                    disableAnimations: true,
                  ),
                  child: WorldMapView(
                    caseId: 'c1',
                    caseName: 'سيف محمود',
                    onReturnToCase: () => returnedToCase = true,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('الوعي بالكلمة'), findsOneWidget);
      expect(find.text('الوعي الفونيمي'), findsWidgets);
      expect(find.text('تعرف الكلمة وتمييز الأصوات'), findsOneWidget);
      expect(find.text('الوعي بالمقاطع'), findsOneWidget);
      expect(find.text('الوعي بالسجع والجناس'), findsOneWidget);
      expect(find.text('مغامرات التدريب الحر'), findsOneWidget);
      expect(find.textContaining('سيف محمود'), findsOneWidget);

      // Tap coming-soon Phonemic Awareness station -> opens Page-26 6 dimensions sheet
      await tester.tap(find.text('الوعي الفونيمي').last);
      await tester.pumpAndSettle();
      expect(find.text('تحديد الفونيم المقابل'), findsOneWidget);
      expect(find.text('حذف الفونيمات'), findsOneWidget);

      await tester.tap(find.text('فهمت'));
      await tester.pumpAndSettle();

      // Switch to accessible list mode
      await tester.tap(find.text('قائمة'));
      await tester.pumpAndSettle();
      expect(find.text('محطات المقياس المنظمة (ص٢٦)'), findsOneWidget);

      // Tap return to case button
      await tester.tap(find.text('العودة لملف الحالة'));
      await tester.pump();
      expect(returnedToCase, true);
    },
  );
}
