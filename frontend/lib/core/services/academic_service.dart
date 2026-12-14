import 'package:ashadeep/core/config/feature_flags.dart';
import 'package:ashadeep/core/network/api_client.dart';
import 'package:ashadeep/core/network/api_timeout_policy.dart';
import 'package:ashadeep/utils/constants.dart';
import 'package:flutter/foundation.dart';

class AcademicService {
  static final AcademicService _instance = AcademicService._internal();
  factory AcademicService() => _instance;
  AcademicService._internal()
      : _apiClient = ApiClient.instance,
        _forceDemoMode = null;

  @visibleForTesting
  AcademicService.forTesting({ApiClient? apiClient, bool? forceDemoMode})
      : _apiClient = apiClient ?? ApiClient.instance,
        _forceDemoMode = forceDemoMode;

  final ApiClient _apiClient;
  final bool? _forceDemoMode;

  bool get _isDemoMode =>
      _forceDemoMode ?? (ApiConstants.isDemoMode || FeatureFlags.useDemoFallback);

  static final List<Map<String, dynamic>> _demoAcademicYears = [
    {
      'id': 1,
      'name': '2026-2027',
      'startDate': '2026-09-05',
      'endDate': '2027-05-31',
      'isCurrent': true,
      'status': 'ACTIVE',
    },
    {
      'id': 2,
      'name': '2025-2026',
      'startDate': '2025-09-05',
      'endDate': '2026-05-31',
      'isCurrent': false,
      'status': 'ARCHIVED',
    },
  ];

  static final List<Map<String, dynamic>> _demoSubjects = [
    {'id': 1, 'name': 'Toán học', 'code': 'MATH'},
    {'id': 2, 'name': 'Ngữ văn', 'code': 'LIT'},
    {'id': 3, 'name': 'Tiếng Anh', 'code': 'ENG'},
    {'id': 4, 'name': 'Vật lý', 'code': 'PHY'},
  ];

  static final List<Map<String, dynamic>> _demoTeachers = [
    {'id': 1, 'name': 'Cô Nguyễn Thu Hà'},
    {'id': 2, 'name': 'Thầy Trần Minh Tuấn'},
    {'id': 3, 'name': 'Cô Lê Hoàng Mai'},
  ];

  static final List<Map<String, dynamic>> _demoClasses = [
    {'id': 10, 'name': '10A1'},
    {'id': 11, 'name': '10A2'},
    {'id': 12, 'name': '11A1'},
  ];

  static final List<Map<String, dynamic>> _demoAssignments = [
    {
      'id': 101,
      'teacher': {'id': 1, 'name': 'Cô Nguyễn Thu Hà'},
      'schoolClass': {'id': 10, 'name': '10A1'},
      'subject': {'id': 1, 'name': 'Toán học', 'code': 'MATH'},
      'assignmentType': 'SUBJECT_TEACHER',
    },
    {
      'id': 102,
      'teacher': {'id': 2, 'name': 'Thầy Trần Minh Tuấn'},
      'schoolClass': {'id': 11, 'name': '10A2'},
      'subject': {'id': 3, 'name': 'Tiếng Anh', 'code': 'ENG'},
      'assignmentType': 'SUBJECT_TEACHER',
    },
  ];

  static final Map<String, List<Map<String, dynamic>>> _demoGuardiansByStudent = {
    '1': [
      {
        'id': 501,
        'guardianId': 301,
        'fullName': 'Nguyễn Văn An',
        'phone': '0912000101',
        'relationship': 'FATHER',
        'isPrimary': true,
      },
    ],
  };

  int _nextId = 2000;

  // ---------------------------------------------------------------------------
  // Academic Years
  // ---------------------------------------------------------------------------

  Future<List<Map<String, dynamic>>> getAcademicYears() async {
    if (_isDemoMode) {
      return List<Map<String, dynamic>>.from(
        _demoAcademicYears.map((e) => Map<String, dynamic>.from(e)),
      );
    }
    final data = await _apiClient.get(
      '/academic-years',
      policy: ApiTimeoutPolicy.fastRead,
    );
    final list = (data as List<dynamic>? ?? const []);
    return list.map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }

  Future<Map<String, dynamic>> createAcademicYear({
    required String name,
    required String startDate,
    required String endDate,
    bool isCurrent = false,
  }) async {
    if (_isDemoMode) {
      if (isCurrent) {
        for (final ay in _demoAcademicYears) {
          ay['isCurrent'] = false;
        }
      }
      final created = {
        'id': ++_nextId,
        'name': name,
        'startDate': startDate,
        'endDate': endDate,
        'isCurrent': isCurrent,
        'status': 'ACTIVE',
      };
      _demoAcademicYears.insert(0, created);
      return Map<String, dynamic>.from(created);
    }
    final data = await _apiClient.post(
      '/academic-years',
      body: {
        'name': name,
        'startDate': startDate,
        'endDate': endDate,
        'isCurrent': isCurrent,
      },
      policy: ApiTimeoutPolicy.mutation,
    );
    return Map<String, dynamic>.from(data as Map);
  }

  Future<void> setCurrentAcademicYear(int id) async {
    if (_isDemoMode) {
      for (final ay in _demoAcademicYears) {
        ay['isCurrent'] = ay['id'] == id;
      }
      return;
    }
    await _apiClient.put(
      '/academic-years/$id/set-current',
      policy: ApiTimeoutPolicy.mutation,
    );
  }

  // ---------------------------------------------------------------------------
  // Subjects
  // ---------------------------------------------------------------------------

  Future<List<Map<String, dynamic>>> getSubjects() async {
    if (_isDemoMode) {
      return List<Map<String, dynamic>>.from(
        _demoSubjects.map((e) => Map<String, dynamic>.from(e)),
      );
    }
    final data = await _apiClient.get(
      '/subjects',
      policy: ApiTimeoutPolicy.fastRead,
    );
    final list = (data as List<dynamic>? ?? const []);
    return list.map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }

  Future<Map<String, dynamic>> createSubject({
    required String name,
    String? code,
  }) async {
    if (_isDemoMode) {
      final created = {
        'id': ++_nextId,
        'name': name.trim(),
        if (code != null && code.trim().isNotEmpty) 'code': code.trim(),
      };
      _demoSubjects.add(created);
      return Map<String, dynamic>.from(created);
    }
    final data = await _apiClient.post(
      '/subjects',
      body: {
        'name': name.trim(),
        if (code != null && code.trim().isNotEmpty) 'code': code.trim(),
      },
      policy: ApiTimeoutPolicy.mutation,
    );
    return Map<String, dynamic>.from(data as Map);
  }

  Future<Map<String, dynamic>> updateSubject(
    int id, {
    required String name,
    String? code,
  }) async {
    if (_isDemoMode) {
      final idx = _demoSubjects.indexWhere((s) => s['id'] == id);
      if (idx != -1) {
        _demoSubjects[idx] = {
          'id': id,
          'name': name.trim(),
          if (code != null && code.trim().isNotEmpty) 'code': code.trim(),
        };
        return Map<String, dynamic>.from(_demoSubjects[idx]);
      }
      throw Exception('Không tìm thấy môn học.');
    }
    final data = await _apiClient.put(
      '/subjects/$id',
      body: {
        'name': name.trim(),
        if (code != null && code.trim().isNotEmpty) 'code': code.trim(),
      },
      policy: ApiTimeoutPolicy.mutation,
    );
    return Map<String, dynamic>.from(data as Map);
  }

  Future<void> deleteSubject(int id) async {
    if (_isDemoMode) {
      final inUse = _demoAssignments.any(
        (a) => (a['subject'] as Map?)?['id'] == id,
      );
      if (inUse) {
        throw Exception('Không thể xóa môn học đang có phân công giảng dạy.');
      }
      _demoSubjects.removeWhere((s) => s['id'] == id);
      return;
    }
    await _apiClient.delete(
      '/subjects/$id',
      policy: ApiTimeoutPolicy.mutation,
    );
  }

  // ---------------------------------------------------------------------------
  // Teaching Assignments & Dropdown Options
  // ---------------------------------------------------------------------------

  Future<List<Map<String, dynamic>>> getTeachersOptions() async {
    if (_isDemoMode) {
      return List<Map<String, dynamic>>.from(
        _demoTeachers.map((e) => Map<String, dynamic>.from(e)),
      );
    }
    final data = await _apiClient.get(
      '/teachers?page=0&size=200',
      policy: ApiTimeoutPolicy.fastRead,
    );
    final raw = data is Map && data['content'] is List
        ? data['content'] as List
        : (data as List<dynamic>? ?? const []);
    return raw.map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }

  Future<List<Map<String, dynamic>>> getClassesOptions() async {
    if (_isDemoMode) {
      return List<Map<String, dynamic>>.from(
        _demoClasses.map((e) => Map<String, dynamic>.from(e)),
      );
    }
    final data = await _apiClient.get(
      '/classes',
      policy: ApiTimeoutPolicy.fastRead,
    );
    final raw = data is Map && data['content'] is List
        ? data['content'] as List
        : (data as List<dynamic>? ?? const []);
    return raw.map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }

  Future<List<Map<String, dynamic>>> getCurrentTeachingAssignments() async {
    if (_isDemoMode) {
      return List<Map<String, dynamic>>.from(
        _demoAssignments.map((e) => Map<String, dynamic>.from(e)),
      );
    }
    final data = await _apiClient.get(
      '/teaching-assignments',
      policy: ApiTimeoutPolicy.fastRead,
    );
    final list = (data as List<dynamic>? ?? const []);
    return list.map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }

  Future<Map<String, dynamic>> createTeachingAssignment({
    required int teacherId,
    required int classId,
    required int subjectId,
    String? teacherName,
    String? className,
    String? subjectName,
    String assignmentType = 'SUBJECT_TEACHER',
  }) async {
    if (_isDemoMode) {
      final duplicate = _demoAssignments.any((a) {
        final t = (a['teacher'] as Map?)?['id'];
        final c = (a['schoolClass'] as Map?)?['id'];
        final s = (a['subject'] as Map?)?['id'];
        return t == teacherId && c == classId && s == subjectId;
      });
      if (duplicate) {
        throw Exception('Phân công giảng dạy này đã tồn tại.');
      }
      final created = {
        'id': ++_nextId,
        'teacher': {'id': teacherId, 'name': teacherName ?? 'GV #$teacherId'},
        'schoolClass': {'id': classId, 'name': className ?? 'Lớp #$classId'},
        'subject': {'id': subjectId, 'name': subjectName ?? 'Môn #$subjectId'},
        'assignmentType': assignmentType,
      };
      _demoAssignments.insert(0, created);
      return Map<String, dynamic>.from(created);
    }
    final data = await _apiClient.post(
      '/teaching-assignments',
      body: {
        'teacherId': teacherId,
        'classId': classId,
        'subjectId': subjectId,
        'assignmentType': assignmentType,
      },
      policy: ApiTimeoutPolicy.mutation,
    );
    return Map<String, dynamic>.from(data as Map);
  }

  Future<void> deleteTeachingAssignment(int id) async {
    if (_isDemoMode) {
      _demoAssignments.removeWhere((a) => a['id'] == id);
      return;
    }
    await _apiClient.delete(
      '/teaching-assignments/$id',
      policy: ApiTimeoutPolicy.mutation,
    );
  }

  // ---------------------------------------------------------------------------
  // Student <-> Guardian Links
  // ---------------------------------------------------------------------------

  Future<List<Map<String, dynamic>>> getStudentGuardians(String studentId) async {
    if (_isDemoMode) {
      final list = _demoGuardiansByStudent[studentId] ?? const [];
      return list.map((e) => Map<String, dynamic>.from(e)).toList();
    }
    final data = await _apiClient.get(
      '/students/$studentId/guardians',
      policy: ApiTimeoutPolicy.fastRead,
    );
    final list = (data as List<dynamic>? ?? const []);
    return list.map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }

  Future<Map<String, dynamic>> linkGuardianToStudent(
    String studentId, {
    required String guardianPhone,
    String relationship = 'GUARDIAN',
    bool isPrimary = false,
  }) async {
    if (_isDemoMode) {
      final list = _demoGuardiansByStudent.putIfAbsent(studentId, () => []);
      if (list.any((g) => g['phone'] == guardianPhone.trim())) {
        throw Exception('Phụ huynh này đã được liên kết với học sinh.');
      }
      final created = {
        'id': ++_nextId,
        'guardianId': ++_nextId,
        'fullName': 'Phụ huynh (${guardianPhone.trim()})',
        'phone': guardianPhone.trim(),
        'relationship': relationship,
        'isPrimary': isPrimary,
      };
      list.add(created);
      return Map<String, dynamic>.from(created);
    }
    final data = await _apiClient.post(
      '/students/$studentId/guardians',
      body: {
        'guardianPhone': guardianPhone.trim(),
        'relationship': relationship,
        'isPrimary': isPrimary,
      },
      policy: ApiTimeoutPolicy.mutation,
    );
    return Map<String, dynamic>.from(data as Map);
  }

  Future<void> unlinkGuardianFromStudent(String studentId, int guardianId) async {
    if (_isDemoMode) {
      _demoGuardiansByStudent[studentId]
          ?.removeWhere((g) => g['guardianId'] == guardianId);
      return;
    }
    await _apiClient.delete(
      '/students/$studentId/guardians/$guardianId',
      policy: ApiTimeoutPolicy.mutation,
    );
  }
}
