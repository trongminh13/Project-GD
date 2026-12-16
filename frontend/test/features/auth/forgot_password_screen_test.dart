import 'package:ashadeep/core/models/user.dart';
import 'package:ashadeep/core/services/auth_service.dart';
import 'package:ashadeep/features/auth/screens/forgot_password_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeAuthService extends AuthService {
  bool forgotCalled = false;
  bool resetCalled = false;
  String? lastUsername;
  String? lastOtp;
  String? lastNewPassword;

  @override
  Future<Map<String, dynamic>> forgotPassword(String usernameOrPhone) async {
    forgotCalled = true;
    lastUsername = usernameOrPhone.trim();
    return {
      'success': true,
      'message': 'Mã OTP đặt lại mật khẩu đã được gửi.',
    };
  }

  @override
  Future<Map<String, dynamic>> resetPassword({
    required String usernameOrPhone,
    required String otp,
    required String newPassword,
  }) async {
    resetCalled = true;
    lastUsername = usernameOrPhone.trim();
    lastOtp = otp.trim();
    lastNewPassword = newPassword;
    return {
      'success': true,
      'message': 'Đặt lại mật khẩu thành công!',
    };
  }
}

void main() {
  testWidgets('ForgotPasswordScreen renders cleanly on 360px mobile & 1280px desktop', (
    WidgetTester tester,
  ) async {
    final fakeAuth = _FakeAuthService();
    for (final size in const [Size(360, 780), Size(1280, 800)]) {
      await tester.binding.setSurfaceSize(size);
      await tester.pumpWidget(
        MaterialApp(
          home: ForgotPasswordScreen(
            initialUsername: 'gv_lan',
            initialRole: UserRole.teacher,
            authService: fakeAuth,
          ),
        ),
      );
      await tester.pump();
      expect(find.text('Quên mật khẩu?'), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
    await tester.binding.setSurfaceSize(null);
  });

  testWidgets('ForgotPasswordScreen transitions step 1 -> step 2 and validates password', (
    WidgetTester tester,
  ) async {
    final fakeAuth = _FakeAuthService();

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => ForgotPasswordScreen(authService: fakeAuth),
                    ),
                  );
                },
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();

    // Bỏ trống -> báo lỗi validation
    await tester.tap(find.byKey(const ValueKey('forgot_send_otp_btn')));
    await tester.pump();
    expect(
      find.text('Vui lòng nhập tên đăng nhập hoặc số điện thoại.'),
      findsOneWidget,
    );

    // Nhập username -> chuyển sang Bước 2
    await tester.enterText(
      find.byKey(const ValueKey('forgot_username_field')),
      'HS2026001',
    );
    await tester.tap(find.byKey(const ValueKey('forgot_send_otp_btn')));
    await tester.pumpAndSettle();

    expect(fakeAuth.forgotCalled, isTrue);
    expect(fakeAuth.lastUsername, 'HS2026001');
    expect(find.text('Nhập mã OTP & Mật khẩu mới'), findsOneWidget);

    // Nhập OTP hợp lệ nhưng mật khẩu yếu -> không gọi resetPassword
    await tester.enterText(
      find.byKey(const ValueKey('forgot_otp_field')),
      '123456',
    );
    await tester.enterText(
      find.byKey(const ValueKey('forgot_new_password_field')),
      '123456',
    );
    await tester.enterText(
      find.byKey(const ValueKey('forgot_confirm_password_field')),
      '123456',
    );
    await tester.ensureVisible(
      find.byKey(const ValueKey('forgot_submit_reset_btn')),
    );
    await tester.tap(find.byKey(const ValueKey('forgot_submit_reset_btn')));
    await tester.pump();
    expect(fakeAuth.resetCalled, isFalse);

    // Nhập mật khẩu mạnh hợp lệ -> gọi resetPassword và pop về màn hình trước
    await tester.enterText(
      find.byKey(const ValueKey('forgot_new_password_field')),
      'NewPass2026',
    );
    await tester.enterText(
      find.byKey(const ValueKey('forgot_confirm_password_field')),
      'NewPass2026',
    );
    await tester.ensureVisible(
      find.byKey(const ValueKey('forgot_submit_reset_btn')),
    );
    await tester.tap(find.byKey(const ValueKey('forgot_submit_reset_btn')));
    await tester.pumpAndSettle();

    expect(fakeAuth.resetCalled, isTrue);
    expect(fakeAuth.lastOtp, '123456');
    expect(fakeAuth.lastNewPassword, 'NewPass2026');
    expect(find.text('Open'), findsOneWidget);
  });
}
