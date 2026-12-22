import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:ashadeep/core/config/feature_flags.dart';
import 'package:ashadeep/core/theme/theme_manager.dart';
import 'package:ashadeep/core/widgets/app_card_error_with_retry.dart';
import 'package:ashadeep/core/widgets/app_shimmer.dart';
import 'package:ashadeep/features/admin/screens/dashboard_screen.dart';

void main() {
  group('Admin Dashboard & Sub-screens Vietnamese UI Tests', () {
    setUp(() {
      FeatureFlags.useDemoFallback = true;
    });

    tearDown(() {
      FeatureFlags.reset();
    });

    testWidgets(
      'TC-ADMIN-01: DashboardScreen renders Vietnamese labels and demo stats',
      (tester) async {
        await tester.pumpWidget(
          ChangeNotifierProvider(
            create: (_) => ThemeManager(),
            child: const MaterialApp(home: DashboardScreen()),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Bảng điều khiển Quản trị'), findsOneWidget);
        expect(find.text('Tổng quan'), findsOneWidget);
        expect(find.text('Tổng số học sinh'), findsOneWidget);
        expect(find.text('Tổng số giáo viên'), findsOneWidget);
        expect(find.text('1250'), findsOneWidget);
        expect(find.text('68'), findsOneWidget);
        // 1 tiêu đề nhóm + 1 thẻ thao tác nhanh cùng nhãn.
        expect(find.text('Quản lý học vụ'), findsNWidgets(2));
        expect(find.text('Quản lý lớp học'), findsOneWidget);
        expect(find.text('Quản lý thời khóa biểu'), findsOneWidget);
        expect(find.text('Thao tác nhanh'), findsOneWidget);
        expect(find.text('Gửi thông báo'), findsOneWidget);
        expect(find.text('Xem báo cáo'), findsOneWidget);
        expect(find.text('Nhập Excel hàng loạt'), findsOneWidget);
      },
    );

    testWidgets(
      'TC-ADMIN-02: Navigating to SendNoticesScreen and ReportsDashboardScreen shows Vietnamese UI',
      (tester) async {
        await tester.pumpWidget(
          ChangeNotifierProvider(
            create: (_) => ThemeManager(),
            child: const MaterialApp(home: DashboardScreen()),
          ),
        );
        await tester.pumpAndSettle();

        final noticeBtn = find.text('Gửi thông báo');
        await tester.scrollUntilVisible(
          noticeBtn,
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tap(noticeBtn);
        await tester.pumpAndSettle();
        expect(find.text('Soạn thông báo mới'), findsOneWidget);
        expect(find.text('Phát thông báo'), findsOneWidget);

        await tester.pageBack();
        await tester.pumpAndSettle();

        final reportBtn = find.text('Xem báo cáo');
        await tester.scrollUntilVisible(
          reportBtn,
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tap(reportBtn);
        await tester.pumpAndSettle();
        expect(find.text('Báo cáo & Thống kê'), findsOneWidget);
        expect(find.text('Báo cáo chấm công giáo viên'), findsOneWidget);
        expect(find.text('Nhật ký kiểm toán hệ thống'), findsOneWidget);
        expect(find.text('Phân tích kết quả học tập'), findsOneWidget);
      },
    );
    testWidgets(
      'TC-ADMIN-03: Shell menu button opens drawer with admin profile entry',
      (tester) async {
        await tester.pumpWidget(
          ChangeNotifierProvider(
            create: (_) => ThemeManager(),
            child: const MaterialApp(home: DashboardScreen()),
          ),
        );
        await tester.pumpAndSettle();

        // Nút menu do AppShell sở hữu phải hiện diện trên header mobile.
        expect(find.byIcon(Icons.menu), findsOneWidget);

        await tester.tap(find.byIcon(Icons.menu));
        await tester.pumpAndSettle();

        final drawerFinder = find.byType(Drawer);
        expect(drawerFinder, findsOneWidget);
        final profileEntry = find.descendant(
          of: drawerFinder,
          matching: find.text('Hồ sơ cá nhân'),
        );
        await tester.scrollUntilVisible(
          profileEntry,
          120,
          scrollable: find
              .descendant(
                of: drawerFinder,
                matching: find.byWidgetPredicate(
                  (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
                ),
              )
              .first,
        );
        await tester.pumpAndSettle();
        expect(profileEntry, findsOneWidget);
      },
    );

    testWidgets(
      'TC-ADMIN-04: overview shows skeleton while stats are loading',
      (tester) async {
        FeatureFlags.useDemoFallback = false;

        await tester.pumpWidget(
          ChangeNotifierProvider(
            create: (_) => ThemeManager(),
            child: const MaterialApp(home: DashboardScreen()),
          ),
        );

        // Khung đầu tiên là trạng thái loading; không pumpAndSettle vì
        // shimmer chạy animation liên tục.
        expect(find.byType(AppShimmerBox), findsWidgets);
        expect(find.text('...'), findsNothing);

        // Cho request nội bộ kết thúc để animation dừng hẳn.
        await tester.pumpAndSettle();
        expect(find.byType(AppShimmerBox), findsNothing);
      },
    );

    testWidgets(
      'TC-ADMIN-05: overview error shows retry card and retry re-runs loading',
      (tester) async {
        FeatureFlags.useDemoFallback = false;

        await tester.pumpWidget(
          ChangeNotifierProvider(
            create: (_) => ThemeManager(),
            child: const MaterialApp(home: DashboardScreen()),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(AppCardErrorWithRetry), findsOneWidget);
        expect(find.text('Không thể tải tổng quan'), findsOneWidget);
        expect(find.text('Thử lại'), findsOneWidget);
        expect(find.text('Tổng số học sinh'), findsNothing);

        await tester.tap(find.text('Thử lại'));
        await tester.pump();
        await tester.pumpAndSettle();

        expect(find.byType(AppCardErrorWithRetry), findsOneWidget);
      },
    );
  });
}
