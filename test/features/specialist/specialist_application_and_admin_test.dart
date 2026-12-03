import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liqaa_app/features/authentication/data/models/specialist_application.dart';
import 'package:liqaa_app/features/authentication/data/models/user_model.dart';
import 'package:liqaa_app/features/authentication/data/repos/auth_repo.dart';
import 'package:liqaa_app/features/authentication/presentation/cubits/auth_cubit.dart';
import 'package:liqaa_app/features/specialist/data/repos/specialist_admin_repository.dart';
import 'package:liqaa_app/features/specialist/presentation/views/admin_specialist_review_view.dart';
import 'package:liqaa_app/features/specialist/presentation/views/specialist_application_view.dart';

class _FakeCallableClient implements SpecialistCallableClient {
  final List<(String, Map<String, dynamic>)> calls = [];

  @override
  Future<Map<String, dynamic>> call(
    String functionName,
    Map<String, dynamic> data,
  ) async {
    calls.add((functionName, data));
    return {'ok': true};
  }
}

class _FakeAdminRepo extends SpecialistAdminRepository {
  SpecialistApplication? ownApp;
  List<SpecialistApplication> items;
  final _FakeCallableClient fakeClient;

  _FakeAdminRepo({this.items = const [], required this.fakeClient})
    : super(firestore: null, callableClient: fakeClient);

  @override
  Future<SpecialistApplication?> getOwnApplication(String uid) async => ownApp;

  @override
  Future<SpecialistApplication> saveApplicationDraft(
    SpecialistApplication application,
  ) async {
    ownApp = application.copyWith(
      status: SpecialistApplicationStatus.incomplete,
    );
    return ownApp!;
  }

  @override
  Future<SpecialistApplication> submitOrResubmitApplication(
    SpecialistApplication application,
  ) async {
    ownApp = application.copyWith(
      status: SpecialistApplicationStatus.pending,
      submittedAt: DateTime(2026, 12, 3),
    );
    return ownApp!;
  }

  @override
  Future<List<SpecialistApplication>> listApplications() async => items;
}

class _FakeAuthRepo implements AuthRepo {
  @override
  Future<UserModel?> getCurrentUser() async => null;

  @override
  Future<AuthResult<UserModel>> login({
    required String identity,
    required String password,
    UserRole? preferredRole,
  }) async => const AuthResult.failure('unused');

  @override
  Future<void> logout() async {}

  @override
  Future<AuthResult<UserModel>> refreshSession() async => AuthResult.success(
    UserModel(
      id: 'spec-pending',
      name: 'أ. سلمى',
      email: 'salma@example.invalid',
      role: UserRole.child,
      requestedRole: UserRole.specialist,
      applicationStatus: SpecialistApplicationStatus.pending,
      createdAt: DateTime(2026),
    ),
  );

  @override
  Future<AuthResult<UserModel>> register({
    required String name,
    required String email,
    required String password,
    UserRole role = UserRole.child,
    String? organization,
  }) async => const AuthResult.failure('unused');

  @override
  Future<AuthResult<bool>> resetPassword({
    required String email,
    required String newPassword,
  }) async => const AuthResult.failure('unused');

  @override
  Future<AuthResult<bool>> sendPasswordReset({required String email}) async =>
      const AuthResult.failure('unused');

  @override
  Future<AuthResult<bool>> verifyOtp({
    required String email,
    required String otp,
  }) async => const AuthResult.failure('unused');
}

void main() {
  testWidgets('SpecialistApplicationView saves draft and submits for review', (
    tester,
  ) async {
    final client = _FakeCallableClient();
    final repo = _FakeAdminRepo(fakeClient: client);
    final authRepo = _FakeAuthRepo();
    final cubit = AuthCubit(authRepo);
    addTearDown(cubit.close);

    final pendingUser = UserModel(
      id: 'spec-pending',
      name: 'أ. سلمى',
      email: 'salma@example.invalid',
      role: UserRole.child,
      requestedRole: UserRole.specialist,
      applicationStatus: SpecialistApplicationStatus.incomplete,
      createdAt: DateTime(2026),
    );

    await tester.pumpWidget(
      ScreenUtilInit(
        designSize: const Size(390, 844),
        builder: (_, _) => MaterialApp(
          home: BlocProvider<AuthCubit>.value(
            value: cubit,
            child: SpecialistApplicationView(
              adminRepository: repo,
              authRepository: authRepo,
              initialUser: pendingUser,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('بوابة اعتماد الأخصائي'), findsOneWidget);
    expect(find.text('ملف غير مكتمل'), findsOneWidget);

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(1), 'مركز النور للنطق');
    await tester.enterText(fields.at(2), 'تخاطب وتربية خاصة');

    await tester.ensureVisible(find.text('إرسال للمراجعة'));
    await tester.tap(find.text('إرسال للمراجعة'));
    await tester.pumpAndSettle();

    expect(repo.ownApp?.status, SpecialistApplicationStatus.pending);
    expect(find.text('قيد المراجعة الإدارية'), findsOneWidget);
  });

  testWidgets(
    'AdminSpecialistReviewView lists pending applications and approves',
    (tester) async {
      final client = _FakeCallableClient();
      final repo = _FakeAdminRepo(
        fakeClient: client,
        items: [
          SpecialistApplication(
            uid: 'u-101',
            name: 'د. طارق محمود',
            email: 'tarek@example.invalid',
            organization: 'عيادة البيان',
            specialty: 'أخصائي تخاطب',
            status: SpecialistApplicationStatus.pending,
            createdAt: DateTime(2026, 12, 1),
            updatedAt: DateTime(2026, 12, 2),
          ),
        ],
      );

      await tester.pumpWidget(
        ScreenUtilInit(
          designSize: const Size(390, 844),
          builder: (_, _) => MaterialApp(
            home: AdminSpecialistReviewView(
              adminRepository: repo,
              authRepository: _FakeAuthRepo(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('د. طارق محمود'), findsOneWidget);
      await tester.tap(find.text('اعتماد'));
      await tester.pumpAndSettle();

      expect(client.calls.single.$1, 'reviewSpecialistApplication');
      expect(client.calls.single.$2['targetUid'], 'u-101');
      expect(client.calls.single.$2['decision'], 'approve');
    },
  );
}
