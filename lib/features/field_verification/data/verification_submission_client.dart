import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../../core/config/api_config.dart';
import '../../auth/data/auth_client.dart';
import '../domain/verification_draft.dart';

class VerificationSubmissionClient {
  VerificationSubmissionClient({
    http.Client? httpClient,
    Future<String?> Function()? tokenReader,
    String? endpoint,
  }) : _httpClient = httpClient ?? http.Client(),
       _tokenReader = tokenReader ?? AuthSession.token,
       _endpoint = endpoint ?? '${ApiConfig.baseUrl}/submissions';

  final http.Client _httpClient;
  final Future<String?> Function() _tokenReader;
  final String _endpoint;

  Future<VerificationSubmissionResult> submit({
    required String clientSubmissionId,
    required String treeId,
    required int eventId,
    required VerificationDraft draft,
    required double latitude,
    required double longitude,
    required double distanceFromTreeMeters,
    required double gpsAccuracyMeters,
    DateTime? capturedAt,
  }) async {
    final token = await _tokenReader();
    if (token == null || token.isEmpty) {
      throw const VerificationSubmissionException(
        'unauthorized',
        'Your session has expired. Sign in again to submit this verification.',
      );
    }

    final request = http.MultipartRequest('POST', Uri.parse(_endpoint));
    request.headers['Authorization'] = 'Bearer $token';
    request.fields.addAll({
      'client_submission_id': clientSubmissionId,
      'tree_id': _numericTreeId(treeId),
      'event_id': '$eventId',
      'plant_status': draft.status!.name,
      if (draft.dbhCm != null) 'dbh_cm': '${draft.dbhCm}',
      if (draft.crownDimensionCm != null)
        'crown_dimension_cm': '${draft.crownDimensionCm}',
      'notes': draft.notes.trim(),
      'latitude': '$latitude',
      'longitude': '$longitude',
      'distance_from_tree_meters': '$distanceFromTreeMeters',
      'gps_accuracy_meters': '$gpsAccuracyMeters',
      'captured_at': (capturedAt ?? DateTime.now()).toUtc().toIso8601String(),
    });
    for (final path in draft.photoPaths) {
      request.files.add(await http.MultipartFile.fromPath('photos', path));
    }

    final response = await _httpClient
        .send(request)
        .timeout(const Duration(seconds: 30));
    final bodyText = await response.stream.bytesToString();
    Map<String, dynamic> body = const {};
    if (bodyText.isNotEmpty) {
      try {
        body = jsonDecode(bodyText) as Map<String, dynamic>;
      } on Object {
        body = const {};
      }
    }
    if (response.statusCode != 200 && response.statusCode != 201) {
      throw VerificationSubmissionException(
        body['error'] as String? ?? 'submission_failed',
        body['message'] as String? ?? 'Could not submit this verification.',
      );
    }
    final submissionId = body['submission_id'];
    if (submissionId == null) {
      throw const VerificationSubmissionException(
        'invalid_response',
        'The server returned an invalid submission response.',
      );
    }
    return VerificationSubmissionResult(
      submissionId: submissionId.toString(),
      status: body['status'] as String? ?? 'pending',
      idempotent: body['idempotent'] == true,
    );
  }

  static String _numericTreeId(String value) {
    final trimmed = value.startsWith('api-') ? value.substring(4) : value;
    final numeric = int.tryParse(trimmed);
    if (numeric == null || numeric < 1) {
      throw const VerificationSubmissionException(
        'tree_id_required',
        'This tree is not linked to a numeric server tree ID yet.',
      );
    }
    return '$numeric';
  }
}

class VerificationSubmissionResult {
  const VerificationSubmissionResult({
    required this.submissionId,
    required this.status,
    required this.idempotent,
  });

  final String submissionId;
  final String status;
  final bool idempotent;
}

class VerificationSubmissionException implements Exception {
  const VerificationSubmissionException(this.code, this.message);

  final String code;
  final String message;

  @override
  String toString() => message;
}
