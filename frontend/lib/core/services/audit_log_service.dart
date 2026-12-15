import 'package:ashadeep/core/config/feature_flags.dart';
import 'package:ashadeep/core/network/api_client.dart';
import 'package:ashadeep/core/network/api_timeout_policy.dart';
import 'package:ashadeep/utils/constants.dart';
import 'package:flutter/foundation.dart';

class AuditLogService {
  static final AuditLogService _instance = AuditLogService._internal();
  factory AuditLogService() => _instance;
  AuditLogService._internal()
      : _apiClient = ApiClient.instance,
        _forceDemoMode = null;

  @visibleForTesting
  AuditLogService.forTesting({ApiClient? apiClient, bool? forceDemoMode})
      : _apiClient = apiClient ?? ApiClient.instance,
        _forceDemoMode = forceDemoMode;

  final ApiClient _apiClient;
  final bool? _forceDemoMode;

  bool get _isDemoMode =>
      _forceDemoMode ?? (ApiConstants.isDemoMode || FeatureFlags.useDemoFallback);

  static final List<Map<String, dynamic>> _demoLogs = [
    {
      'id': 1,
      'actorUsername': 'admin',
      'actorRole': 'ADMIN',
      'action': 'ADMIN_RESET_PASSWORD',
      'targetType': 'User',
      'targetId': '105',
      'details': 'Admin cấp lại mật khẩu tạm cho tài khoản gv_ha',
      'createdAt': '2026-12-14T09:15:00',
    },
    {
      'id': 2,
      'actorUsername': 'admin',
      'actorRole': 'ADMIN',
      'action': 'UPDATE_TIMETABLE',
      'targetType': 'SchoolClass',
      'targetId': '10',
      'details': 'Cập nhật thời khóa biểu lớp 10A1 ngày MONDAY (4 tiết)',
      'createdAt': '2026-12-14T08:40:00',
    },
    {
      'id': 3,
      'actorUsername': 'admin',
      'actorRole': 'ADMIN',
      'action': 'LINK_GUARDIAN',
      'targetType': 'Student',
      'targetId': '101',
      'details': 'Gắn phụ huynh #50 (FATHER) vào học sinh #101',
      'createdAt': '2026-12-13T16:20:00',
    },
  ];

  Future<List<Map<String, dynamic>>> getAuditLogs({
    String? action,
    int page = 0,
    int size = 50,
  }) async {
    if (_isDemoMode) {
      final filtered = (action == null || action.isEmpty)
          ? _demoLogs
          : _demoLogs.where((l) => l['action'] == action).toList();
      return filtered.map((e) => Map<String, dynamic>.from(e)).toList();
    }

    final query = action != null && action.isNotEmpty
        ? '/admin/audit-logs?action=${Uri.encodeQueryComponent(action)}&page=$page&size=$size'
        : '/admin/audit-logs?page=$page&size=$size';

    final data = await _apiClient.get(
      query,
      policy: ApiTimeoutPolicy.fastRead,
    );
    final raw = data is Map && data['content'] is List
        ? data['content'] as List
        : (data as List<dynamic>? ?? const []);
    return raw.map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }
}
