import 'dart:math';

import 'tree_record.dart';

/// The stages a manual verification moves through, in order.
enum VerificationStep { status, measurements, evidence, review }

/// Which analysis route the officer chose.
///
enum AnalysisMode { manual, automatic }

extension AnalysisModeX on AnalysisMode {
  String get label => switch (this) {
    AnalysisMode.manual => 'Manual Analysis',
    AnalysisMode.automatic => 'Automatic Analysis',
  };

  String get blurb => switch (this) {
    AnalysisMode.manual => 'Record what you observe at the plant yourself',
    AnalysisMode.automatic =>
      'Not available yet — no analysis service connected',
  };

  bool get isAvailable => this == AnalysisMode.manual;
}

/// Everything the wizard has collected so far.
///
class VerificationDraft {
  VerificationDraft({
    this.status,
    this.dbhCm,
    this.crownDimensionCm,
    this.notes = '',
    this.photoPaths = const [],
    String? submissionId,
  }) : submissionId = submissionId ?? newSubmissionId();

  VerificationDraft._withId({
    required this.submissionId,
    this.status,
    this.dbhCm,
    this.crownDimensionCm,
    this.notes = '',
    this.photoPaths = const [],
  });

  final String submissionId;
  final PlantStatus? status;
  final double? dbhCm;
  final double? crownDimensionCm;
  final String notes;
  final List<String> photoPaths;

  /// Stable across retries and app restarts for this draft.
  static String newSubmissionId() {
    final random = Random.secure();
    final bytes = List<int>.generate(16, (_) => random.nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;
    final hex = bytes
        .map((value) => value.toRadixString(16).padLeft(2, '0'))
        .join();
    return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
  }

  Map<String, dynamic> toJson() => {
    'submission_id': submissionId,
    'status': status?.name,
    'dbh_cm': dbhCm,
    'crown_dimension_cm': crownDimensionCm,
    'notes': notes,
    'photo_paths': photoPaths,
  };

  factory VerificationDraft.fromJson(Map<String, dynamic> json) {
    final statusName = json['status'] as String?;
    final status = statusName == null
        ? null
        : PlantStatus.values
              .where((value) => value.name == statusName)
              .firstOrNull;
    final id = json['submission_id'] as String?;
    return VerificationDraft._withId(
      submissionId: id == null || id.isEmpty ? newSubmissionId() : id,
      status: status,
      dbhCm: (json['dbh_cm'] as num?)?.toDouble(),
      crownDimensionCm: (json['crown_dimension_cm'] as num?)?.toDouble(),
      notes: json['notes'] as String? ?? '',
      photoPaths: (json['photo_paths'] as List<dynamic>? ?? const [])
          .whereType<String>()
          .toList(growable: false),
    );
  }

  bool get hasStatus => status != null;

  /// A missing plant is submitted without measurements or photos, so the
  /// wizard must not demand them.
  bool get needsMeasurements => status?.requiresMeasurements ?? true;

  bool get needsEvidence => status?.requiresEvidence ?? true;

  /// Merges changes into the draft.
  ///
  VerificationDraft copyWith({
    PlantStatus? status,
    double? dbhCm,
    double? crownDimensionCm,
    String? notes,
    List<String>? photoPaths,
    String? submissionId,
    bool clearMeasurements = false,
    bool clearPhotos = false,
  }) => VerificationDraft(
    submissionId: submissionId ?? this.submissionId,
    status: status ?? this.status,
    dbhCm: clearMeasurements ? null : dbhCm ?? this.dbhCm,
    crownDimensionCm: clearMeasurements
        ? null
        : crownDimensionCm ?? this.crownDimensionCm,
    notes: notes ?? this.notes,
    photoPaths: clearPhotos ? const [] : photoPaths ?? this.photoPaths,
  );

  TreeRecord toRecord({
    required String treeId,
    required String treeCode,
    required String species,
    required double latitude,
    required double longitude,
    String? verifiedByStaffId,
    double? distanceFromTreeMeters,
    DateTime? verifiedAt,
  }) => TreeRecord(
    treeId: treeId,
    treeCode: treeCode,
    species: species,
    latitude: latitude,
    longitude: longitude,
    plantStatus: status!,
    verificationStatus: VerificationStatus.pending,
    measurementSource: MeasurementSource.manual,
    dbhCm: status!.requiresMeasurements ? dbhCm : null,
    crownDimensionCm: status!.requiresMeasurements ? crownDimensionCm : null,
    notes: notes.trim().isEmpty ? null : notes.trim(),
    photoEvidence: status!.requiresEvidence
        ? List.unmodifiable(photoPaths)
        : const [],
    verifiedByStaffId: verifiedByStaffId,
    verifiedAt: verifiedAt ?? DateTime.now(),
    distanceFromTreeMeters: distanceFromTreeMeters,
  );
}
