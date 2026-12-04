import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ashadeep/core/config/feature_flags.dart';
import 'package:ashadeep/core/models/user.dart';
import 'package:ashadeep/core/theme/theme_manager.dart';
import 'package:ashadeep/core/widgets/responsive_web_frame.dart';
import 'package:ashadeep/features/admin/screens/dashboard_screen.dart';
import 'package:ashadeep/features/auth/screens/force_change_password_screen.dart';
import 'package:ashadeep/features/parent/screens/parent_ward_details_screen.dart';
import 'package:ashadeep/features/student/screens/student_dashboard_screen.dart';
import 'package:ashadeep/features/teacher/screens/teacher_dashboard_screen.dart';
import 'package:ashadeep/features/auth/screens/login_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FeatureFlags.useDemoFallback = true;
  });

  group('ResponsiveWebFrame & Mobile/Desktop Layout Tests', () {
    test('gridColumns scales 2 -> 3 -> 4 across mobile/tablet/desktop', () {
      expect(ResponsiveWebFrame.gridColumns(360), equals(2));
      expect(ResponsiveWebFrame.gridColumns(599), equals(2));
      expect(ResponsiveWebFrame.gridColumns(600), equals(3));
      expect(ResponsiveWebFrame.gridColumns(839), equals(3));
      expect(ResponsiveWebFrame.gridColumns(840), equals(4));
      expect(ResponsiveWebFrame.gridColumns(1280), equals(4));
    });

    testWidgets(
      'LoginScreen does not overflow on narrow Mobile (360x780) in Demo Mode',
      (tester) async {
        tester.view.physicalSize = const Size(360, 780);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          ChangeNotifierProvider(
            create: (_) => ThemeManager(),
            child: const MaterialApp(home: LoginScreen()),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Chạm để điền nhanh tài khoản Demo:'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'ParentWardDetailsScreen adapts grid 2 cols on Mobile and 4 cols on Desktop',
      (tester) async {
        final ward = {
          'id': 1,
          'name': 'Em Nguyễn Minh Anh',
          'admissionNumber': 'HS001',
          'schoolClass': {'grade': 'Lớp 1A'},
        };

        // Mobile 360x780
        tester.view.physicalSize = const Size(360, 780);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          ChangeNotifierProvider(
            create: (_) => ThemeManager(),
            child: MaterialApp(home: ParentWardDetailsScreen(ward: ward)),
          ),
        );
        await tester.pumpAndSettle();

        var grid = tester.widget<GridView>(find.byType(GridView));
        expect(
          (grid.gridDelegate as SliverGridDelegateWithFixedCrossAxisCount)
              .crossAxisCount,
          equals(2),
        );
        expect(tester.takeException(), isNull);

        // Desktop 1280x800
        tester.view.physicalSize = const Size(1280, 800);
        await tester.pumpAndSettle();

        grid = tester.widget<GridView>(find.byType(GridView));
        expect(
          (grid.gridDelegate as SliverGridDelegateWithFixedCrossAxisCount)
              .crossAxisCount,
          equals(4),
        );
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Admin DashboardScreen adapts grid 2 cols on Mobile and 4 cols on Desktop',
      (tester) async {
        tester.view.physicalSize = const Size(360, 780);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          ChangeNotifierProvider(
            create: (_) => ThemeManager(),
            child: const MaterialApp(home: DashboardScreen()),
          ),
        );
        await tester.pumpAndSettle();

        var grid = tester.widget<GridView>(find.byType(GridView));
        expect(
          (grid.gridDelegate as SliverGridDelegateWithFixedCrossAxisCount)
              .crossAxisCount,
          equals(2),
        );
        expect(tester.takeException(), isNull);

        // Desktop 1280x800
        tester.view.physicalSize = const Size(1280, 800);
        await tester.pumpAndSettle();

        grid = tester.widget<GridView>(find.byType(GridView));
        expect(
          (grid.gridDelegate as SliverGridDelegateWithFixedCrossAxisCount)
              .crossAxisCount,
          equals(4),
        );
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'StudentDashboardScreen renders cleanly on Mobile (360x780) and 2-col Desktop (1280x800) without duplicate demo banner',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          ChangeNotifierProvider(
            create: (_) => ThemeManager(),
            child: const MaterialApp(home: StudentDashboardScreen()),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.text(
            'Chế độ Demo: Đang hiển thị dữ liệu mẫu phục vụ trình chiếu.',
          ),
          findsNothing,
        );
        expect(find.text('Sách đọc mới'), findsOneWidget);
        expect(find.text('Bài tập cần làm'), findsOneWidget);
        expect(find.byType(NavigationRail), findsOneWidget);
        expect(find.byType(BottomNavigationBar), findsNothing);
        expect(tester.takeException(), isNull);

        tester.view.physicalSize = const Size(360, 780);
        await tester.pumpAndSettle();
        expect(find.byType(BottomNavigationBar), findsOneWidget);
        expect(find.byType(NavigationRail), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'TeacherDashboardScreen switches BottomNavigationBar (360x780) to NavigationRail (1280x800)',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          ChangeNotifierProvider(
            create: (_) => ThemeManager(),
            child: const MaterialApp(
              home: TeacherDashboardScreen(
                teacherId: 'GV-DEMO-01',
                teacherName: 'Lê Thu Hà',
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(NavigationRail), findsOneWidget);
        expect(find.byType(BottomNavigationBar), findsNothing);
        expect(tester.takeException(), isNull);

        tester.view.physicalSize = const Size(360, 780);
        await tester.pumpAndSettle();
        expect(find.byType(BottomNavigationBar), findsOneWidget);
        expect(find.byType(NavigationRail), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'ForceChangePasswordScreen constrains form Card <= 480px on Desktop (1280x800)',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final user = User(
          id: '101',
          name: 'Nguyễn Minh Anh',
          role: UserRole.student,
        );

        await tester.pumpWidget(
          MaterialApp(home: ForceChangePasswordScreen(user: user)),
        );
        await tester.pumpAndSettle();

        final cardSize = tester.getSize(find.byType(Card));
        expect(cardSize.width, lessThanOrEqualTo(480.0));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Wide Desktop (1920x1080) renders full-width Scaffold and 4-col Teacher Grid without outer boxing',
      (tester) async {
        tester.view.physicalSize = const Size(1920, 1080);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          ChangeNotifierProvider(
            create: (_) => ThemeManager(),
            child: const MaterialApp(
              home: TeacherDashboardScreen(
                teacherId: 'GV-DEMO-01',
                teacherName: 'Lê Thu Hà',
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final scaffoldSize = tester.getSize(find.byType(Scaffold).first);
        expect(scaffoldSize.width, equals(1920.0));

        final grid = tester.widget<GridView>(find.byType(GridView).first);
        expect(
          (grid.gridDelegate as SliverGridDelegateWithFixedCrossAxisCount)
              .crossAxisCount,
          equals(4),
        );
        expect(tester.takeException(), isNull);
      },
    );
  });
}
