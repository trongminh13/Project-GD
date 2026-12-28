import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:firebase_auth/firebase_auth.dart' as firebase_auth;
import 'package:ashadeep/core/models/user.dart';
import 'package:ashadeep/core/network/api_timeout_policy.dart';
import 'package:ashadeep/utils/constants.dart';
import 'package:ashadeep/core/config/feature_flags.dart';

class AuthService {
  final _storage = const FlutterSecureStorage();
  final http.Client? _httpClient;
  final bool? _isDemoModeOverride;
  final Duration _authTimeout;
  final Duration _wakeupPollInterval;
  final Duration _wakeupMaxWait;
  String? _verificationId;

  static const Duration defaultWakeupPollInterval = Duration(seconds: 8);
  static const Duration defaultWakeupMaxWait = Duration(minutes: 4);

  /// Bộ nhớ đệm phiên đăng nhập hiện tại giúp Dashboard nạp dữ liệu đồng bộ tức thì
  static Map<String, dynamic>? currentSessionUser;

  AuthService({
    http.Client? client,
    bool? isDemoMode,
    Duration? authTimeout,
    Duration? wakeupPollInterval,
    Duration? wakeupMaxWait,
  }) : _httpClient = client,
       _isDemoModeOverride = isDemoMode,
       _authTimeout = authTimeout ?? ApiTimeoutPolicy.authColdStart.duration,
       _wakeupPollInterval = wakeupPollInterval ?? defaultWakeupPollInterval,
       _wakeupMaxWait = wakeupMaxWait ?? defaultWakeupMaxWait;

  bool get _canUseDemo => kDebugMode || ApiConstants.isDemoMode;

  bool get isDemoMode =>
      _canUseDemo && (_isDemoModeOverride ?? ApiConstants.isDemoMode);

  static bool isMockToken(String? token) =>
      token != null && token.startsWith('mock_jwt_token_');

  Future<bool> isDemoSessionActive() async {
    if (isDemoMode) return true;
    if (!_canUseDemo) return false;
    final token = await getToken();
    return isMockToken(token);
  }
  http.Client get _client => _httpClient ?? http.Client();

  /// Loại bỏ JWT khỏi payload trước khi lưu metadata người dùng vào SharedPreferences.
  Map<String, dynamic> _sanitizeUserDataForPrefs(Map<String, dynamic> data) {
    final sanitized = Map<String, dynamic>.from(data);
    sanitized.remove('token');
    return sanitized;
  }

  firebase_auth.FirebaseAuth? get _firebaseAuth {
    try {
      return firebase_auth.FirebaseAuth.instance;
    } catch (_) {
      return null;
    }
  }

  String _decodeResponseBody(http.Response response) =>
      utf8.decode(response.bodyBytes, allowMalformed: true);

  Map<String, dynamic>? _tryDecodeJsonMap(String body) {
    if (body.trim().isEmpty) return null;
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map<String, dynamic>) return decoded;
      if (decoded is Map) return Map<String, dynamic>.from(decoded);
    } catch (_) {}
    return null;
  }

  bool _isColdStartRetryableStatus(int statusCode) =>
      statusCode == 502 || statusCode == 503 || statusCode == 504;

  bool _isColdStartRetryableError(Object error) {
    if (error is TimeoutException) return true;
    // Trên Mobile (!kIsWeb), bỏ SocketException để mất mạng thật báo network_offline ngay.
    // Trên Web (kIsWeb), giữ retry cho ClientException (đề phòng Render proxy trả lỗi thiếu CORS khi đang boot).
    if (kIsWeb && error is http.ClientException) return true;
    return false;
  }

  Map<String, dynamic> _classifyAuthException(
    Object error, {
    String fallbackNetworkMessage =
        'Không thể kết nối đến máy chủ. Vui lòng kiểm tra Wi-Fi/4G và thử lại.',
  }) {
    if (error is TimeoutException) {
      return {
        'success': false,
        'errorCode': 'server_timeout',
        'message':
            'Không thể kết nối đến máy chủ do phản hồi quá lâu. Máy chủ có thể đang khởi động, vui lòng thử lại sau.',
      };
    }
    if (error is FormatException) {
      return {
        'success': false,
        'errorCode': 'server_error',
        'message':
            'Máy chủ đang bảo trì hoặc gặp sự cố tạm thời. Vui lòng thử lại sau ít phút.',
      };
    }
    if (error is http.ClientException ||
        error.runtimeType.toString().contains('SocketException')) {
      return {
        'success': false,
        'errorCode': 'network_offline',
        'message':
            'Không thể kết nối đến máy chủ. Vui lòng kiểm tra Wi-Fi/4G và thử lại.',
      };
    }
    return {
      'success': false,
      'errorCode': 'unknown_error',
      'message': fallbackNetworkMessage,
    };
  }

  /// Đánh thức máy chủ ngầm (fire-and-forget) ngay khi mở màn Đăng nhập.
  Future<void> prewarmServer() async {
    if (isDemoMode) return;
    final url = Uri.parse('${ApiConstants.baseUrl}/public/plans');
    try {
      await _client.get(url).timeout(const Duration(seconds: 10));
    } catch (_) {}
  }

  /// Polling GET /api/public/plans cho đến khi nhận 200 OK, hết hạn hoặc bị hủy.
  Future<bool> _waitForServerReady({
    required bool Function()? isCancelled,
  }) async {
    final url = Uri.parse('${ApiConstants.baseUrl}/public/plans');
    final deadline = DateTime.now().add(_wakeupMaxWait);

    while (DateTime.now().isBefore(deadline)) {
      if (isCancelled?.call() == true) return false;
      try {
        final res = await _client.get(url).timeout(const Duration(seconds: 10));
        if (res.statusCode == 200) return true;
      } catch (_) {}

      final remaining = deadline.difference(DateTime.now());
      if (remaining <= Duration.zero) break;
      final wait = remaining < _wakeupPollInterval
          ? remaining
          : _wakeupPollInterval;

      // Chia nhỏ giấc ngủ để nút Hủy phản hồi tức thì
      const step = Duration(milliseconds: 200);
      var slept = Duration.zero;
      while (slept < wait) {
        if (isCancelled?.call() == true) return false;
        final chunk = (wait - slept) < step ? (wait - slept) : step;
        await Future<void>.delayed(chunk);
        slept += chunk;
      }
    }
    return false;
  }

  bool _isDemoFallbackAllowed() =>
      _canUseDemo &&
      (isDemoMode ||
          (_isDemoModeOverride != false && FeatureFlags.useDemoFallback));

  // --- Backend Login (Admin/Teacher/Student) ---
  Future<Map<String, dynamic>> login(
    String username,
    String password, {
    bool enableColdStartRetry = false,
    bool Function()? isCancelled,
  }) async {
    // Nếu môi trường demo (chưa cấu hình domain backend thật)
    if (isDemoMode) {
      return _tryDemoLogin(username, password);
    }

    final allowFallback = _isDemoFallbackAllowed();
    final firstResult = await _performLoginAttempt(
      username,
      password,
      allowFallback: allowFallback,
    );

    if (firstResult['success'] == true ||
        firstResult['shouldWakeupRetry'] != true ||
        !enableColdStartRetry ||
        allowFallback) {
      firstResult.remove('shouldWakeupRetry');
      return firstResult;
    }

    if (isCancelled?.call() == true) {
      return {
        'success': false,
        'cancelled': true,
        'errorCode': 'cancelled',
        'message': 'Đã hủy đăng nhập.',
      };
    }

    final ready = await _waitForServerReady(isCancelled: isCancelled);
    if (isCancelled?.call() == true) {
      return {
        'success': false,
        'cancelled': true,
        'errorCode': 'cancelled',
        'message': 'Đã hủy đăng nhập.',
      };
    }
    if (!ready) {
      return {
        'success': false,
        'errorCode': 'server_timeout',
        'message':
            'Không thể kết nối đến máy chủ sau thời gian chờ. Vui lòng kiểm tra mạng hoặc thử lại sau.',
      };
    }

    final retryResult = await _performLoginAttempt(
      username,
      password,
      allowFallback: false,
    );
    retryResult.remove('shouldWakeupRetry');
    return retryResult;
  }

  Future<Map<String, dynamic>> _performLoginAttempt(
    String username,
    String password, {
    required bool allowFallback,
  }) async {
    final url = Uri.parse('${ApiConstants.baseUrl}/auth/signin');
    try {
      final response = await _client
          .post(
            url,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'username': username, 'password': password}),
          )
          .timeout(_authTimeout);

      if (response.statusCode == 200) {
        final data = _tryDecodeJsonMap(_decodeResponseBody(response));
        if (data == null) {
          return {
            'success': false,
            'errorCode': 'server_error',
            'message':
                'Máy chủ trả về dữ liệu không hợp lệ. Vui lòng thử lại sau ít phút.',
          };
        }
        final user = User.fromJson(data);

        if (user.token != null) {
          try {
            await _storage.write(key: 'jwt_token', value: user.token);
          } catch (_) {
            return {
              'success': false,
              'errorCode': 'storage_error',
              'message':
                  'Không thể lưu phiên đăng nhập trên thiết bị. Vui lòng thử lại.',
            };
          }
        }
        currentSessionUser = data;
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(
          'user_data',
          jsonEncode(_sanitizeUserDataForPrefs(Map<String, dynamic>.from(data))),
        );

        return {
          'success': true,
          'user': user,
          'mustChangePassword': user.mustChangePassword,
        };
      } else if (response.statusCode == 423) {
        final data = _tryDecodeJsonMap(_decodeResponseBody(response));
        return {
          'success': false,
          'locked': true,
          'errorCode': 'account_locked',
          'message':
              data?['message'] ??
              'Tài khoản đã bị tạm khóa do nhập sai mật khẩu 5 lần. Vui lòng thử lại sau 15 phút.',
        };
      } else if (response.statusCode == 401) {
        // Trong môi trường debug/demo fallback, nếu tài khoản demo chuẩn chưa kịp nạp vào DB
        if (allowFallback) {
          final u = username.trim().toLowerCase();
          if (u == 'student01' ||
              u == 'student02' ||
              u == 'student03' ||
              u == 't001' ||
              u == 'admin' ||
              u == '9910157611') {
            final demoRes = await _tryDemoLogin(username, password);
            if (demoRes['success'] == true) {
              return demoRes;
            }
          }
        }
        final data = _tryDecodeJsonMap(_decodeResponseBody(response));
        return {
          'success': false,
          'errorCode': 'invalid_credentials',
          'message':
              data?['message'] ?? 'Tên đăng nhập hoặc mật khẩu không chính xác.',
        };
      } else if (response.statusCode == 400 || response.statusCode == 422) {
        final data = _tryDecodeJsonMap(_decodeResponseBody(response));
        return {
          'success': false,
          'errorCode': 'bad_request',
          'message': data?['message'] ?? 'Thông tin đăng nhập chưa hợp lệ.',
        };
      } else if (response.statusCode == 403) {
        final data = _tryDecodeJsonMap(_decodeResponseBody(response));
        return {
          'success': false,
          'errorCode': 'forbidden',
          'message': data?['message'] ?? 'Tài khoản không có quyền truy cập.',
        };
      } else if (response.statusCode >= 500) {
        final retryable = _isColdStartRetryableStatus(response.statusCode);
        return {
          'success': false,
          'errorCode': 'server_error',
          if (retryable) 'shouldWakeupRetry': true,
          'message':
              'Máy chủ đang tạm gián đoạn hoặc đang khởi động (${response.statusCode}). Vui lòng thử lại sau ít phút.',
        };
      } else {
        final data = _tryDecodeJsonMap(_decodeResponseBody(response));
        return {
          'success': false,
          'errorCode': 'http_${response.statusCode}',
          'message':
              data?['message'] ??
              'Đăng nhập không thành công (${response.statusCode}).',
        };
      }
    } catch (e) {
      // TUYỆT ĐỐI KHÔNG SILENT FALLBACK TRÊN BẢN PRODUCTION:
      // Chỉ kích hoạt demo login trong môi trường debug hoặc khi biên dịch tường minh --dart-define=DEMO_MODE=true
      if (allowFallback) {
        return _tryDemoLogin(username, password);
      }
      final classified = _classifyAuthException(e);
      if (_isColdStartRetryableError(e)) {
        classified['shouldWakeupRetry'] = true;
      }
      return classified;
    }
  }

  /// Cơ chế xác thực dự phòng cho môi trường Demo và Offline (Debug hoặc --dart-define=DEMO_MODE=true)
  Future<Map<String, dynamic>> _tryDemoLogin(
    String username,
    String password,
  ) async {
    if (!_canUseDemo) {
      return {
        'success': false,
        'message': 'Chế độ demo không khả dụng trên bản phát hành.',
      };
    }
    final u = username.trim().toLowerCase();

    Map<String, dynamic>? demoUserData;
    String expectedPass = '';

    if (u == 'student01' || u == 'hocsinh.demo' || u == 'hocsinh1.demo') {
      expectedPass = 'student123';
      demoUserData = {
        'id': '1',
        'username': 'Em Nguyễn Minh Anh',
        'loginUsername': 'student01',
        'name': 'Hoàng Văn Thư',
        'roles': ['ROLE_STUDENT'],
        'token': 'mock_jwt_token_student01',
        'mustChangePassword': false,
        'grade': '1',
        'section': 'A',
        'className': 'Lớp 1A',
        'classTeacher': 'Cô Nguyễn Thị Lan',
        'homeroomTeacherName': 'Cô Nguyễn Thị Lan',
        'schoolName': 'Trường Tiểu học Đại Việt',
        'educationLevel': 'PRIMARY',
        'educationLevelName': 'Tiểu học',
        'dob': '2020-10-20',
        'dateOfBirth': '20/10/2020',
        'gender': 'Nam',
      };
    } else if (u == 'student02' || u == 'hocsinh2.demo') {
      expectedPass = 'student123';
      demoUserData = {
        'id': '2',
        'username': 'Em Trần Bảo Nam',
        'loginUsername': 'student02',
        'name': 'Trần Bảo Nam',
        'roles': ['ROLE_STUDENT'],
        'token': 'mock_jwt_token_student02',
        'mustChangePassword': false,
        'grade': '6',
        'section': 'A',
        'className': 'Lớp 6A',
        'classTeacher': 'Thầy Nguyễn Văn Nam',
        'homeroomTeacherName': 'Thầy Nguyễn Văn Nam',
        'schoolName': 'Trường THCS Đại Việt',
        'educationLevel': 'SECONDARY',
        'educationLevelName': 'THCS',
        'dob': '2014-08-20',
        'dateOfBirth': '20/08/2014',
        'gender': 'Nam',
      };
    } else if (u == 'student03' || u == 'hocsinh3.demo') {
      expectedPass = 'student123';
      demoUserData = {
        'id': '3',
        'username': 'Em Lê Hoàng Long',
        'loginUsername': 'student03',
        'name': 'Lê Hoàng Long',
        'roles': ['ROLE_STUDENT'],
        'token': 'mock_jwt_token_student03',
        'mustChangePassword': false,
        'grade': '10',
        'section': 'A',
        'className': 'Lớp 10A',
        'classTeacher': 'Thầy Vũ Đình Trọng',
        'homeroomTeacherName': 'Thầy Vũ Đình Trọng',
        'schoolName': 'Trường THPT Đại Việt',
        'educationLevel': 'HIGH_SCHOOL',
        'educationLevelName': 'THPT',
        'dob': '2010-08-15',
        'dateOfBirth': '15/08/2010',
        'gender': 'Nam',
      };
    } else if (u == 't001' || u == 'giaovien.demo') {
      expectedPass = 'teacher123';
      demoUserData = {
        'id': 'GV-DEMO',
        'username': 'Cô Lê Thu Hà',
        'loginUsername': 'T001',
        'name': 'Cô Lê Thu Hà',
        'roles': ['ROLE_TEACHER'],
        'role': 'TEACHER',
        'token': 'mock_jwt_token_teacher01',
        'mustChangePassword': false,
        'grade': '3',
        'section': 'A',
        'className': 'Lớp 3A',
        'schoolName': 'Trường Tiểu học Đại Việt',
        'educationLevel': 'PRIMARY',
        'email': 'lethuhagv@truongdaiviet.edu.vn',
        'phone': '0912 345 678',
        'address': '125 Trần Phú, Hà Đông, Hà Nội',
      };
    } else if (u == 'admin') {
      expectedPass = 'admin123';
      demoUserData = {
        'id': '1',
        'username': 'Quản trị viên Đại Việt',
        'roles': ['ROLE_ADMIN'],
        'token': 'mock_jwt_token_admin',
        'mustChangePassword': false,
      };
    } else if (u == '9910157611' || u == 'phuhuynh.demo') {
      expectedPass = '123456';
      demoUserData = {
        'id': '1',
        'username': 'Phụ huynh Nguyễn Văn Hùng',
        'roles': ['ROLE_PARENT'],
        'token': 'mock_jwt_token_parent',
        'mustChangePassword': false,
      };
    }

    if (demoUserData != null) {
      if (password == expectedPass ||
          password == 'student123' ||
          password == '123456') {
        final user = User.fromJson(demoUserData);
        if (user.token != null) {
          try {
            await _storage.write(key: 'jwt_token', value: user.token);
          } catch (_) {}
        }
        currentSessionUser = demoUserData;
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(
          'user_data',
          jsonEncode(_sanitizeUserDataForPrefs(demoUserData)),
        );

        return {
          'success': true,
          'user': user,
          'mustChangePassword': false,
          'isDemo': true,
        };
      } else {
        return {
          'success': false,
          'message': 'Tài khoản hoặc mật khẩu không chính xác.',
        };
      }
    }

    return {
      'success': false,
      'message': 'Tài khoản không tồn tại trong hệ thống demo.',
    };
  }

  Future<Map<String, dynamic>> changePassword(
    String oldPassword,
    String newPassword,
  ) async {
    final token = await getToken();
    final url = Uri.parse('${ApiConstants.baseUrl}/auth/change-password');
    try {
      final response = await _client
          .post(
            url,
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $token',
            },
            body: jsonEncode({
              'oldPassword': oldPassword,
              'newPassword': newPassword,
            }),
          )
          .timeout(ApiTimeoutPolicy.mutation.duration);

      final data = _tryDecodeJsonMap(_decodeResponseBody(response));
      if (response.statusCode == 200) {
        final prefs = await SharedPreferences.getInstance();
        final rawUser = prefs.getString('user_data');
        if (rawUser != null) {
          final userMap = _tryDecodeJsonMap(rawUser);
          if (userMap != null) {
            userMap['mustChangePassword'] = false;
            await prefs.setString('user_data', jsonEncode(userMap));
          }
        }
        return {
          'success': true,
          'message': data?['message'] ?? 'Đổi mật khẩu thành công.',
        };
      } else {
        return {
          'success': false,
          'message': data?['message'] ?? 'Không thể đổi mật khẩu.',
        };
      }
    } catch (e) {
      return {'success': false, 'message': 'Lỗi kết nối: $e'};
    }
  }

  Future<void> logout() async {
    await _storage.delete(key: 'jwt_token');
    try {
      await _firebaseAuth?.signOut();
    } catch (_) {}
    currentSessionUser = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('user_data');
  }

  Future<String?> getToken() async {
    final cachedToken = currentSessionUser?['token']?.toString();
    if (cachedToken != null && cachedToken.isNotEmpty) return cachedToken;
    try {
      final token = await _storage.read(key: 'jwt_token');
      if (token != null && token.isNotEmpty) return token;
    } catch (_) {}
    return null;
  }

  // --- Backend OTP Methods (Legacy/Fast2SMS) ---
  Future<Map<String, dynamic>> sendOtpBackend(String phone) async {
    if (isDemoMode) {
      return {'success': true, 'message': 'Mã OTP demo là: 123456'};
    }
    final url = Uri.parse('${ApiConstants.baseUrl}/auth/send-otp');
    try {
      final response = await _client
          .post(
            url,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'phone': phone}),
          )
          .timeout(_authTimeout);

      final data = _tryDecodeJsonMap(_decodeResponseBody(response));
      if (response.statusCode == 200) {
        return {
          'success': true,
          'message': data?['message'] ?? 'Mã OTP đã được gửi.',
        };
      } else if (response.statusCode == 429) {
        return {
          'success': false,
          'errorCode': 'rate_limited',
          'message':
              data?['message'] ??
              'Bạn thao tác quá nhanh. Vui lòng đợi ít phút trước khi gửi lại OTP.',
        };
      } else if (response.statusCode == 400 || response.statusCode == 422) {
        return {
          'success': false,
          'errorCode': 'bad_request',
          'message': data?['message'] ?? 'Số điện thoại không hợp lệ.',
        };
      } else if (response.statusCode >= 500) {
        return {
          'success': false,
          'errorCode': 'server_error',
          'message':
              'Máy chủ gửi OTP đang tạm gián đoạn (${response.statusCode}). Vui lòng thử lại sau.',
        };
      } else {
        return {
          'success': false,
          'errorCode': 'http_${response.statusCode}',
          'message': data?['message'] ?? 'Không thể gửi mã OTP.',
        };
      }
    } catch (e) {
      return _classifyAuthException(
        e,
        fallbackNetworkMessage: 'Không thể kết nối đến máy chủ gửi OTP.',
      );
    }
  }

  Future<Map<String, dynamic>> verifyOtpBackend(
    String phone,
    String otp,
  ) async {
    if (isDemoMode) {
      return _tryDemoLogin(phone.isNotEmpty ? phone : '9910157611', '123456');
    }

    final url = Uri.parse('${ApiConstants.baseUrl}/auth/verify-otp');
    try {
      final response = await _client
          .post(
            url,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'phone': phone, 'otp': otp}),
          )
          .timeout(_authTimeout);

      final data = _tryDecodeJsonMap(_decodeResponseBody(response));
      if (response.statusCode == 200) {
        if (data == null) {
          return {
            'success': false,
            'errorCode': 'server_error',
            'message':
                'Máy chủ trả về dữ liệu không hợp lệ. Vui lòng thử lại sau ít phút.',
          };
        }
        final user = User.fromJson(data);

        if (user.token != null) {
          try {
            await _storage.write(key: 'jwt_token', value: user.token);
          } catch (_) {
            return {
              'success': false,
              'errorCode': 'storage_error',
              'message':
                  'Không thể lưu phiên đăng nhập trên thiết bị. Vui lòng thử lại.',
            };
          }
        }
        currentSessionUser = Map<String, dynamic>.from(data);
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(
          'user_data',
          jsonEncode(_sanitizeUserDataForPrefs(Map<String, dynamic>.from(data))),
        );

        return {'success': true, 'user': user};
      } else if (response.statusCode == 423) {
        return {
          'success': false,
          'locked': true,
          'errorCode': 'account_locked',
          'message':
              data?['message'] ??
              'Tài khoản đang bị tạm khóa. Vui lòng thử lại sau.',
        };
      } else if (response.statusCode == 400 || response.statusCode == 422) {
        return {
          'success': false,
          'errorCode': 'bad_request',
          'message': data?['message'] ?? 'Mã OTP chưa hợp lệ.',
        };
      } else if (response.statusCode >= 500) {
        return {
          'success': false,
          'errorCode': 'server_error',
          'message':
              'Máy chủ đang tạm gián đoạn hoặc đang khởi động (${response.statusCode}). Vui lòng thử lại sau.',
        };
      } else {
        return {
          'success': false,
          'errorCode': 'invalid_otp',
          'message': data?['message'] ?? 'Mã OTP không hợp lệ.',
        };
      }
    } catch (e) {
      return _classifyAuthException(e);
    }
  }

  // --- Firebase OTP Methods ---
  Future<void> sendOtpFirebase({
    required String phone,
    required Function(String) onSuccess,
    required Function(String) onError,
  }) async {
    final auth = _firebaseAuth;
    if (auth == null) {
      onError('Firebase Auth is not initialized');
      return;
    }
    try {
      await auth.verifyPhoneNumber(
        phoneNumber: phone,
        timeout: const Duration(seconds: 60),
        verificationCompleted:
            (firebase_auth.PhoneAuthCredential credential) async {
              await auth.signInWithCredential(credential);
              onSuccess('Auto-verified!');
            },
        verificationFailed: (firebase_auth.FirebaseAuthException e) {
          onError(e.message ?? 'Firebase Verification Failed');
        },
        codeSent: (String verificationId, int? resendToken) {
          _verificationId = verificationId;
          onSuccess('OTP Sent to $phone');
        },
        codeAutoRetrievalTimeout: (String verificationId) {
          _verificationId = verificationId;
        },
      );
    } catch (e) {
      onError(e.toString());
    }
  }

  Future<Map<String, dynamic>> verifyOtpFirebase(String smsCode) async {
    final auth = _firebaseAuth;
    if (auth == null) {
      return {'success': false, 'message': 'Firebase Auth is not initialized'};
    }
    if (_verificationId == null) {
      return {
        'success': false,
        'message': 'Verification ID not found. Send OTP first.',
      };
    }
    try {
      final credential = firebase_auth.PhoneAuthProvider.credential(
        verificationId: _verificationId!,
        smsCode: smsCode,
      );
      await auth.signInWithCredential(credential);
      return {'success': true, 'message': 'Firebase Login Success'};
    } catch (e) {
      return {'success': false, 'message': e.toString()};
    }
  }

  /// Gửi yêu cầu đặt lại mật khẩu (sinh OTP gửi về SĐT đã đăng ký/liên kết)
  Future<Map<String, dynamic>> forgotPassword(String usernameOrPhone) {
    if (isDemoMode) {
      return Future.value({
        'success': true,
        'message': 'Chế độ Demo: Mã OTP đặt lại mật khẩu mẫu là 123456.',
      });
    }
    return _postAuthAction(
      endpoint: '/auth/forgot-password',
      body: {'usernameOrPhone': usernameOrPhone.trim()},
      fallbackSuccessMessage:
          'Nếu tài khoản hợp lệ, mã OTP đặt lại mật khẩu đã được gửi.',
      fallbackErrorMessage: 'Không thể gửi yêu cầu đặt lại mật khẩu.',
    );
  }

  /// Xác thực OTP và cập nhật mật khẩu mới
  Future<Map<String, dynamic>> resetPassword({
    required String usernameOrPhone,
    required String otp,
    required String newPassword,
  }) {
    if (isDemoMode) {
      return Future.value({
        'success': otp.trim() == '123456',
        'message': otp.trim() == '123456'
            ? 'Đặt lại mật khẩu thành công (Demo)!'
            : 'Mã OTP demo phải là 123456.',
      });
    }
    return _postAuthAction(
      endpoint: '/auth/reset-password',
      body: {
        'usernameOrPhone': usernameOrPhone.trim(),
        'otp': otp.trim(),
        'newPassword': newPassword,
      },
      fallbackSuccessMessage: 'Đặt lại mật khẩu thành công!',
      fallbackErrorMessage: 'Mã OTP không hợp lệ hoặc mật khẩu chưa đạt chuẩn.',
    );
  }

  /// Admin cấp lại mật khẩu tạm thời cho tài khoản userId
  Future<Map<String, dynamic>> adminResetUserPassword(int userId) async {
    if (isDemoMode) {
      return {
        'success': true,
        'temporaryPassword': 'Demo@${(userId % 900) + 100}a',
        'message': 'Đã cấp lại mật khẩu tạm thời (Chế độ Demo).',
      };
    }
    return _postAuthorizedAdminAction(
      endpoint: '/auth/admin/users/$userId/reset-password',
      fallbackSuccessMessage: 'Đã cấp lại mật khẩu tạm thời.',
      fallbackErrorMessage: 'Không thể cấp lại mật khẩu cho tài khoản này.',
    );
  }

  /// Admin mở khóa tài khoản đang bị tạm khóa do nhập sai mật khẩu
  Future<Map<String, dynamic>> adminUnlockUser(int userId) async {
    if (isDemoMode) {
      return {
        'success': true,
        'message': 'Đã mở khóa tài khoản thành công (Chế độ Demo).',
      };
    }
    return _postAuthorizedAdminAction(
      endpoint: '/auth/admin/users/$userId/unlock',
      fallbackSuccessMessage: 'Đã mở khóa tài khoản.',
      fallbackErrorMessage: 'Không thể mở khóa tài khoản.',
    );
  }

  Future<Map<String, dynamic>> _postAuthorizedAdminAction({
    required String endpoint,
    required String fallbackSuccessMessage,
    required String fallbackErrorMessage,
  }) async {
    final token = await getToken();
    if (token == null || token.isEmpty) {
      return {
        'success': false,
        'message': 'Phiên đăng nhập đã hết hạn. Vui lòng đăng nhập lại.',
      };
    }
    final url = Uri.parse('${ApiConstants.baseUrl}$endpoint');
    try {
      final response = await _client
          .post(
            url,
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $token',
            },
          )
          .timeout(ApiTimeoutPolicy.mutation.duration);

      Map<String, dynamic> parsedMap = {};
      if (response.body.isNotEmpty) {
        try {
          final parsed = jsonDecode(response.body);
          if (parsed is Map<String, dynamic>) {
            parsedMap = parsed;
          }
        } catch (_) {}
      }

      return {
        ...parsedMap,
        'success': response.statusCode == 200,
        'statusCode': response.statusCode,
        'message': parsedMap['message']?.toString() ??
            (response.statusCode == 200
                ? fallbackSuccessMessage
                : fallbackErrorMessage),
      };
    } catch (_) {
      return {
        'success': false,
        'message': 'Không thể kết nối đến máy chủ xác thực.',
      };
    }
  }

  Future<Map<String, dynamic>> _postAuthAction({
    required String endpoint,
    required Map<String, dynamic> body,
    required String fallbackSuccessMessage,
    required String fallbackErrorMessage,
  }) async {
    final url = Uri.parse('${ApiConstants.baseUrl}$endpoint');
    try {
      final response = await _client
          .post(
            url,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode(body),
          )
          .timeout(ApiTimeoutPolicy.mutation.duration);

      String message = response.statusCode == 200
          ? fallbackSuccessMessage
          : fallbackErrorMessage;
      if (response.body.isNotEmpty) {
        try {
          final parsed = jsonDecode(response.body);
          if (parsed is Map<String, dynamic> && parsed['message'] != null) {
            message = parsed['message'].toString();
          }
        } catch (_) {}
      }

      return {
        'success': response.statusCode == 200,
        'statusCode': response.statusCode,
        'message': message,
      };
    } catch (_) {
      return {
        'success': false,
        'message': 'Không thể kết nối đến máy chủ xác thực.',
      };
    }
  }
}
