import 'package:flutter/foundation.dart';
import 'package:ashadeep/core/config/feature_flags.dart';
import 'package:ashadeep/core/network/api_client.dart';
import 'package:ashadeep/core/network/api_timeout_policy.dart';
import 'package:ashadeep/utils/constants.dart';

class LeaveRequestService {
  static final LeaveRequestService _instance = LeaveRequestService._internal();
  factory LeaveRequestService() => _instance;
  LeaveRequestService._internal() : _apiClient = ApiClient.instance;

  @visibleForTesting
  LeaveRequestService.forTesting({ApiClient? apiClient})
      : _apiClient = apiClient ?? ApiClient.instance;

  final ApiClient _apiClient;

  bool get _isDemoMode =>
      ApiConstants.isDemoMode || FeatureFlags.useDemoFallback;

  static final List<Map<String, dynamic>> _demoPendingRequests = [
    {
      'id': 9001,
      'startDate': '30/11/2026',
      'endDate': '01/12/2026',
      'reason':
          'Bé bị sốt nhẹ, gia đình xin phép cho nghỉ ở nhà theo dõi sức khỏe.',
      'status': 'PENDING',
      'student': {'id': 101, 'name': 'Nguyễn Minh Anh', 'className': 'Lớp 3A'},
      'submittedByGuardian': {
        'name': 'Phụ huynh Nguyễn Văn An',
        'phone': '0912000101',
      },
    },
    {
      'id': 9002,
      'startDate': '02/12/2026',
      'endDate': '02/12/2026',
      'reason': 'Gia đình có việc riêng về quê thăm ông bà.',
      'status': 'PENDING',
      'student': {'id': 103, 'name': 'Lê Hoàng Long', 'className': 'Lớp 3A'},
      'submittedByGuardian': {
        'name': 'Phụ huynh Phạm Thị Lan',
        'phone': '0912000103',
      },
    },
  ];

  /// Phụ huynh nộp đơn xin nghỉ phép
  Future<Map<String, dynamic>> submitLeaveRequest({
    required int studentId,
    required String startDate,
    required String endDate,
    required String reason,
  }) async {
    try {
      final data = await _apiClient.post(
        '/leave-requests',
        body: {
          'studentId': studentId,
          'startDate': startDate,
          'endDate': endDate,
          'reason': reason,
        },
        policy: ApiTimeoutPolicy.mutation,
      );
      return {'success': true, 'data': data};
    } catch (e) {
      return {'success': false, 'message': 'Không thể kết nối đến máy chủ: $e'};
    }
  }

  /// Phụ huynh xem danh sách đơn đã nộp
  Future<List<dynamic>> getMyRequests() async {
    try {
      final res = await _apiClient.get(
        '/leave-requests/my-requests',
        policy: ApiTimeoutPolicy.fastRead,
      );
      if (res is List) return res;
    } catch (_) {}
    return [];
  }

  /// Giáo viên xem các đơn chờ duyệt của lớp chủ nhiệm
  Future<List<dynamic>> getPendingRequestsForTeacher() async {
    if (_isDemoMode) {
      return List<Map<String, dynamic>>.from(_demoPendingRequests);
    }
    try {
      final res = await _apiClient.get(
        '/leave-requests/pending',
        policy: ApiTimeoutPolicy.fastRead,
      );
      if (res is List) return res;
    } catch (_) {}
    return [];
  }

  /// Giáo viên chủ nhiệm duyệt hoặc từ chối đơn
  Future<Map<String, dynamic>> reviewLeaveRequest({
    required int requestId,
    required String decision, // APPROVED hoặc REJECTED
    String? teacherNote,
  }) async {
    if (_isDemoMode) {
      _demoPendingRequests.removeWhere((item) => item['id'] == requestId);
      return {
        'success': true,
        'data': {
          'id': requestId,
          'status': decision,
          'teacherNote': teacherNote,
        },
      };
    }
    try {
      final data = await _apiClient.put(
        '/leave-requests/$requestId/review',
        body: {'decision': decision, 'teacherNote': teacherNote},
        policy: ApiTimeoutPolicy.mutation,
      );
      return {'success': true, 'data': data};
    } catch (e) {
      return {'success': false, 'message': 'Không thể kết nối máy chủ: $e'};
    }
  }

  /// Phụ huynh hủy đơn nghỉ phép đang chờ duyệt (PENDING -> CANCELLED)
  Future<Map<String, dynamic>> cancelLeaveRequest(int requestId) async {
    if (_isDemoMode) {
      for (final item in _demoPendingRequests) {
        if (item['id'] == requestId) {
          item['status'] = 'CANCELLED';
        }
      }
      return {
        'success': true,
        'data': {'id': requestId, 'status': 'CANCELLED'},
      };
    }
    try {
      final data = await _apiClient.put(
        '/leave-requests/$requestId/cancel',
        policy: ApiTimeoutPolicy.mutation,
      );
      return {'success': true, 'data': data};
    } catch (e) {
      return {'success': false, 'message': 'Không thể hủy đơn: $e'};
    }
  }

  /// Lấy lịch sử nghỉ phép của một học sinh cụ thể
  Future<List<dynamic>> getStudentLeaveHistory(int studentId) async {
    try {
      final res = await _apiClient.get(
        '/leave-requests/student/$studentId',
        policy: ApiTimeoutPolicy.fastRead,
      );
      if (res is List) return res;
    } catch (_) {}
    return [];
  }
}
