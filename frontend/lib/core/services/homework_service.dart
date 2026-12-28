import 'package:ashadeep/core/config/feature_flags.dart';
import 'package:ashadeep/core/network/api_client.dart';
import 'package:ashadeep/core/network/api_exceptions.dart';
import 'package:ashadeep/core/network/api_timeout_policy.dart';
import 'package:ashadeep/utils/constants.dart';
import 'package:flutter/foundation.dart';

class HomeworkService {
  static final HomeworkService _instance = HomeworkService._internal();
  factory HomeworkService({ApiClient? apiClient}) {
    if (apiClient != null) {
      _instance._apiClient = apiClient;
    }
    return _instance;
  }
  HomeworkService._internal() : _apiClient = ApiClient.instance {
    _ensureDemoInitialized();
  }

  /// Tạo instance độc lập cho kiểm thử (không ghi đè singleton toàn cục).
  @visibleForTesting
  HomeworkService.forTesting(this._apiClient);

  ApiClient _apiClient;

  bool get isDemoActive =>
      ApiConstants.isDemoMode || FeatureFlags.useDemoFallback;

  static final List<Map<String, dynamic>> _demoSubjects = [
    {'id': 3, 'name': 'Toán'},
    {'id': 5, 'name': 'Tiếng Việt'},
    {'id': 6, 'name': 'Tiếng Anh'},
    {'id': 7, 'name': 'Đạo đức'},
    {'id': 8, 'name': 'Tự nhiên & Xã hội'},
  ];

  static bool _demoInitialized = false;
  static final List<Map<String, dynamic>> _demoHomework = [];
  static final List<Map<String, dynamic>> _demoAssignments = [];
  static final Map<int, List<Map<String, dynamic>>> _demoSubmissionsByAsg = {};
  static final Map<int, Map<String, dynamic>> _demoSubmissionDetails = {};

  static void resetDemoData() {
    _demoInitialized = false;
    _ensureDemoInitialized();
  }

  static void _ensureDemoInitialized() {
    if (_demoInitialized) return;
    _demoInitialized = true;

    _demoHomework
      ..clear()
      ..addAll([
        {
          'id': 101,
          'title': 'Ôn tập phép nhân và chia trong phạm vi 1000',
          'subject': {'id': 3, 'name': 'Toán'},
          'subjectName': 'Toán',
          'description':
              'Bài tập rèn luyện kỹ năng tính nhẩm và đặt tính phép nhân chia.',
          'totalPoints': 10.0,
          'questionCount': 10,
          'createdAt': '2026-11-25T08:00:00',
        },
        {
          'id': 102,
          'title': 'Luyện từ và câu: Mở rộng vốn từ Trường học',
          'subject': {'id': 5, 'name': 'Tiếng Việt'},
          'subjectName': 'Tiếng Việt',
          'description':
              'Tìm các từ ngữ chỉ sự vật, hoạt động và đặc điểm liên quan đến trường lớp.',
          'totalPoints': 10.0,
          'questionCount': 8,
          'createdAt': '2026-11-26T09:30:00',
        },
        {
          'id': 103,
          'title': 'Giữ gìn và tôn trọng tài sản của nhà trường',
          'subject': {'id': 7, 'name': 'Đạo đức'},
          'subjectName': 'Đạo đức',
          'description':
              'Xử lý các tình huống bảo vệ bàn ghế, sách vở và thiết bị lớp học.',
          'totalPoints': 10.0,
          'questionCount': 5,
          'createdAt': '2026-11-27T14:15:00',
        },
      ]);

    _demoAssignments
      ..clear()
      ..addAll([
        {
          'id': 201,
          'homework': {
            'id': 101,
            'title': 'Ôn tập phép nhân và chia trong phạm vi 1000',
            'subject': {'id': 3, 'name': 'Toán'},
            'subjectName': 'Toán',
          },
          'schoolClass': {'id': 301, 'grade': '3', 'section': 'A'},
          'dueDate': '2026-12-05T23:59:00',
        },
        {
          'id': 202,
          'homework': {
            'id': 102,
            'title': 'Luyện từ và câu: Mở rộng vốn từ Trường học',
            'subject': {'id': 5, 'name': 'Tiếng Việt'},
            'subjectName': 'Tiếng Việt',
          },
          'schoolClass': {'id': 301, 'grade': '3', 'section': 'A'},
          'dueDate': '2026-12-08T23:59:00',
        },
      ]);

    _demoSubmissionsByAsg.clear();
    _demoSubmissionDetails.clear();

    final baseSubmissions = [
      {
        'id': 301,
        'student': {'name': 'Nguyễn Minh Anh'},
        'status': 'GRADED',
        'autoScore': 5.0,
        'finalScore': 10.0,
      },
      {
        'id': 302,
        'student': {'name': 'Trần Bảo Nam'},
        'status': 'GRADED',
        'autoScore': 4.0,
        'finalScore': 9.0,
      },
      {
        'id': 303,
        'student': {'name': 'Lê Hoàng Long'},
        'status': 'SUBMITTED',
        'autoScore': 5.0,
        'finalScore': null,
      },
      {
        'id': 304,
        'student': {'name': 'Vũ Thảo Vy'},
        'status': 'SUBMITTED',
        'autoScore': 4.0,
        'finalScore': null,
      },
      {
        'id': 305,
        'student': {'name': 'Hoàng Gia Bảo'},
        'status': 'IN_PROGRESS',
        'autoScore': 0.0,
        'finalScore': null,
      },
    ];

    for (final asg in _demoAssignments) {
      final asgId = asg['id'] as int;
      _demoSubmissionsByAsg[asgId] = baseSubmissions
          .map((s) => Map<String, dynamic>.from(s))
          .toList();
    }

    for (final s in baseSubmissions) {
      final subId = s['id'] as int;
      final stu = s['student'] as Map<String, dynamic>;
      final status = s['status'] as String;
      final autoScore = (s['autoScore'] as num).toDouble();
      final finalScore = (s['finalScore'] as num?)?.toDouble();

      _demoSubmissionDetails[subId] = {
        'id': subId,
        'assignmentId': 201,
        'student': stu,
        'assignment': _demoAssignments.first,
        'status': status,
        'autoScore': autoScore,
        'finalScore': finalScore,
        'teacherFeedback': status == 'GRADED'
            ? 'Bài làm trình bày sạch đẹp, lập luận rõ ràng.'
            : '',
        'answers': [
          {
            'id': subId * 10 + 1,
            'isAutoGraded': true,
            'score': autoScore,
            'teacherNote': '',
            'selectedOptions': [
              {
                'option': {'content': '240 x 3 = 720'},
              },
            ],
            'question': {
              'questionType': 'SINGLE_CHOICE',
              'content': 'Kết quả của phép nhân 240 × 3 là bao nhiêu?',
              'points': 5.0,
            },
          },
          {
            'id': subId * 10 + 2,
            'isAutoGraded': false,
            'score': finalScore != null
                ? (finalScore - autoScore).clamp(0.0, 5.0)
                : null,
            'teacherNote': status == 'GRADED' ? 'Giải đúng đáp số.' : '',
            'answerText': status == 'IN_PROGRESS'
                ? ''
                : 'Một tuần có 7 ngày. Vậy 12 tuần có tất cả 12 × 7 = 84 ngày học.',
            'question': {
              'questionType': 'ESSAY',
              'content':
                  'Hãy giải bài toán: Một tuần lễ có 7 ngày. Hỏi 12 tuần lễ có bao nhiêu ngày?',
              'points': 5.0,
            },
          },
        ],
      };
    }
  }

  // ===================== DÀNH CHO GIÁO VIÊN =====================

  /// Lấy danh sách môn học (từ API `/subjects` hoặc danh sách mẫu ở Demo Mode)
  Future<List<Map<String, dynamic>>> getSubjects() async {
    if (isDemoActive) {
      return _demoSubjects.map((e) => Map<String, dynamic>.from(e)).toList();
    }
    try {
      final res = await _apiClient.get(
        '/subjects',
        policy: ApiTimeoutPolicy.fastRead,
      );
      if (res is List) {
        return res
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
      }
    } catch (_) {}
    return [];
  }

  /// Lấy danh sách bài tập do giáo viên soạn
  Future<List<dynamic>> getTeacherHomework() async {
    _ensureDemoInitialized();
    if (isDemoActive) {
      return _demoHomework.map((e) => Map<String, dynamic>.from(e)).toList();
    }
    try {
      final res = await _apiClient.get(
        '/teacher/homework',
        policy: ApiTimeoutPolicy.fastRead,
      );
      if (res is List) return res;
    } catch (_) {}
    return [];
  }

  /// Giáo viên soạn bài tập mới
  Future<Map<String, dynamic>> createHomework(Map<String, dynamic> body) async {
    _ensureDemoInitialized();
    if (isDemoActive) {
      final subjectId = body['subjectId'];
      final matchedSubj = _demoSubjects.firstWhere(
        (s) => s['id'] == subjectId,
        orElse: () => {'id': subjectId ?? 3, 'name': 'Toán'},
      );
      final qList = body['questions'] as List<dynamic>? ?? const [];
      final newHw = <String, dynamic>{
        'id': DateTime.now().millisecondsSinceEpoch,
        'title': body['title'] ?? 'Bài tập mới',
        'description': body['description'] ?? '',
        'subject': matchedSubj,
        'subjectName': matchedSubj['name'],
        'totalPoints': body['totalPoints'] ?? 10.0,
        'questionCount': qList.length,
        'questions': qList,
        'createdAt': DateTime.now().toIso8601String(),
      };
      _demoHomework.insert(0, newHw);
      return {'success': true, 'data': newHw};
    }

    try {
      final res = await _apiClient.post(
        '/teacher/homework',
        body: body,
        policy: ApiTimeoutPolicy.mutation,
      );
      return {'success': true, 'data': res};
    } catch (e) {
      return {'success': false, 'message': 'Không thể kết nối máy chủ: $e'};
    }
  }

  /// Giáo viên giao bài tập cho một lớp học
  Future<Map<String, dynamic>> assignHomework({
    required int homeworkId,
    required int classId,
    required String dueDate,
    bool allowLate = true,
    String? classGrade,
    String? classSection,
  }) async {
    _ensureDemoInitialized();
    if (isDemoActive) {
      final hw = _demoHomework.firstWhere(
        (h) => h['id'] == homeworkId,
        orElse: () => {
          'id': homeworkId,
          'title': 'Bài tập được giao',
          'subject': {'name': 'Toán'},
          'subjectName': 'Toán',
        },
      );
      final newAsgId = DateTime.now().millisecondsSinceEpoch;
      final newAsg = <String, dynamic>{
        'id': newAsgId,
        'homework': Map<String, dynamic>.from(hw),
        'schoolClass': {
          'id': classId,
          'grade': classGrade ?? (classId == 302 ? '3' : '3'),
          'section': classSection ?? (classId == 302 ? 'B' : 'A'),
        },
        'dueDate': dueDate,
      };
      _demoAssignments.insert(0, newAsg);
      _demoSubmissionsByAsg[newAsgId] = [
        {
          'id': 303,
          'student': {'name': 'Lê Hoàng Long'},
          'status': 'SUBMITTED',
          'autoScore': 5.0,
          'finalScore': null,
        },
      ];
      return {'success': true, 'data': newAsg};
    }

    try {
      final res = await _apiClient.post(
        '/teacher/homework/$homeworkId/assign',
        body: {
          'classId': classId,
          'dueDate': dueDate,
          'allowLateSubmission': allowLate,
        },
        policy: ApiTimeoutPolicy.mutation,
      );
      return {'success': true, 'data': res};
    } catch (e) {
      return {'success': false, 'message': 'Không thể kết nối máy chủ: $e'};
    }
  }

  /// Lấy danh sách các bài tập đã giao
  Future<List<dynamic>> getTeacherAssignments() async {
    _ensureDemoInitialized();
    if (isDemoActive) {
      return _demoAssignments.map((e) => Map<String, dynamic>.from(e)).toList();
    }
    try {
      final res = await _apiClient.get(
        '/teacher/homework/assignments',
        policy: ApiTimeoutPolicy.fastRead,
      );
      if (res is List) return res;
    } catch (_) {}
    return [];
  }

  /// Xem danh sách bài làm của học sinh cho một lần giao bài
  Future<List<dynamic>> getAssignmentSubmissions(int assignmentId) async {
    _ensureDemoInitialized();
    if (isDemoActive) {
      final list = _demoSubmissionsByAsg[assignmentId];
      if (list != null) {
        return list.map((e) => Map<String, dynamic>.from(e)).toList();
      }
      return (_demoSubmissionsByAsg[201] ?? const [])
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
    }
    try {
      final res = await _apiClient.get(
        '/teacher/homework/assignments/$assignmentId/submissions',
        policy: ApiTimeoutPolicy.fastRead,
      );
      if (res is List) return res;
    } catch (_) {}
    return [];
  }

  /// Xem chi tiết một bài làm để chấm điểm
  Future<Map<String, dynamic>?> getSubmissionDetails(int submissionId) async {
    _ensureDemoInitialized();
    if (isDemoActive) {
      final detail = _demoSubmissionDetails[submissionId];
      if (detail != null) {
        return Map<String, dynamic>.from(detail);
      }
      return null;
    }
    try {
      final res = await _apiClient.get(
        '/teacher/homework/submissions/$submissionId',
        policy: ApiTimeoutPolicy.fastRead,
      );
      if (res is Map<String, dynamic>) return res;
    } catch (_) {}
    return null;
  }

  /// Giáo viên chấm điểm và nhận xét
  Future<Map<String, dynamic>> gradeSubmission({
    required int submissionId,
    required String teacherFeedback,
    required List<Map<String, dynamic>> answerGrades,
  }) async {
    _ensureDemoInitialized();
    if (isDemoActive) {
      final detail = _demoSubmissionDetails[submissionId];
      if (detail == null) {
        return {'success': false, 'message': 'Không tìm thấy bài làm.'};
      }
      detail['teacherFeedback'] = teacherFeedback;
      final answers = detail['answers'] as List<dynamic>? ?? [];
      double total = 0.0;
      for (final ansRaw in answers) {
        final ans = ansRaw as Map<String, dynamic>;
        final aId = ans['id'] as int;
        for (final g in answerGrades) {
          if (g['answerId'] == aId) {
            if (g['score'] != null) {
              ans['score'] = (g['score'] as num).toDouble();
            }
            ans['teacherNote'] = g['teacherNote'] ?? '';
          }
        }
        final sc = ans['score'];
        if (sc is num) {
          total += sc.toDouble();
        }
      }
      final finalScore = double.parse(total.toStringAsFixed(2));
      detail['finalScore'] = finalScore;
      detail['status'] = 'GRADED';

      // Đồng bộ ngược lại danh sách bài nộp trên Tab Lớp Đã Giao
      for (final list in _demoSubmissionsByAsg.values) {
        for (final item in list) {
          if (item['id'] == submissionId) {
            item['finalScore'] = finalScore;
            item['status'] = 'GRADED';
          }
        }
      }
      return {'success': true, 'data': Map<String, dynamic>.from(detail)};
    }

    try {
      final res = await _apiClient.put(
        '/teacher/homework/submissions/$submissionId/grade',
        body: {
          'teacherFeedback': teacherFeedback,
          'answerGrades': answerGrades,
        },
        policy: ApiTimeoutPolicy.mutation,
      );
      return {'success': true, 'data': res};
    } catch (e) {
      return {'success': false, 'message': 'Không thể kết nối máy chủ: $e'};
    }
  }

  // ===================== DÀNH CHO HỌC SINH =====================

  /// Học sinh lấy danh sách bài tập được giao
  Future<List<dynamic>> getStudentAssignments() async {
    try {
      final res = await _apiClient.get(
        '/student-portal/homework',
        policy: ApiTimeoutPolicy.fastRead,
      );
      if (res is List) return res;
    } catch (_) {}
    return [];
  }

  /// Học sinh mở bài tập để làm
  Future<Map<String, dynamic>?> getAssignmentForTaking(int assignmentId) async {
    try {
      final res = await _apiClient.get(
        '/student-portal/homework/$assignmentId/take',
        policy: ApiTimeoutPolicy.fastRead,
      );
      if (res is Map<String, dynamic>) return res;
    } catch (_) {}
    return null;
  }

  /// Học sinh lưu nháp câu trả lời
  Future<bool> saveDraft(
    int submissionId,
    List<Map<String, dynamic>> answers,
  ) async {
    try {
      await _apiClient.post(
        '/student-portal/homework/submissions/$submissionId/draft',
        body: {'answers': answers},
        policy: ApiTimeoutPolicy.mutation,
      );
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Học sinh nộp bài chính thức
  Future<Map<String, dynamic>> submitHomework(
    int submissionId,
    List<Map<String, dynamic>> answers,
  ) async {
    try {
      final res = await _apiClient.post(
        '/student-portal/homework/submissions/$submissionId/submit',
        body: {'answers': answers},
        policy: ApiTimeoutPolicy.mutation,
      );
      return {'success': true, 'data': res};
    } on NetworkException catch (e) {
      return {
        'success': false,
        'statusCode': 0,
        'error': e,
        'message':
            'Không thể kết nối đến máy chủ. Bài làm của em vẫn được giữ nguyên trên màn hình, vui lòng kiểm tra mạng và bấm Nộp bài lại.',
      };
    } on ApiException catch (e) {
      return {
        'success': false,
        'statusCode': e.statusCode,
        'error': e,
        'message': e.message,
      };
    } catch (e) {
      return {
        'success': false,
        'statusCode': 0,
        'error': e,
        'message':
            'Không thể nộp bài lúc này. Bài làm của em vẫn được giữ nguyên, vui lòng thử lại.',
      };
    }
  }

  // ===================== DÀNH CHO PHỤ HUYNH =====================

  /// Phụ huynh xem bài tập và kết quả của con
  Future<List<dynamic>> getWardHomework(int studentId) async {
    try {
      final res = await _apiClient.get(
        '/parent/wards/$studentId/homework',
        policy: ApiTimeoutPolicy.fastRead,
      );
      if (res is List) return res;
    } catch (_) {}
    return [];
  }

  // ===================== HỌC LIỆU SỐ =====================

  /// Học sinh xem tài liệu học tập của lớp mình
  Future<List<dynamic>> getStudentMaterials() async {
    try {
      final res = await _apiClient.get(
        '/student-portal/materials',
        policy: ApiTimeoutPolicy.fastRead,
      );
      if (res is List) return res;
    } catch (_) {}
    return [];
  }
}
