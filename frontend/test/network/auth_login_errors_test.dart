import 'dart:async';
import 'dart:convert';

import 'package:ashadeep/core/services/auth_service.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SocketException implements Exception {
  const SocketException(this.message);
  final String message;

  @override
  String toString() => 'SocketException: $message';
}

http.Response _jsonResponse(Object body, int statusCode) {
  return http.Response.bytes(
    utf8.encode(jsonEncode(body)),
    statusCode,
    headers: const {'content-type': 'application/json; charset=utf-8'},
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
  });

  group('AuthService Error Classification & Cold-Start Polling', () {
    test('401 returns invalid_credentials and does NOT retry', () async {
      int signinCalls = 0;
      int pingCalls = 0;
      final client = MockClient((req) async {
        if (req.url.path.endsWith('/public/plans')) {
          pingCalls++;
          return http.Response('[]', 200);
        }
        signinCalls++;
        return _jsonResponse(
          {'message': 'Tên đăng nhập hoặc mật khẩu không chính xác.'},
          401,
        );
      });

      final service = AuthService(
        client: client,
        isDemoMode: false,
        wakeupPollInterval: const Duration(milliseconds: 10),
        wakeupMaxWait: const Duration(milliseconds: 100),
      );

      final res = await service.login(
        'student01',
        'wrong',
        enableColdStartRetry: true,
      );

      expect(res['success'], isFalse);
      expect(res['errorCode'], equals('invalid_credentials'));
      expect(signinCalls, equals(1));
      expect(pingCalls, equals(0));
    });

    test('423 returns locked=true and does NOT retry', () async {
      int signinCalls = 0;
      final client = MockClient((req) async {
        signinCalls++;
        return _jsonResponse(
          {'message': 'Tài khoản đang bị tạm khóa.'},
          423,
        );
      });

      final service = AuthService(client: client, isDemoMode: false);
      final res = await service.login(
        'student01',
        'wrong',
        enableColdStartRetry: true,
      );

      expect(res['success'], isFalse);
      expect(res['locked'], isTrue);
      expect(res['errorCode'], equals('account_locked'));
      expect(signinCalls, equals(1));
    });

    for (final code in [400, 403, 422]) {
      test('$code does NOT trigger cold-start retry or wrong-password message', () async {
        int signinCalls = 0;
        int pingCalls = 0;
        final client = MockClient((req) async {
          if (req.url.path.endsWith('/public/plans')) {
            pingCalls++;
            return http.Response('[]', 200);
          }
          signinCalls++;
          return http.Response(jsonEncode({'errors': []}), code);
        });

        final service = AuthService(client: client, isDemoMode: false);
        final res = await service.login(
          'student01',
          'pass',
          enableColdStartRetry: true,
        );

        expect(res['success'], isFalse);
        expect(res['message'], isNot(contains('mật khẩu không chính xác')));
        expect(signinCalls, equals(1));
        expect(pingCalls, equals(0));
      });
    }

    test('502 HTML returns server_error without FormatException', () async {
      final client = MockClient((req) async {
        return http.Response('<html><body>502 Bad Gateway</body></html>', 502);
      });

      final service = AuthService(client: client, isDemoMode: false);
      final res = await service.login('student01', 'pass');

      expect(res['success'], isFalse);
      expect(res['errorCode'], equals('server_error'));
    });

    test('TimeoutException returns server_timeout', () async {
      final client = MockClient((req) async {
        throw TimeoutException('request timed out');
      });

      final service = AuthService(client: client, isDemoMode: false);
      final res = await service.login('student01', 'pass');

      expect(res['success'], isFalse);
      expect(res['errorCode'], equals('server_timeout'));
      expect(res['message'], contains('Không thể kết nối đến máy chủ'));
    });

    test('ClientException returns network_offline when retry disabled', () async {
      final client = MockClient((req) async {
        throw http.ClientException('Failed to fetch');
      });

      final service = AuthService(client: client, isDemoMode: false);
      final res = await service.login('student01', 'pass');

      expect(res['success'], isFalse);
      expect(res['errorCode'], equals('network_offline'));
      expect(res['message'], contains('Không thể kết nối đến máy chủ'));
    });

    test('SocketException on non-web returns network_offline immediately without retry', () async {
      int signinCalls = 0;
      int pingCalls = 0;
      final client = MockClient((req) async {
        if (req.url.path.endsWith('/public/plans')) {
          pingCalls++;
          return http.Response('[]', 200);
        }
        signinCalls++;
        throw const SocketException('Network is unreachable');
      });

      final service = AuthService(
        client: client,
        isDemoMode: false,
        wakeupPollInterval: const Duration(milliseconds: 10),
        wakeupMaxWait: const Duration(seconds: 1),
      );

      final res = await service.login(
        'student01',
        'pass',
        enableColdStartRetry: true,
      );

      expect(res['success'], isFalse);
      expect(res['errorCode'], equals('network_offline'));
      expect(signinCalls, equals(1));
      expect(pingCalls, equals(0));
    });

    test('200 with malformed JSON returns server_error', () async {
      final client = MockClient((req) async {
        return http.Response('not-json', 200);
      });

      final service = AuthService(client: client, isDemoMode: false);
      final res = await service.login('student01', 'pass');

      expect(res['success'], isFalse);
      expect(res['errorCode'], equals('server_error'));
    });

    test('Cold-start polling waits for 200 OK then retries login ONCE', () async {
      int signinCalls = 0;
      int pingCalls = 0;
      final client = MockClient((req) async {
        if (req.url.path.endsWith('/public/plans')) {
          pingCalls++;
          if (pingCalls < 2) {
            return http.Response('<html>Starting...</html>', 503);
          }
          return http.Response('[]', 200);
        }
        signinCalls++;
        if (signinCalls == 1) {
          return http.Response('<html>Waking up...</html>', 503);
        }
        return _jsonResponse(
          {
            'id': 1,
            'username': 'student01',
            'name': 'Nguyễn Minh Anh',
            'roles': ['STUDENT'],
            'token': 'jwt-ok',
            'mustChangePassword': false,
          },
          200,
        );
      });

      final service = AuthService(
        client: client,
        isDemoMode: false,
        wakeupPollInterval: const Duration(milliseconds: 10),
        wakeupMaxWait: const Duration(seconds: 2),
      );

      final res = await service.login(
        'student01',
        'student123',
        enableColdStartRetry: true,
      );

      expect(res['success'], isTrue);
      expect(pingCalls, equals(2));
      expect(signinCalls, equals(2));
    });

    test('Cold-start polling stops immediately when cancelled', () async {
      bool cancelled = false;
      int pingCalls = 0;
      final client = MockClient((req) async {
        if (req.url.path.endsWith('/public/plans')) {
          pingCalls++;
          cancelled = true;
          return http.Response('<html>Still sleeping</html>', 503);
        }
        throw TimeoutException('cold start');
      });

      final service = AuthService(
        client: client,
        isDemoMode: false,
        wakeupPollInterval: const Duration(seconds: 5),
        wakeupMaxWait: const Duration(seconds: 30),
      );

      final res = await service.login(
        'student01',
        'student123',
        enableColdStartRetry: true,
        isCancelled: () => cancelled,
      );

      expect(res['success'], isFalse);
      expect(res['cancelled'], isTrue);
      expect(pingCalls, equals(1));
    });

    test('sendOtpBackend handles 429 and 502 HTML safely', () async {
      final rateLimitClient = MockClient(
        (_) async => _jsonResponse({'message': 'Đợi 60 giây'}, 429),
      );
      final otpService1 = AuthService(client: rateLimitClient, isDemoMode: false);
      final res1 = await otpService1.sendOtpBackend('0912345678');
      expect(res1['success'], isFalse);
      expect(res1['errorCode'], equals('rate_limited'));

      final htmlClient = MockClient(
        (_) async => http.Response('<html>502</html>', 502),
      );
      final otpService2 = AuthService(client: htmlClient, isDemoMode: false);
      final res2 = await otpService2.sendOtpBackend('0912345678');
      expect(res2['success'], isFalse);
      expect(res2['errorCode'], equals('server_error'));
    });

    test('verifyOtpBackend handles 423, TimeoutException, and malformed 200', () async {
      final lockClient = MockClient(
        (_) async => _jsonResponse({'message': 'Tạm khóa'}, 423),
      );
      final lockRes = await AuthService(client: lockClient, isDemoMode: false)
          .verifyOtpBackend('0912345678', '123456');
      expect(lockRes['locked'], isTrue);

      final timeoutClient = MockClient(
        (_) async => throw TimeoutException('slow'),
      );
      final timeoutRes = await AuthService(client: timeoutClient, isDemoMode: false)
          .verifyOtpBackend('0912345678', '123456');
      expect(timeoutRes['errorCode'], equals('server_timeout'));

      final bad200Client = MockClient(
        (_) async => http.Response('bad-json', 200),
      );
      final bad200Res = await AuthService(client: bad200Client, isDemoMode: false)
          .verifyOtpBackend('0912345678', '123456');
      expect(bad200Res['errorCode'], equals('server_error'));
    });

    test('decodes UTF-8 JSON bytes properly even when Content-Type header is missing', () async {
      final client = MockClient(
        (_) async => http.Response.bytes(
          utf8.encode(jsonEncode({'message': 'Tài khoản đang bị tạm khóa.'})),
          423,
        ),
      );
      final service = AuthService(client: client, isDemoMode: false);
      final res = await service.login('student01', 'wrong');

      expect(res['success'], isFalse);
      expect(res['locked'], isTrue);
      expect(res['message'], equals('Tài khoản đang bị tạm khóa.'));
    });

    test('changePassword handles 502 empty body safely without FormatException', () async {
      final client = MockClient((_) async => http.Response('', 502));
      final service = AuthService(client: client, isDemoMode: false);
      final res = await service.changePassword('oldpass', 'newpass123');

      expect(res['success'], isFalse);
      expect(res['message'], equals('Không thể đổi mật khẩu.'));
      expect(res['message'], isNot(contains('FormatException')));
    });
  });
}
