import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:equatable/equatable.dart';

import 'user_model.dart';

DateTime _parseAppDate(dynamic value, {DateTime? fallback}) {
  if (value is Timestamp) return value.toDate();
  if (value is DateTime) return value;
  if (value is String) {
    final parsed = DateTime.tryParse(value);
    if (parsed != null) return parsed;
  }
  return fallback ?? DateTime.now();
}

DateTime? _parseOptionalAppDate(dynamic value) {
  if (value == null) return null;
  if (value is Timestamp) return value.toDate();
  if (value is DateTime) return value;
  if (value is String) return DateTime.tryParse(value);
  return null;
}

class SpecialistApplication extends Equatable {
  final String uid;
  final String name;
  final String email;
  final String? organization;
  final String? specialty;
  final String? phone;
  final String? licenseNumber;
  final String? notes;
  final SpecialistApplicationStatus status;
  final String? rejectionReason;
  final DateTime? submittedAt;
  final DateTime? reviewedAt;
  final String? reviewedBy;
  final DateTime createdAt;
  final DateTime updatedAt;

  const SpecialistApplication({
    required this.uid,
    required this.name,
    required this.email,
    this.organization,
    this.specialty,
    this.phone,
    this.licenseNumber,
    this.notes,
    this.status = SpecialistApplicationStatus.incomplete,
    this.rejectionReason,
    this.submittedAt,
    this.reviewedAt,
    this.reviewedBy,
    required this.createdAt,
    required this.updatedAt,
  });

  bool get hasRequiredProfileFields =>
      name.trim().isNotEmpty &&
      (organization ?? '').trim().isNotEmpty &&
      (specialty ?? '').trim().isNotEmpty;

  SpecialistApplication copyWith({
    String? name,
    String? email,
    String? organization,
    String? specialty,
    String? phone,
    String? licenseNumber,
    String? notes,
    SpecialistApplicationStatus? status,
    String? rejectionReason,
    bool clearRejectionReason = false,
    DateTime? submittedAt,
    DateTime? reviewedAt,
    String? reviewedBy,
    DateTime? updatedAt,
  }) {
    return SpecialistApplication(
      uid: uid,
      name: name ?? this.name,
      email: email ?? this.email,
      organization: organization ?? this.organization,
      specialty: specialty ?? this.specialty,
      phone: phone ?? this.phone,
      licenseNumber: licenseNumber ?? this.licenseNumber,
      notes: notes ?? this.notes,
      status: status ?? this.status,
      rejectionReason: clearRejectionReason
          ? null
          : (rejectionReason ?? this.rejectionReason),
      submittedAt: submittedAt ?? this.submittedAt,
      reviewedAt: reviewedAt ?? this.reviewedAt,
      reviewedBy: reviewedBy ?? this.reviewedBy,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  /// Applicant-safe Firestore payload on initial creation (`status` limited to
  /// `incomplete` or `pending`, zero review-authority fields populated).
  Map<String, dynamic> toApplicantCreateMap({required bool submitNow}) => {
    'uid': uid,
    'name': name.trim(),
    'email': email.trim(),
    'organization': organization?.trim().isEmpty == true
        ? null
        : organization?.trim(),
    'specialty': specialty?.trim().isEmpty == true ? null : specialty?.trim(),
    'phone': phone?.trim().isEmpty == true ? null : phone?.trim(),
    'license_number': licenseNumber?.trim().isEmpty == true
        ? null
        : licenseNumber?.trim(),
    'notes': notes?.trim().isEmpty == true ? null : notes?.trim(),
    'status': submitNow
        ? SpecialistApplicationStatus.pending.name
        : SpecialistApplicationStatus.incomplete.name,
    'rejection_reason': null,
    'submitted_at': submitNow ? FieldValue.serverTimestamp() : null,
    'reviewed_at': null,
    'reviewed_by': null,
    'created_at': FieldValue.serverTimestamp(),
    'updated_at': FieldValue.serverTimestamp(),
  };

  /// Applicant-safe Firestore update/resubmission payload (preserves immutable
  /// `created_at` and resets review metadata to null when resubmitting).
  Map<String, dynamic> toApplicantUpdateMap({required bool submitNow}) => {
    'name': name.trim(),
    'email': email.trim(),
    'organization': organization?.trim().isEmpty == true
        ? null
        : organization?.trim(),
    'specialty': specialty?.trim().isEmpty == true ? null : specialty?.trim(),
    'phone': phone?.trim().isEmpty == true ? null : phone?.trim(),
    'license_number': licenseNumber?.trim().isEmpty == true
        ? null
        : licenseNumber?.trim(),
    'notes': notes?.trim().isEmpty == true ? null : notes?.trim(),
    'status': submitNow
        ? SpecialistApplicationStatus.pending.name
        : SpecialistApplicationStatus.incomplete.name,
    'rejection_reason': null,
    'submitted_at': submitNow ? FieldValue.serverTimestamp() : null,
    'reviewed_at': null,
    'reviewed_by': null,
    'updated_at': FieldValue.serverTimestamp(),
  };

  factory SpecialistApplication.fromJson(
    Map<String, dynamic> json, {
    String? documentId,
  }) {
    final statusName =
        json['status'] as String? ??
        SpecialistApplicationStatus.incomplete.name;
    final parsedStatus = SpecialistApplicationStatus.values.firstWhere(
      (s) => s.name == statusName,
      orElse: () => SpecialistApplicationStatus.incomplete,
    );
    final created = _parseAppDate(json['created_at']);
    final updated = _parseAppDate(json['updated_at'], fallback: created);

    return SpecialistApplication(
      uid: (json['uid'] as String?)?.isNotEmpty == true
          ? json['uid'] as String
          : (documentId ?? ''),
      name: json['name'] as String? ?? '',
      email: json['email'] as String? ?? '',
      organization: json['organization'] as String?,
      specialty: json['specialty'] as String?,
      phone: json['phone'] as String?,
      licenseNumber: json['license_number'] as String?,
      notes: json['notes'] as String?,
      status: parsedStatus,
      rejectionReason: json['rejection_reason'] as String?,
      submittedAt: _parseOptionalAppDate(json['submitted_at']),
      reviewedAt: _parseOptionalAppDate(json['reviewed_at']),
      reviewedBy: json['reviewed_by'] as String?,
      createdAt: created,
      updatedAt: updated,
    );
  }

  @override
  List<Object?> get props => [
    uid,
    name,
    email,
    organization,
    specialty,
    phone,
    licenseNumber,
    notes,
    status,
    rejectionReason,
    submittedAt,
    reviewedAt,
    reviewedBy,
    createdAt,
    updatedAt,
  ];
}
