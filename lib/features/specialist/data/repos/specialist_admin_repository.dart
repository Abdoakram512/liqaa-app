import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dio/dio.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../../authentication/data/models/specialist_application.dart';
import '../../../authentication/data/models/user_model.dart';

abstract class SpecialistCallableClient {
  Future<Map<String, dynamic>> call(
    String functionName,
    Map<String, dynamic> data,
  );
}

class SpecialistAdminException implements Exception {
  final String message;

  const SpecialistAdminException(this.message);

  @override
  String toString() => message;
}

class DioSpecialistCallableClient implements SpecialistCallableClient {
  final Dio _dio;
  final FirebaseAuth? _auth;
  final String projectId;
  final String region;

  const DioSpecialistCallableClient({
    required Dio dio,
    FirebaseAuth? auth,
    this.projectId = 'liqaa-app-49f38',
    this.region = 'us-central1',
  }) : _dio = dio,
       _auth = auth;

  @override
  Future<Map<String, dynamic>> call(
    String functionName,
    Map<String, dynamic> data,
  ) async {
    final user = _auth?.currentUser;
    final idToken = user != null ? await user.getIdToken() : null;
    if (idToken == null || idToken.isEmpty) {
      throw const SpecialistAdminException(
        'انتهت جلسة التحقق أو لا تتوفر صلاحية اتصال حية بالخادم.',
      );
    }

    final url = 'https://$region-$projectId.cloudfunctions.net/$functionName';
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        url,
        data: <String, dynamic>{'data': data},
        options: Options(
          headers: <String, String>{
            'Content-Type': 'application/json',
            'Authorization': 'Bearer $idToken',
          },
        ),
      );
      final body = response.data ?? const <String, dynamic>{};
      final rawResult = body['result'];
      if (rawResult is Map<String, dynamic>) {
        return rawResult;
      }
      if (rawResult is Map) {
        return rawResult.cast<String, dynamic>();
      }
      return const <String, dynamic>{};
    } on DioException catch (e) {
      final serverMessage = e.response?.data is Map
          ? ((e.response!.data as Map)['error'] is Map
                ? ((e.response!.data as Map)['error'] as Map)['message']
                      ?.toString()
                : null)
          : null;
      throw SpecialistAdminException(
        serverMessage ??
            'هذه العملية تتطلب تفعيل Cloud Functions (خطة Blaze). في الخطة المجانية الحالية، يسجّل الأخصائي حسابه من شاشة التسجيل ثم تعتمده هنا بضغطة واحدة.',
      );
    }
  }
}

class SpecialistAdminRepository {
  final FirebaseFirestore? _firestore;
  final SpecialistCallableClient _callableClient;
  final FirebaseAuth? _auth;

  const SpecialistAdminRepository({
    required FirebaseFirestore? firestore,
    required SpecialistCallableClient callableClient,
    FirebaseAuth? auth,
  }) : _firestore = firestore,
       _callableClient = callableClient,
       _auth = auth;

  FirebaseFirestore _requireFirestore() {
    final db = _firestore;
    if (db == null) {
      throw const SpecialistAdminException('خدمة Firestore غير مهيأة حاليًا.');
    }
    return db;
  }

  Future<SpecialistApplication?> getOwnApplication(String uid) async {
    final db = _firestore;
    if (db == null || uid.trim().isEmpty) return null;
    final doc = await db
        .collection('specialist_applications')
        .doc(uid)
        .get(const GetOptions(source: Source.serverAndCache));
    final data = doc.data();
    if (!doc.exists || data == null) return null;
    return SpecialistApplication.fromJson(data, documentId: doc.id);
  }

  Future<SpecialistApplication> saveApplicationDraft(
    SpecialistApplication application,
  ) => _writeOwnApplication(application, submitNow: false);

  Future<SpecialistApplication> submitOrResubmitApplication(
    SpecialistApplication application,
  ) => _writeOwnApplication(application, submitNow: true);

  Future<SpecialistApplication> _writeOwnApplication(
    SpecialistApplication application, {
    required bool submitNow,
  }) async {
    final db = _requireFirestore();
    final ref = db.collection('specialist_applications').doc(application.uid);
    final existing = await ref.get(const GetOptions(source: Source.server));
    if (!existing.exists) {
      await ref.set(application.toApplicantCreateMap(submitNow: submitNow));
    } else {
      await ref.update(application.toApplicantUpdateMap(submitNow: submitNow));
    }
    final refreshed = await ref.get(const GetOptions(source: Source.server));
    final refreshedData = refreshed.data();
    if (refreshedData != null) {
      return SpecialistApplication.fromJson(
        refreshedData,
        documentId: refreshed.id,
      );
    }
    return application.copyWith(
      status: submitNow
          ? SpecialistApplicationStatus.pending
          : SpecialistApplicationStatus.incomplete,
      clearRejectionReason: true,
      submittedAt: submitNow ? DateTime.now() : null,
      updatedAt: DateTime.now(),
    );
  }

  Future<List<SpecialistApplication>> listApplications() async {
    final db = _requireFirestore();
    final snapshot = await db
        .collection('specialist_applications')
        .orderBy('updated_at', descending: true)
        .get(const GetOptions(source: Source.server));
    return snapshot.docs
        .map(
          (doc) =>
              SpecialistApplication.fromJson(doc.data(), documentId: doc.id),
        )
        .toList();
  }

  Future<Map<String, dynamic>> reviewApplication({
    required String targetUid,
    required String decision,
    String? reason,
  }) async {
    final uid = targetUid.trim();
    final normalizedDecision = decision.trim().toLowerCase();
    final trimmedReason = reason?.trim() ?? '';

    if (uid.isEmpty) {
      throw const SpecialistAdminException('معرّف الأخصائي غير صالح.');
    }
    if (normalizedDecision != 'approve' && normalizedDecision != 'reject') {
      throw const SpecialistAdminException('قرار المراجعة غير صالح.');
    }
    if (normalizedDecision == 'reject' && trimmedReason.length < 3) {
      throw const SpecialistAdminException(
        'يرجى كتابة سبب الرفض أو التعديل (3 أحرف على الأقل).',
      );
    }

    final db = _firestore;
    if (db != null) {
      final reviewerUid = _auth?.currentUser?.uid;
      if (reviewerUid == null || reviewerUid.isEmpty) {
        throw const SpecialistAdminException(
          'انتهت جلسة الإدارة. يرجى تسجيل الدخول مجددًا بحساب الأدمن.',
        );
      }
      final status = normalizedDecision == 'approve' ? 'approved' : 'rejected';
      try {
        await db
            .collection('specialist_applications')
            .doc(uid)
            .update(<String, dynamic>{
              'status': status,
              'rejection_reason': normalizedDecision == 'reject'
                  ? trimmedReason
                  : null,
              'reviewed_by': reviewerUid,
              'reviewed_at': FieldValue.serverTimestamp(),
              'updated_at': FieldValue.serverTimestamp(),
            });
        return <String, dynamic>{
          'ok': true,
          'targetUid': uid,
          'status': status,
        };
      } on FirebaseException catch (e) {
        throw SpecialistAdminException(switch (e.code) {
          'permission-denied' =>
            'لا تملك صلاحية الإدارة لتنفيذ هذا الإجراء على الخادم.',
          'not-found' => 'طلب الأخصائي غير موجود في قاعدة البيانات.',
          'unavailable' =>
            'تعذر الاتصال بالخادم. تحقق من الإنترنت وحاول مجددًا.',
          _ => 'تعذر حفظ قرار المراجعة: ${e.message ?? e.code}',
        });
      }
    }

    return _callableClient
        .call('reviewSpecialistApplication', <String, dynamic>{
          'targetUid': uid,
          'decision': normalizedDecision,
          if (trimmedReason.isNotEmpty) 'reason': trimmedReason,
        });
  }

  Future<Map<String, dynamic>> createOrInviteSpecialist({
    required String name,
    required String email,
    String? organization,
    String? specialty,
  }) {
    return _callableClient.call('createOrInviteSpecialist', <String, dynamic>{
      'name': name.trim(),
      'email': email.trim(),
      if (organization != null && organization.trim().isNotEmpty)
        'organization': organization.trim(),
      if (specialty != null && specialty.trim().isNotEmpty)
        'specialty': specialty.trim(),
    });
  }
}
