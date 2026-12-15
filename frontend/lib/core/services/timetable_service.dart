import 'package:ashadeep/core/config/feature_flags.dart';
import 'package:ashadeep/core/network/api_client.dart';
import 'package:ashadeep/core/network/api_timeout_policy.dart';
import 'package:ashadeep/utils/constants.dart';
import 'package:flutter/foundation.dart';

class TimetableService {
  static final TimetableService _instance = TimetableService._internal();
  factory TimetableService() => _instance;
  TimetableService._internal()
      : _apiClient = ApiClient.instance,
        _forceDemoMode = null;

  @visibleForTesting
  TimetableService.forTesting({ApiClient? apiClient, bool? forceDemoMode})
      : _apiClient = apiClient ?? ApiClient.instance,
        _forceDemoMode = forceDemoMode;

  final ApiClient _apiClient;
  final bool? _forceDemoMode;

  bool get _isDemoMode =>
      _forceDemoMode ?? (ApiConstants.isDemoMode || FeatureFlags.useDemoFallback);

  static final Map<String, List<Map<String, dynamic>>> _demoClassTimetables = {
    '10': [
      {
        'id': 1,
        'classId': 10,
        'className': '10A1',
        'dayOfWeek': 'MONDAY',
        'periodNumber': 1,
        'subjectName': 'Toán học',
        'teacherName': 'Cô Nguyễn Thu Hà',
        'room': 'P201',
      },
      {
        'id': 2,
        'classId': 10,
        'className': '10A1',
        'dayOfWeek': 'MONDAY',
        'periodNumber': 2,
        'subjectName': 'Ngữ văn',
        'teacherName': 'Cô Lê Hoàng Mai',
        'room': 'P201',
      },
      {
        'id': 3,
        'classId': 10,
        'className': '10A1',
        'dayOfWeek': 'TUESDAY',
        'periodNumber': 1,
        'subjectName': 'Tiếng Anh',
        'teacherName': 'Thầy Trần Minh Tuấn',
        'room': 'P201',
      },
    ],
  };

  Future<List<Map<String, dynamic>>> getClassTimetable(String classId) async {
    if (_isDemoMode) {
      final list = _demoClassTimetables[classId] ??
          _demoClassTimetables['10'] ??
          const [];
      return list.map((e) => Map<String, dynamic>.from(e)).toList();
    }
    final data = await _apiClient.get(
      '/timetable/class/$classId',
      policy: ApiTimeoutPolicy.fastRead,
    );
    final list = (data as List<dynamic>? ?? const []);
    return list.map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }

  Future<List<Map<String, dynamic>>> getStudentTimetable(
    String studentId,
  ) async {
    if (_isDemoMode) {
      final list = _demoClassTimetables['10'] ?? const [];
      return list.map((e) => Map<String, dynamic>.from(e)).toList();
    }
    final data = await _apiClient.get(
      '/timetable/student/$studentId',
      policy: ApiTimeoutPolicy.fastRead,
    );
    final list = (data as List<dynamic>? ?? const []);
    return list.map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }

  Future<List<Map<String, dynamic>>> saveClassDayTimetable({
    required String classId,
    required String dayOfWeek,
    required List<Map<String, dynamic>> slots,
  }) async {
    final normalizedDay = dayOfWeek.trim().toUpperCase();
    if (_isDemoMode) {
      final current = List<Map<String, dynamic>>.from(
        _demoClassTimetables[classId] ?? const [],
      );
      current.removeWhere(
        (s) => s['dayOfWeek']?.toString().toUpperCase() == normalizedDay,
      );
      for (final slot in slots) {
        final subjectName = slot['subjectName']?.toString() ?? '';
        if (subjectName.isEmpty ||
            subjectName == 'Free Period' ||
            subjectName == 'Tiết trống') {
          continue;
        }
        current.add({
          'id': DateTime.now().microsecondsSinceEpoch,
          'classId': int.tryParse(classId) ?? classId,
          'dayOfWeek': normalizedDay,
          'periodNumber': slot['periodNumber'],
          'subjectName': subjectName,
          'teacherName': slot['teacherName'],
          'room': slot['room'],
        });
      }
      _demoClassTimetables[classId] = current;
      return current.map((e) => Map<String, dynamic>.from(e)).toList();
    }

    final data = await _apiClient.put(
      '/timetable/class/$classId',
      body: {'dayOfWeek': normalizedDay, 'slots': slots},
      policy: ApiTimeoutPolicy.mutation,
    );
    final list = (data as List<dynamic>? ?? const []);
    return list.map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }
}
