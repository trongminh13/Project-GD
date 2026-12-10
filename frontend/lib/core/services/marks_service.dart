import 'package:flutter/foundation.dart';
import 'package:ashadeep/core/config/feature_flags.dart';
import 'package:ashadeep/core/network/api_client.dart';
import 'package:ashadeep/core/network/api_timeout_policy.dart';
import 'package:ashadeep/core/models/markbook.dart';
import 'package:ashadeep/utils/constants.dart';

class MarksService {
  static final MarksService _instance = MarksService._internal();
  factory MarksService({ApiClient? apiClient}) {
    if (apiClient != null) {
      _instance._apiClient = apiClient;
    }
    return _instance;
  }
  MarksService._internal() : _apiClient = ApiClient.instance;

  @visibleForTesting
  MarksService.forTesting({ApiClient? apiClient})
      : _apiClient = apiClient ?? ApiClient.instance;

  ApiClient _apiClient;
  static final Map<String, Map<String, dynamic>> _demoGradebooks = {};
  static final Map<String, Map<String, num>> _demoAssessmentMarks = {};

  bool get isDemoActive =>
      ApiConstants.isDemoMode || FeatureFlags.useDemoFallback;

  static void resetDemoCache() {
    _demoGradebooks.clear();
    _demoAssessmentMarks.clear();
  }

  /// Fetches published marks for a specific student id
  Future<List<Map<String, dynamic>>> getStudentMarks(String studentId) async {
    try {
      final res = await _apiClient.get(
        '/marks/$studentId',
        policy: ApiTimeoutPolicy.fastRead,
      );
      if (res is List) {
        return List<Map<String, dynamic>>.from(res);
      }
    } catch (_) {}
    return [];
  }

  /// Fetches the full Vietnamese học bạ for a student.
  /// [academicYearId] is optional; if null, the backend uses the current year.
  Future<StudentMarkbook?> getStudentMarkbook(
    String studentId, {
    String? academicYearId,
  }) async {
    final queryParams = <String, dynamic>{};
    if (academicYearId != null) {
      queryParams['academicYearId'] = academicYearId;
    }

    try {
      final res = await _apiClient.get(
        '/marks/student/$studentId/markbook',
        queryParams: queryParams.isNotEmpty ? queryParams : null,
        policy: ApiTimeoutPolicy.fastRead,
      );
      if (res is Map<String, dynamic>) {
        return StudentMarkbook.fromJson(res);
      }
    } catch (_) {}
    return null;
  }

  /// Nạp sổ điểm lớp học theo môn học và học kỳ.
  /// - Trong Demo Mode: trả về cache nếu đã từng lưu, ngược lại trả `null` để UI nạp dữ liệu mẫu.
  /// - Trong môi trường thật: gọi `GET /marks/gradebook` (1 query duy nhất trên server).
  Future<List<Map<String, dynamic>>?> fetchClassGradebook({
    required String className,
    required String subject,
    required int semester,
  }) async {
    final cached = getCachedGradebook(
      className: className,
      subject: subject,
      semester: semester,
    );
    if (isDemoActive) {
      final rows = cached?['rows'];
      if (rows is List) {
        return rows
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
      }
      return null;
    }

    try {
      final res = await _apiClient.get(
        '/marks/gradebook',
        queryParams: {
          'className': className,
          'subject': subject,
          'semester': semester,
        },
        policy: ApiTimeoutPolicy.fastRead,
      );
      if (res is List) {
        return res
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
      }
    } catch (_) {}
    return null;
  }

  /// Teachers bulk submit marks for an assessment (hỗ trợ điểm thập phân & Demo Mode)
  Future<bool> uploadClassMarks(
    String className,
    String assessmentId,
    Map<String, num> studentMarks, {
    String? subject,
    num? maxMarks,
  }) async {
    if (isDemoActive) {
      _demoAssessmentMarks['$className-$assessmentId'] = Map<String, num>.from(
        studentMarks,
      );
      return true;
    }

    final List<Map<String, dynamic>> payload = [];
    studentMarks.forEach((studentId, marks) {
      final parsedId = int.tryParse(studentId.trim());
      payload.add({
        'studentId': parsedId ?? studentId,
        'marksObtained': marks.toDouble(),
      });
    });

    try {
      await _apiClient.post(
        '/marks/bulk',
        body: {
          'className': className,
          'assessmentId': assessmentId,
          'subject': subject,
          'maxMarks': maxMarks?.toDouble(),
          'records': payload,
        },
        policy: ApiTimeoutPolicy.mutation,
      );
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Lưu bảng điểm lớp học theo đúng contract `BulkMarksRequest` của Backend
  /// (`examType`: `THUONG_XUYEN` + `txIndex` 1..4, `GIUA_KY`, `CUOI_KY`).
  Future<bool> saveGradebook({
    required String className,
    required String subject,
    required int semester,
    required List<Map<String, dynamic>> rows,
    Set<String>? dirtyColumns,
  }) async {
    final key = '$className-$subject-$semester';
    _demoGradebooks[key] = {
      'className': className,
      'subject': subject,
      'semester': semester,
      'rows': rows,
      'updatedAt': DateTime.now().toIso8601String(),
    };

    if (isDemoActive) {
      return true;
    }

    const columnSpecs = <Map<String, dynamic>>[
      {'field': 'tx1', 'examType': 'THUONG_XUYEN', 'txIndex': 1, 'txPos': 0},
      {'field': 'tx2', 'examType': 'THUONG_XUYEN', 'txIndex': 2, 'txPos': 1},
      {'field': 'tx3', 'examType': 'THUONG_XUYEN', 'txIndex': 3, 'txPos': 2},
      {'field': 'tx4', 'examType': 'THUONG_XUYEN', 'txIndex': 4, 'txPos': 3},
      {'field': 'gk', 'examType': 'GIUA_KY', 'txIndex': null, 'txPos': null},
      {'field': 'ck', 'examType': 'CUOI_KY', 'txIndex': null, 'txPos': null},
    ];

    try {
      for (final spec in columnSpecs) {
        final field = spec['field'] as String;
        if (dirtyColumns != null &&
            dirtyColumns.isNotEmpty &&
            !dirtyColumns.contains(field)) {
          continue;
        }

        final txPos = spec['txPos'] as int?;
        bool hasAnyNonNull = false;
        final List<Map<String, dynamic>> records = [];

        for (final r in rows) {
          final parsedStudentId = int.tryParse(
            r['studentId']?.toString() ?? '',
          );
          if (parsedStudentId == null) continue;

          double? score;
          if (txPos != null) {
            final txList = r['txScores'] as List<dynamic>?;
            if (txList != null &&
                txList.length > txPos &&
                txList[txPos] is num) {
              score = (txList[txPos] as num).toDouble();
            }
          } else if (field == 'gk') {
            score = (r['gkScore'] as num?)?.toDouble();
          } else if (field == 'ck') {
            score = (r['ckScore'] as num?)?.toDouble();
          }

          if (score != null) {
            hasAnyNonNull = true;
          }

          final note = (r['note'] ?? '').toString().trim();
          records.add({
            'studentId': parsedStudentId,
            'marksObtained': score,
            if (note.isNotEmpty) 'remarks': note,
          });
        }

        // Nếu không truyền dirtyColumns, bỏ qua những cột trống hoàn toàn để tránh call thừa
        if (dirtyColumns == null && !hasAnyNonNull) {
          continue;
        }
        if (records.isEmpty) {
          continue;
        }

        await _apiClient.post(
          '/marks/bulk',
          body: {
            'className': className,
            'subject': subject,
            'semester': semester,
            'examType': spec['examType'],
            if (spec['txIndex'] != null) 'txIndex': spec['txIndex'],
            'maxMarks': 10.0,
            'records': records,
          },
          policy: ApiTimeoutPolicy.mutation,
        );
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Lấy dữ liệu bảng điểm lớp học trong cache
  Map<String, dynamic>? getCachedGradebook({
    required String className,
    required String subject,
    required int semester,
  }) {
    final key = '$className-$subject-$semester';
    return _demoGradebooks[key];
  }
}
