import 'package:ashadeep/core/services/auth_service.dart';
import 'package:ashadeep/features/admin/widgets/admin_account_action_card.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeAdminAuthService extends AuthService {
  bool resetCalled = false;
  bool unlockCalled = false;
  int? lastUserId;

  @override
  bool get isDemoMode => false;

  @override
  Future<Map<String, dynamic>> adminResetUserPassword(int userId) async {
    resetCalled = true;
    lastUserId = userId;
    return {
      'success': true,
      'temporaryPassword': 'TempPass#99',
      'message': 'Đã cấp lại mật khẩu tạm thời.',
    };
  }

  @override
  Future<Map<String, dynamic>> adminUnlockUser(int userId) async {
    unlockCalled = true;
    lastUserId = userId;
    return {
      'success': true,
      'message': 'Đã mở khóa tài khoản.',
    };
  }
}

void main() {
  testWidgets('AdminAccountActionCard renders cleanly on 360px and 1280px', (
    WidgetTester tester,
  ) async {
    final fakeAuth = _FakeAdminAuthService();
    for (final size in const [Size(360, 780), Size(1280, 800)]) {
      await tester.binding.setSurfaceSize(size);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Padding(
              padding: const EdgeInsets.all(16),
              child: AdminAccountActionCard(
                userId: 42,
                displayName: 'Nguyễn Văn A',
                username: 'HS2026042',
                initialIsLocked: true,
                authService: fakeAuth,
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('Đang tạm khóa'), findsOneWidget);
      expect(find.text('Cấp lại mật khẩu'), findsOneWidget);
      expect(find.text('Mở khóa tài khoản'), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
    await tester.binding.setSurfaceSize(null);
  });

  testWidgets('AdminAccountActionCard resets password and unlocks account', (
    WidgetTester tester,
  ) async {
    final fakeAuth = _FakeAdminAuthService();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AdminAccountActionCard(
            userId: 42,
            displayName: 'Nguyễn Văn A',
            username: 'HS2026042',
            initialIsLocked: true,
            authService: fakeAuth,
          ),
        ),
      ),
    );

    // 1. Bấm Cấp lại mật khẩu -> Xác nhận -> Hiện mật khẩu tạm
    await tester.tap(find.byKey(const ValueKey('admin_reset_password_btn')));
    await tester.pumpAndSettle();
    expect(find.text('Cấp lại mật khẩu tạm'), findsOneWidget);

    await tester.tap(find.text('Xác nhận'));
    await tester.pumpAndSettle();

    expect(fakeAuth.resetCalled, isTrue);
    expect(fakeAuth.lastUserId, 42);
    expect(find.text('TempPass#99'), findsOneWidget);
    expect(find.text('Sao chép mật khẩu'), findsOneWidget);

    await tester.tap(find.text('Đóng'));
    await tester.pumpAndSettle();
    expect(find.text('Đang hoạt động'), findsOneWidget);

    // 2. Bấm Mở khóa tài khoản
    await tester.tap(find.byKey(const ValueKey('admin_unlock_account_btn')));
    await tester.pumpAndSettle();

    expect(fakeAuth.unlockCalled, isTrue);
    expect(find.text('Đã mở khóa tài khoản.'), findsOneWidget);
  });
}
