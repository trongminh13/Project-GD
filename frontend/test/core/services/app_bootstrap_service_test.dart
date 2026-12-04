import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ashadeep/core/services/app_bootstrap_service.dart';
import 'package:ashadeep/core/services/auth_service.dart';
import 'package:ashadeep/features/auth/screens/login_screen.dart';
import 'package:ashadeep/features/student/screens/student_dashboard_screen.dart';
import 'package:ashadeep/features/admin/screens/dashboard_screen.dart';
import 'package:ashadeep/features/auth/screens/force_change_password_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    AuthService.currentSessionUser = null;
    FlutterSecureStorage.setMockInitialValues({});
    SharedPreferences.setMockInitialValues({});
  });

  test('Chưa đăng nhập -> trả về LoginScreen', () async {
    final screen = await AppBootstrapService.resolveInitialScreen();
    expect(screen, isA<LoginScreen>());
  });

  test('Session thiếu roles -> xoá và trả về LoginScreen', () async {
    FlutterSecureStorage.setMockInitialValues({'jwt_token': 'mock_jwt_student'});
    SharedPreferences.setMockInitialValues({
      'user_data': jsonEncode({
        'id': 1,
        'username': 'student1',
        'roles': [],
      }),
    });

    final screen = await AppBootstrapService.resolveInitialScreen();
    expect(screen, isA<LoginScreen>());

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('user_data'), isNull);
  });

  test('User phải đổi mật khẩu -> trả về ForceChangePasswordScreen', () async {
    FlutterSecureStorage.setMockInitialValues({'jwt_token': 'mock_jwt_student'});
    SharedPreferences.setMockInitialValues({
      'user_data': jsonEncode({
        'id': 1,
        'username': 'student1',
        'roles': ['ROLE_STUDENT'],
        'mustChangePassword': true,
      }),
    });

    final screen = await AppBootstrapService.resolveInitialScreen();
    expect(screen, isA<ForceChangePasswordScreen>());
  });

  test('Session mock_jwt student hợp lệ -> trả về StudentDashboardScreen', () async {
    FlutterSecureStorage.setMockInitialValues({'jwt_token': 'mock_jwt_student'});
    SharedPreferences.setMockInitialValues({
      'user_data': jsonEncode({
        'id': 1,
        'username': 'student1',
        'roles': ['ROLE_STUDENT'],
        'mustChangePassword': false,
      }),
    });

    final screen = await AppBootstrapService.resolveInitialScreen();
    expect(screen, isA<StudentDashboardScreen>());
  });

  test('Session mock_jwt admin hợp lệ -> trả về DashboardScreen', () async {
    FlutterSecureStorage.setMockInitialValues({'jwt_token': 'mock_jwt_admin'});
    SharedPreferences.setMockInitialValues({
      'user_data': jsonEncode({
        'id': 2,
        'username': 'admin1',
        'roles': ['ROLE_ADMIN'],
        'mustChangePassword': false,
      }),
    });

    final screen = await AppBootstrapService.resolveInitialScreen();
    expect(screen, isA<DashboardScreen>());
  });
}
