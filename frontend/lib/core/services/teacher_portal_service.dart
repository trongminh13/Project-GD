import 'package:flutter/foundation.dart' show debugPrint;
import 'package:ashadeep/core/config/feature_flags.dart';
import 'package:ashadeep/core/enums/education_level.dart';
import 'package:ashadeep/core/network/api_client.dart';
import 'package:ashadeep/core/network/api_exceptions.dart';
import 'package:ashadeep/core/network/api_timeout_policy.dart';
import 'package:ashadeep/core/models/school_class.dart';
import 'package:ashadeep/core/models/student.dart';
import 'package:ashadeep/utils/constants.dart';

/// Dữ liệu tổng hợp phiên làm việc của giáo viên (API thật hoặc DEMO_MODE).
class TeacherPortalContext {
  final String teacherId;
  final String teacherName;
  final String schoolName;
  final String email;
  final String phone;
  final String address;
  final SchoolClass? assignedClass;
  final List<SchoolClass> teachingClasses;
  final List<String> assignedSubjects;
  final List<Map<String, String>>? todayLessons;
  final int pendingLeaveCount;
  final int? pendingGradeCount;
  final bool isDemo;
  final List<String> failedEndpoints;
  final int totalEndpoints;
  final bool hasUnauthorized;

  static const Map<String, String> endpointFriendlyNames = {
    '/profile': 'hồ sơ cá nhân',
    '/teachers/me': 'thông tin giáo viên',
    '/classes': 'danh sách lớp',
    '/teaching-assignments/me': 'phân công giảng dạy',
    '/leave-requests/pending': 'đơn nghỉ chờ duyệt',
    '/timetable/teacher/me': 'lịch dạy hôm nay',
  };

  static String friendlyNameFor(String endpoint) {
    return endpointFriendlyNames[endpoint] ?? 'dữ liệu hệ thống';
  }

  bool get isTotalFailure =>
      totalEndpoints > 0 && failedEndpoints.length >= totalEndpoints;

  bool get hasPartialError =>
      totalEndpoints > 0 &&
      failedEndpoints.isNotEmpty &&
      failedEndpoints.length < totalEndpoints;

  bool get hasErrors => failedEndpoints.isNotEmpty || hasUnauthorized;

  List<String> get friendlyFailedNames =>
      failedEndpoints.map(friendlyNameFor).toList();

  const TeacherPortalContext({
    required this.teacherId,
    required this.teacherName,
    required this.schoolName,
    this.email = '',
    this.phone = '',
    this.address = '',
    this.assignedClass,
    this.teachingClasses = const [],
    this.assignedSubjects = const [],
    this.todayLessons,
    this.pendingLeaveCount = 0,
    this.pendingGradeCount,
    this.isDemo = false,
    this.failedEndpoints = const [],
    this.totalEndpoints = 0,
    this.hasUnauthorized = false,
  });
}

/// Service điều phối dữ liệu cho phân hệ Giáo viên.
class TeacherPortalService {
  static final TeacherPortalService _instance =
      TeacherPortalService._internal();
  factory TeacherPortalService({ApiClient? apiClient}) {
    if (apiClient != null) {
      _instance._apiClient = apiClient;
    }
    return _instance;
  }
  TeacherPortalService._internal() : _apiClient = ApiClient.instance;

  ApiClient _apiClient;

  bool get isDemoActive =>
      ApiConstants.isDemoMode || FeatureFlags.useDemoFallback;

  static String _weekdayLabel(DateTime now) {
    const names = [
      'Thứ 2',
      'Thứ 3',
      'Thứ 4',
      'Thứ 5',
      'Thứ 6',
      'Thứ 7',
      'Chủ nhật',
    ];
    return names[(now.weekday - 1).clamp(0, 6)];
  }

  /// Ánh xạ DateTime.weekday (1..7) sang định dạng dayOfWeek của Backend (MONDAY..SUNDAY).
  static String weekdayEnumName(DateTime now) {
    const names = [
      'MONDAY',
      'TUESDAY',
      'WEDNESDAY',
      'THURSDAY',
      'FRIDAY',
      'SATURDAY',
      'SUNDAY',
    ];
    return names[(now.weekday - 1).clamp(0, 6)];
  }

  /// Lọc và chuẩn hóa lịch dạy hôm nay từ dữ liệu `/timetable/teacher/me` (không bịa giờ học).
  static List<Map<String, String>> parseTodayLessons(
    List<dynamic> rawSlots,
    DateTime now,
  ) {
    final targetDay = weekdayEnumName(now);
    final matched = <Map<String, dynamic>>[];
    for (final item in rawSlots) {
      if (item is! Map) continue;
      final day = item['dayOfWeek']?.toString().trim().toUpperCase() ?? '';
      if (day != targetDay) continue;
      matched.add(Map<String, dynamic>.from(item));
    }
    matched.sort((a, b) {
      final pa = int.tryParse(a['periodNumber']?.toString() ?? '') ?? 999;
      final pb = int.tryParse(b['periodNumber']?.toString() ?? '') ?? 999;
      return pa.compareTo(pb);
    });
    return matched.map((slot) {
      final periodRaw = slot['periodNumber']?.toString().trim() ?? '';
      final period = periodRaw.isNotEmpty ? periodRaw : '?';
      final subject = slot['subjectName']?.toString().trim() ?? '';
      final className = slot['className']?.toString().trim() ?? '';
      final room = slot['room']?.toString().trim() ?? '';
      return {
        'period': period,
        'subject': subject.isNotEmpty ? subject : 'Tiết học',
        'time': periodRaw.isNotEmpty ? 'Tiết $periodRaw' : 'Chưa rõ tiết',
        'className': className,
        'room': room,
      };
    }).toList();
  }

  void _logSyncError(String endpoint, Object code) {
    debugPrint(
      '[TeacherPortalService] Sync failed: endpoint=$endpoint, code=$code',
    );
  }

  /// Nạp ngữ cảnh giáo viên từ Backend hoặc dữ liệu mẫu khi bật DEMO_MODE.
  Future<TeacherPortalContext> fetchTeacherContext({
    required String teacherId,
    required String teacherName,
    bool forceRefresh = false,
    DateTime Function()? clock,
  }) async {
    final resolvedClock = clock ?? DateTime.now;
    final resolvedId = teacherId.trim();
    final resolvedName = teacherName.trim().isEmpty
        ? 'Giáo viên'
        : teacherName.trim();

    if (isDemoActive) {
      return _buildDemoContext(
        teacherId: resolvedId.isEmpty ? 'GV-DEMO' : resolvedId,
        teacherName: resolvedName == 'Giáo viên'
            ? 'Cô Lê Thu Hà'
            : resolvedName,
      );
    }

    const totalEndpoints = 6;
    final failedEndpoints = <String>[];
    var hasUnauthorized = false;

    void recordFailure(String endpoint, Object error) {
      failedEndpoints.add(endpoint);
      if (error is UnauthorizedException) {
        hasUnauthorized = true;
        _logSyncError(endpoint, error.statusCode);
      } else if (error is ApiException) {
        _logSyncError(endpoint, error.statusCode);
      } else {
        _logSyncError(endpoint, error.runtimeType.toString());
      }
    }

    Map<String, dynamic>? profile;
    Map<String, dynamic>? myTeacher;
    List<SchoolClass> classes = [];
    List<dynamic> assignments = [];
    List<dynamic> pendingLeaves = [];
    List<Map<String, String>>? todayLessons;

    await Future.wait([
      () async {
        const endpoint = '/profile';
        try {
          final res = await _apiClient.get(
            endpoint,
            policy: ApiTimeoutPolicy.fastRead,
            useCache: !forceRefresh,
          );
          if (res is Map<String, dynamic>) profile = res;
        } catch (e) {
          recordFailure(endpoint, e);
        }
      }(),
      () async {
        const endpoint = '/teachers/me';
        try {
          final res = await _apiClient.get(
            endpoint,
            policy: ApiTimeoutPolicy.fastRead,
            useCache: !forceRefresh,
          );
          if (res is Map<String, dynamic>) myTeacher = res;
        } catch (e) {
          recordFailure(endpoint, e);
        }
      }(),
      () async {
        const endpoint = '/classes';
        try {
          final res = await _apiClient.get(
            endpoint,
            policy: ApiTimeoutPolicy.fastRead,
            useCache: !forceRefresh,
          );
          if (res is List) {
            classes = res
                .whereType<Map<String, dynamic>>()
                .map((m) => SchoolClass.fromJson(m))
                .toList();
          }
        } catch (e) {
          recordFailure(endpoint, e);
        }
      }(),
      () async {
        const endpoint = '/teaching-assignments/me';
        try {
          final res = await _apiClient.get(
            endpoint,
            policy: ApiTimeoutPolicy.fastRead,
            useCache: !forceRefresh,
          );
          if (res is List) assignments = res;
        } catch (e) {
          recordFailure(endpoint, e);
        }
      }(),
      () async {
        const endpoint = '/leave-requests/pending';
        try {
          final res = await _apiClient.get(
            endpoint,
            policy: ApiTimeoutPolicy.fastRead,
            useCache: !forceRefresh,
          );
          if (res is List) pendingLeaves = res;
        } catch (e) {
          recordFailure(endpoint, e);
        }
      }(),
      () async {
        const endpoint = '/timetable/teacher/me';
        try {
          final res = await _apiClient.get(
            endpoint,
            policy: ApiTimeoutPolicy.fastRead,
            useCache: !forceRefresh,
          );
          if (res is List) {
            todayLessons = parseTodayLessons(res, resolvedClock());
          }
        } catch (e) {
          recordFailure(endpoint, e);
        }
      }(),
    ]);

    final realTeacherId = myTeacher?['id']?.toString().trim();
    final matchTeacherId = (realTeacherId != null && realTeacherId.isNotEmpty)
        ? realTeacherId
        : resolvedId;

    SchoolClass? assignedClass;
    for (final c in classes) {
      if (c.classTeacherId == matchTeacherId) {
        assignedClass = c;
        break;
      }
    }

    final teachingClassesMap = <String, SchoolClass>{};
    final classSubjectsMap = <String, Set<String>>{};
    final classSubjectTeachersMap = <String, Map<String, String>>{};
    if (assignedClass != null) {
      teachingClassesMap[assignedClass.id] = assignedClass;
      classSubjectsMap.putIfAbsent(
        assignedClass.id,
        () => <String>{...assignedClass!.subjects},
      );
      classSubjectTeachersMap.putIfAbsent(
        assignedClass.id,
        () => <String, String>{...assignedClass!.subjectTeachers},
      );
    }
    final subjectLabels = <String>{};

    for (final item in assignments) {
      if (item is! Map) continue;
      final scRaw = item['schoolClass'];
      final subjRaw = item['subject'];
      SchoolClass? sc;
      if (scRaw is Map<String, dynamic>) {
        final parsedClass = SchoolClass.fromJson(scRaw);
        sc = parsedClass;
        if (parsedClass.id.isNotEmpty) {
          teachingClassesMap[parsedClass.id] = parsedClass;
          classSubjectsMap.putIfAbsent(
            parsedClass.id,
            () => <String>{...parsedClass.subjects},
          );
          classSubjectTeachersMap.putIfAbsent(
            parsedClass.id,
            () => <String, String>{...parsedClass.subjectTeachers},
          );
        }
      }
      final subjName = subjRaw is Map
          ? subjRaw['name']?.toString().trim()
          : null;
      if (subjName != null && subjName.isNotEmpty) {
        final classLabel = sc != null ? ' (${sc.name})' : '';
        subjectLabels.add('$subjName$classLabel');
        if (sc != null && sc.id.isNotEmpty) {
          classSubjectsMap[sc.id]?.add(subjName);
        }
      }
    }

    if (assignedClass == null) {
      for (final sc in teachingClassesMap.values) {
        if (sc.classTeacherId == matchTeacherId) {
          assignedClass = sc;
          break;
        }
      }
    }

    final level = EducationLevelHelper.fromGrade(assignedClass?.grade);
    final teacherNameFromApi = myTeacher?['name']?.toString().trim();
    final profileNameFromApi = profile?['name']?.toString().trim();
    final finalName =
        (teacherNameFromApi != null && teacherNameFromApi.isNotEmpty)
        ? teacherNameFromApi
        : ((profileNameFromApi != null && profileNameFromApi.isNotEmpty)
              ? profileNameFromApi
              : resolvedName);

    // Gắn lại danh sách môn học & giáo viên bộ môn thật vào từng SchoolClass
    for (final entry in teachingClassesMap.entries.toList()) {
      final sc = entry.value;
      final subjects = (classSubjectsMap[sc.id] ?? const <String>{}).toList();
      final subjTeachers = Map<String, String>.from(
        classSubjectTeachersMap[sc.id] ?? const <String, String>{},
      );
      for (final subj in subjects) {
        subjTeachers.putIfAbsent(subj, () => finalName);
      }
      final enriched = SchoolClass(
        id: sc.id,
        grade: sc.grade,
        section: sc.section,
        classTeacherId: sc.classTeacherId,
        classTeacherName: sc.classTeacherName,
        subjects: subjects,
        subjectTeachers: subjTeachers,
        timetable: sc.timetable,
      );
      teachingClassesMap[entry.key] = enriched;
      if (assignedClass != null && assignedClass.id == enriched.id) {
        assignedClass = enriched;
      }
    }

    return TeacherPortalContext(
      teacherId: matchTeacherId,
      teacherName: finalName,
      schoolName:
          profile?['schoolName']?.toString() ??
          EducationLevelHelper.getSchoolName(level),
      email:
          myTeacher?['email']?.toString() ??
          profile?['email']?.toString() ??
          '',
      phone:
          myTeacher?['phone']?.toString() ??
          profile?['phone']?.toString() ??
          '',
      address: profile?['address']?.toString() ?? '',
      assignedClass: assignedClass,
      teachingClasses: teachingClassesMap.values.toList(),
      assignedSubjects: subjectLabels.toList(),
      todayLessons: todayLessons,
      pendingLeaveCount: pendingLeaves.length,
      // Để null trên API thật cho tới khi BE có endpoint /teacher/homework/submissions/pending-count (Phase 2b).
      pendingGradeCount: null,
      isDemo: false,
      failedEndpoints: List.unmodifiable(failedEndpoints),
      totalEndpoints: totalEndpoints,
      hasUnauthorized: hasUnauthorized,
    );
  }

  TeacherPortalContext _buildDemoContext({
    required String teacherId,
    required String teacherName,
  }) {
    final demoClass3A = SchoolClass(
      id: '301',
      grade: '3',
      section: 'A',
      classTeacherId: teacherId,
      classTeacherName: teacherName,
      subjects: const ['Toán', 'Tiếng Việt', 'Đạo đức'],
      subjectTeachers: {
        'Toán': teacherName,
        'Tiếng Việt': teacherName,
        'Đạo đức': teacherName,
      },
      timetable: const {
        'Thứ 2': ['Toán', 'Tiếng Việt', 'Đạo đức'],
        'Thứ 3': ['Tiếng Việt', 'Toán'],
        'Thứ 4': ['Toán', 'Đạo đức'],
        'Thứ 5': ['Tiếng Việt', 'Toán'],
        'Thứ 6': ['Toán', 'Sinh hoạt lớp'],
      },
    );

    final demoClass3B = SchoolClass(
      id: '302',
      grade: '3',
      section: 'B',
      classTeacherId: 'GV-302',
      classTeacherName: 'Thầy Trần Văn Minh',
      subjects: const ['Toán', 'Tiếng Việt'],
      subjectTeachers: {'Toán': teacherName},
    );

    final todayName = _weekdayLabel(DateTime.now());
    final subjectsToday =
        demoClass3A.timetable[todayName] ??
        const ['Toán', 'Tiếng Việt', 'Đạo đức'];
    const periodTimes = [
      '07:30 – 08:10',
      '08:20 – 09:00',
      '09:20 – 10:00',
      '10:10 – 10:50',
    ];
    final todayLessons = List<Map<String, String>>.generate(
      subjectsToday.length,
      (i) => {
        'period': '${i + 1}',
        'subject': subjectsToday[i],
        'time': periodTimes[i % periodTimes.length],
        'className': 'Lớp 3A',
        'room': 'Phòng 201',
      },
    );

    return TeacherPortalContext(
      teacherId: teacherId,
      teacherName: teacherName,
      schoolName: 'Trường Tiểu học Đại Việt',
      email: 'lethuhagv@truongdaiviet.edu.vn',
      phone: '0912 345 678',
      address: '125 Trần Phú, Hà Đông, Hà Nội',
      assignedClass: demoClass3A,
      teachingClasses: [demoClass3A, demoClass3B],
      assignedSubjects: const [
        'Toán (3-A)',
        'Tiếng Việt (3-A)',
        'Đạo đức (3-A)',
        'Toán (3-B)',
      ],
      todayLessons: todayLessons,
      pendingLeaveCount: 2,
      pendingGradeCount: 4,
      isDemo: true,
    );
  }

  /// Danh sách học sinh mẫu tiếng Việt dùng cho màn hình Điểm danh & Nhập điểm trong DEMO_MODE.
  static List<Student> getDemoStudentsForClass(String classIdentifier) {
    final normalized = classIdentifier.trim().toUpperCase();
    final displayClass = normalized.contains('3') && normalized.contains('B')
        ? '3-B'
        : '3-A';

    if (displayClass == '3-B') {
      return [
        Student(
          id: '201',
          name: 'Phạm Hoàng Bách',
          className: '3-B',
          fatherName: 'Phạm Văn Hùng',
          motherName: 'Lê Thị Mai',
          cccd: '',
          gender: 'Nam',
          photoUrl: '',
          admissionNumber: 'HS3B01',
          mobileNumber: '0912000201',
        ),
        Student(
          id: '202',
          name: 'Nguyễn Ngọc Diệp',
          className: '3-B',
          fatherName: 'Nguyễn Minh Tuấn',
          motherName: 'Trần Thu Trang',
          cccd: '',
          gender: 'Nữ',
          photoUrl: '',
          admissionNumber: 'HS3B02',
          mobileNumber: '0912000202',
        ),
        Student(
          id: '203',
          name: 'Đỗ Gia Hưng',
          className: '3-B',
          fatherName: 'Đỗ Quốc Khánh',
          motherName: 'Vũ Thị Hoa',
          cccd: '',
          gender: 'Nam',
          photoUrl: '',
          admissionNumber: 'HS3B03',
          mobileNumber: '0912000203',
        ),
      ];
    }

    return [
      Student(
        id: '101',
        name: 'Nguyễn Minh Anh',
        className: '3-A',
        fatherName: 'Nguyễn Văn An',
        motherName: 'Trần Thị Bình',
        cccd: '',
        gender: 'Nữ',
        photoUrl: '',
        admissionNumber: 'HS3A01',
        mobileNumber: '0912000101',
      ),
      Student(
        id: '102',
        name: 'Trần Bảo Nam',
        className: '3-A',
        fatherName: 'Trần Văn Nam',
        motherName: 'Lê Thị Hương',
        cccd: '',
        gender: 'Nam',
        photoUrl: '',
        admissionNumber: 'HS3A02',
        mobileNumber: '0912000102',
      ),
      Student(
        id: '103',
        name: 'Lê Hoàng Long',
        className: '3-A',
        fatherName: 'Lê Minh Đức',
        motherName: 'Phạm Thị Lan',
        cccd: '',
        gender: 'Nam',
        photoUrl: '',
        admissionNumber: 'HS3A03',
        mobileNumber: '0912000103',
      ),
      Student(
        id: '104',
        name: 'Vũ Thảo Vy',
        className: '3-A',
        fatherName: 'Vũ Đình Trọng',
        motherName: 'Nguyễn Thu Hà',
        cccd: '',
        gender: 'Nữ',
        photoUrl: '',
        admissionNumber: 'HS3A04',
        mobileNumber: '0912000104',
      ),
      Student(
        id: '105',
        name: 'Hoàng Gia Bảo',
        className: '3-A',
        fatherName: 'Hoàng Văn Thư',
        motherName: 'Ngô Thị Nga',
        cccd: '',
        gender: 'Nam',
        photoUrl: '',
        admissionNumber: 'HS3A05',
        mobileNumber: '0912000105',
      ),
      Student(
        id: '106',
        name: 'Đặng Khánh Linh',
        className: '3-A',
        fatherName: 'Đặng Văn Hải',
        motherName: 'Bùi Thị Yến',
        cccd: '',
        gender: 'Nữ',
        photoUrl: '',
        admissionNumber: 'HS3A06',
        mobileNumber: '0912000106',
      ),
    ];
  }
}
