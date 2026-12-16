import 'package:ashadeep/core/widgets/app_portal_drawer.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Widget buildTestApp({
    required Size size,
    VoidCallback? onLogout,
    String? footerText,
  }) {
    return MediaQuery(
      data: MediaQueryData(size: size),
      child: MaterialApp(
        home: Scaffold(
          drawer: AppPortalDrawer(
            accountName: 'Nguyễn Văn A',
            accountSubtitle: 'Mã HS: HS001 · Lớp 10A1',
            avatarIcon: Icons.face,
            menuItems: [
              AppPortalDrawerItem(
                icon: Icons.person_outline,
                title: 'Hồ sơ cá nhân',
                onTap: () {},
              ),
              AppPortalDrawerItem(
                icon: Icons.palette_outlined,
                title: 'Giao diện & Màu sắc',
                subtitle: 'Hình nền, màu chữ',
                onTap: () {},
              ),
              AppPortalDrawerItem(
                icon: Icons.sync_outlined,
                title: 'Đồng bộ dữ liệu',
                onTap: () {},
              ),
            ],
            logoutLabel: 'Đăng xuất tài khoản',
            footerText: footerText,
            onLogout: onLogout,
          ),
          body: Builder(
            builder: (context) => Center(
              child: ElevatedButton(
                onPressed: () => Scaffold.of(context).openDrawer(),
                child: const Text('Open Drawer'),
              ),
            ),
          ),
        ),
      ),
    );
  }

  group('AppPortalDrawer', () {
    testWidgets('wraps header in RepaintBoundary and pins footer on portrait', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(400, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        buildTestApp(
          size: const Size(400, 800),
          footerText: 'Đại Việt School Portal · v2.4 (Build 2026)',
          onLogout: () {},
        ),
      );

      await tester.tap(find.text('Open Drawer'));
      await tester.pumpAndSettle();

      expect(
        find.ancestor(
          of: find.byType(UserAccountsDrawerHeader),
          matching: find.byType(RepaintBoundary),
        ),
        findsWidgets,
      );
      expect(find.text('Nguyễn Văn A'), findsOneWidget);
      expect(find.text('Hồ sơ cá nhân'), findsOneWidget);
      expect(find.text('Đăng xuất tài khoản'), findsOneWidget);

      final logoutBottom = tester
          .getBottomLeft(find.text('Đăng xuất tài khoản'))
          .dy;
      final menuBottom = tester.getBottomLeft(find.text('Đồng bộ dữ liệu')).dy;
      expect(logoutBottom, greaterThan(menuBottom + 100));
    });

    testWidgets('scrolls smoothly without overflow on compact landscape', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(800, 360));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      var loggedOut = false;
      await tester.pumpWidget(
        buildTestApp(
          size: const Size(800, 360),
          footerText: 'Đại Việt School Portal · v2.4 (Build 2026)',
          onLogout: () => loggedOut = true,
        ),
      );

      await tester.tap(find.text('Open Drawer'));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);

      final scrollable = find.descendant(
        of: find.byType(Drawer),
        matching: find.byType(Scrollable),
      );
      expect(scrollable, findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('Đăng xuất tài khoản'),
        100,
        scrollable: scrollable,
      );
      await tester.pumpAndSettle();

      expect(find.text('Đăng xuất tài khoản'), findsOneWidget);
      await tester.tap(find.text('Đăng xuất tài khoản'));
      await tester.pumpAndSettle();
      expect(loggedOut, isTrue);
    });
  });
}
