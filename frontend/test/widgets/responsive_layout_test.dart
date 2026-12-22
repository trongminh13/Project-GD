import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ashadeep/core/config/feature_flags.dart';
import 'package:ashadeep/core/services/auth_service.dart';
import 'package:ashadeep/core/models/user.dart';
import 'package:ashadeep/core/theme/theme_manager.dart';
import 'package:ashadeep/core/widgets/app_empty_card.dart';
import 'package:ashadeep/core/widgets/app_shell.dart';
import 'package:ashadeep/core/widgets/portal_cutout_bottom_bar.dart';
import 'package:ashadeep/core/widgets/responsive_web_frame.dart';
import 'package:ashadeep/features/admin/screens/dashboard_screen.dart';
import 'package:ashadeep/features/auth/screens/force_change_password_screen.dart';
import 'package:ashadeep/features/parent/screens/parent_ward_details_screen.dart';
import 'package:ashadeep/features/student/screens/student_dashboard_screen.dart';
import 'package:ashadeep/features/teacher/screens/teacher_dashboard_screen.dart';
import 'package:ashadeep/features/auth/screens/login_screen.dart';

void _expectNoException(WidgetTester tester) {
  final err = tester.takeException();
  expect(
    err,
    isNull,
    reason: err is FlutterError ? err.toStringDeep() : err?.toString(),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    AuthService.currentSessionUser = null;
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
        expect(find.text('GIÁO DỤC ĐẠI VIỆT'), findsOneWidget);
        expect(find.text('Cổng Thông Tin 2026'), findsNothing);
        _expectNoException(tester);
      },
    );

    testWidgets(
      'LoginScreen renders Web Portal Landing layout without overflow on Desktop (1440x900)',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 900);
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

        expect(find.text('GIÁO DỤC ĐẠI VIỆT'), findsOneWidget);
        expect(find.text('Cổng Thông Tin 2026'), findsOneWidget);
        expect(find.text('Học trực tuyến & Tại lớp'), findsOneWidget);
        expect(find.text('Phân hệ & Chương trình Nổi bật'), findsOneWidget);
        expect(find.text('Sự kiện & Hoạt động Nhà trường'), findsOneWidget);
        expect(find.text('Tin tức & Góc học tập'), findsOneWidget);
        expect(find.text('Nhận bản tin trường học'), findsOneWidget);
        expect(
          find.byKey(const Key('floating_support_trigger')),
          findsOneWidget,
        );

        // Bấm ĐĂNG NHẬP trên Hero -> mở Modal Đăng nhập
        await tester.tap(find.text('ĐĂNG NHẬP'));
        await tester.pumpAndSettle();
        expect(find.text('Đăng nhập'), findsNWidgets(2));
        expect(find.text('Chạm để điền nhanh tài khoản Demo:'), findsOneWidget);
        await tester.tap(find.byTooltip('Đóng'));
        await tester.pumpAndSettle();

        // Kiểm tra nút điều hướng Header cuộn mượt tới các section
        for (final navLabel in const [
          'Chương trình',
          'Tư vấn',
          'Sự kiện',
          'Tin tức',
          'Liên hệ',
        ]) {
          // Header nav đứng trước các tiêu đề section trùng tên ở dưới trang.
          final navFinder = find.text(navLabel).first;
          await tester.ensureVisible(navFinder);
          await tester.tap(navFinder);
          await tester.pumpAndSettle();
        }

        // Kiểm tra gửi form Tư vấn phía client (không tràn layout)
        final consultBtn = find.text('GỬI YÊU CẦU');
        await Scrollable.ensureVisible(
          tester.element(consultBtn),
          alignment: 0.35,
        );
        await tester.pumpAndSettle();
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Họ và tên phụ huynh / học sinh'),
          'Nguyễn Văn An',
        );
        await tester.tap(consultBtn);
        await tester.pumpAndSettle();
        expect(
          find.textContaining('Đã tiếp nhận thông tin tư vấn'),
          findsOneWidget,
        );

        // Kiểm tra liên kết Hướng dẫn đăng nhập & OTP
        final guideLink = find.text('Hướng dẫn đăng nhập & OTP');
        await Scrollable.ensureVisible(
          tester.element(guideLink),
          alignment: 0.35,
        );
        await tester.pumpAndSettle();
        await tester.tap(guideLink);
        await tester.pumpAndSettle();
        expect(find.text('Hướng dẫn đăng nhập & Hỗ trợ'), findsOneWidget);
        await tester.tap(find.text('Đóng'));
        await tester.pumpAndSettle();

        _expectNoException(tester);
      },
    );

    testWidgets(
      'LoginScreen Modal handles inline error, Dark Mode close icon, resize 1440->360 safely and Demo submit',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          ChangeNotifierProvider(
            create: (_) => ThemeManager(),
            child: MaterialApp(
              themeMode: ThemeMode.dark,
              darkTheme: ThemeData.dark(),
              home: const LoginScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // 1. Bấm thẻ Phụ huynh -> mở Modal có badge 'Cổng Phụ huynh' & nút Đóng rõ nét trong Dark Mode
        final parentCard = find.text('Phụ huynh & Gia đình');
        await Scrollable.ensureVisible(
          tester.element(parentCard),
          alignment: 0.35,
        );
        await tester.pumpAndSettle();
        await tester.tap(parentCard);
        await tester.pumpAndSettle();
        expect(find.text('Cổng Phụ huynh'), findsOneWidget);
        final closeBtn = tester.widget<IconButton>(
          find.widgetWithIcon(IconButton, Icons.close_rounded),
        );
        expect(closeBtn.color, isNotNull);

        // 2. Sai mật khẩu trong Modal -> hiện Inline Error Banner ngay trong Modal
        await tester.tap(find.text('HS Cấp 1'));
        await tester.pumpAndSettle();
        await tester.enterText(
          find
              .descendant(
                of: find.byType(Dialog),
                matching: find.byType(TextFormField),
              )
              .at(1),
          'wrongpass',
        );
        await tester.ensureVisible(find.text('Đăng nhập').last);
        await tester.tap(find.text('Đăng nhập').last);
        await tester.pumpAndSettle();
        expect(
          find.text('Tài khoản hoặc mật khẩu không chính xác.'),
          findsOneWidget,
        );

        // 3. Resize xuống 360x780 khi Modal đang mở -> tự đóng Modal, giữ 'student01', không trùng GlobalKey
        tester.view.physicalSize = const Size(360, 780);
        await tester.pumpAndSettle();
        expect(find.byType(Dialog), findsNothing);
        expect(find.text('student01'), findsOneWidget);
        _expectNoException(tester);

        // 4. Trở lại Desktop 1440x900, chọn HS Cấp 1 và submit thành công -> đóng Modal và vào StudentDashboardScreen
        tester.view.physicalSize = const Size(1440, 900);
        await tester.pumpAndSettle();
        final heroLoginBtn = find.text('ĐĂNG NHẬP');
        await Scrollable.ensureVisible(
          tester.element(heroLoginBtn),
          alignment: 0.35,
        );
        await tester.pumpAndSettle();
        await tester.tap(heroLoginBtn);
        await tester.pumpAndSettle();
        await tester.tap(find.text('HS Cấp 1'));
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.text('Đăng nhập').last);
        await tester.tap(find.text('Đăng nhập').last);
        await tester.pumpAndSettle();

        // Splash sau đăng nhập mới hiển thị gate; bấm Bỏ qua để vào dashboard.
        expect(find.byType(Dialog), findsNothing);
        final skipFinder = find.text('Bỏ qua');
        expect(skipFinder, findsOneWidget);
        await tester.tapAt(tester.getCenter(skipFinder));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pumpAndSettle();

        expect(find.byType(StudentDashboardScreen), findsOneWidget);
        _expectNoException(tester);
      },
    );

    testWidgets(
      'WebPortalLanding triggers scroll reveal, mouse hover and respects reduced motion cleanly',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 900);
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

        // Ảnh nền Hero giữ nguyên cố định khi cuộn trong khi chữ Hero và Section 2 trượt lên
        final heroBackdropFinder = find.byWidgetPredicate((widget) {
          if (widget is! Image) return false;
          final provider = widget.image is ResizeImage
              ? (widget.image as ResizeImage).imageProvider
              : widget.image;
          return provider is AssetImage &&
              provider.assetName == 'images/bg_library.jpg';
        });
        expect(heroBackdropFinder, findsOneWidget);
        expect(
          tester.widget<Image>(heroBackdropFinder).image,
          isA<ResizeImage>().having((r) => r.width, 'width', 1920),
        );

        // Kiểm tra các ảnh banner/card dùng lại (bg_campus, bg_hallway) thống nhất cùng cacheWidth=1080
        // để tránh 2 khóa ResizeImage khác nhau, còn ảnh card riêng dùng cacheWidth=640.
        final sharedCampusFinder = find.byWidgetPredicate((widget) {
          if (widget is! Image) return false;
          final img = widget.image;
          return img is ResizeImage &&
              img.imageProvider is AssetImage &&
              (img.imageProvider as AssetImage).assetName ==
                  'images/bg_campus.jpg' &&
              img.width == 1080;
        });
        expect(sharedCampusFinder, findsNWidgets(2));
        final sharedHallwayFinder = find.byWidgetPredicate((widget) {
          if (widget is! Image) return false;
          final img = widget.image;
          return img is ResizeImage &&
              img.imageProvider is AssetImage &&
              (img.imageProvider as AssetImage).assetName ==
                  'images/bg_hallway.jpg' &&
              img.width == 1080;
        });
        expect(sharedHallwayFinder, findsNWidgets(2));
        final duplicateSharedKeyFinder = find.byWidgetPredicate((widget) {
          if (widget is! Image) return false;
          final img = widget.image;
          if (img is! ResizeImage || img.imageProvider is! AssetImage) {
            return false;
          }
          final name = (img.imageProvider as AssetImage).assetName;
          return (name == 'images/bg_campus.jpg' ||
                  name == 'images/bg_hallway.jpg') &&
              img.width != 1080;
        });
        expect(duplicateSharedKeyFinder, findsNothing);
        final cachedCardFinder = find.byWidgetPredicate((widget) {
          if (widget is! Image) return false;
          final img = widget.image;
          return img is ResizeImage &&
              img.imageProvider is AssetImage &&
              (img.imageProvider as AssetImage).assetName ==
                  'images/bg_study_desk.jpg' &&
              img.width == 640;
        });
        expect(cachedCardFinder, findsAtLeastNWidgets(1));

        final initialHeroImgTop = tester.getTopLeft(heroBackdropFinder).dy;
        final initialHeroTitleTop = tester
            .getTopLeft(find.text('Cổng Thông Tin 2026'))
            .dy;
        final initialAboutTop = tester
            .getTopLeft(find.text('Học trực tuyến & Tại lớp'))
            .dy;

        await tester.drag(
          find.byType(SingleChildScrollView),
          const Offset(0, -240),
        );
        await tester.pumpAndSettle();

        expect(
          tester.getTopLeft(heroBackdropFinder).dy,
          equals(initialHeroImgTop),
        );
        expect(
          tester.getTopLeft(find.text('Cổng Thông Tin 2026')).dy,
          lessThan(initialHeroTitleTop),
        );
        expect(
          tester.getTopLeft(find.text('Học trực tuyến & Tại lớp')).dy,
          lessThan(initialAboutTop),
        );

        // Cuộn xuống sâu -> kích hoạt Sticky Header & ScrollReveal cho các section dưới
        final newsCardTitle = find.text(
          'Xây dựng thói quen tự học hiệu quả tại nhà',
        );
        await tester.ensureVisible(newsCardTitle);
        await tester.pumpAndSettle();

        final newsFade = tester.widget<FadeTransition>(
          find
              .ancestor(
                of: newsCardTitle,
                matching: find.byType(FadeTransition),
              )
              .first,
        );
        expect(newsFade.opacity.value, equals(1.0));

        // Giả lập hover chuột qua thẻ Tổng quan
        final studentCard = find.text('Hồ sơ Học sinh');
        await Scrollable.ensureVisible(
          tester.element(studentCard),
          alignment: 0.35,
        );
        await tester.pumpAndSettle();
        final gesture = await tester.createGesture(
          kind: PointerDeviceKind.mouse,
        );
        await gesture.addPointer(location: Offset.zero);
        addTearDown(gesture.removePointer);
        await gesture.moveTo(tester.getCenter(studentCard));
        await tester.pumpAndSettle();
        _expectNoException(tester);

        // Chế độ giảm chuyển động (disableAnimations: true) hiển thị trực tiếp không trễ
        await tester.pumpWidget(
          ChangeNotifierProvider(
            create: (_) => ThemeManager(),
            child: MaterialApp(
              home: Builder(
                builder: (ctx) => MediaQuery(
                  data: MediaQuery.of(ctx).copyWith(disableAnimations: true),
                  child: const LoginScreen(),
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        expect(find.text('Cổng Thông Tin 2026'), findsOneWidget);
        _expectNoException(tester);
      },
    );

    testWidgets(
      'LoginScreen adapts cleanly at Laptop width (1024x768) and supports Demo chip autofill',
      (tester) async {
        tester.view.physicalSize = const Size(1024, 768);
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

        expect(find.text('GIÁO DỤC ĐẠI VIỆT'), findsOneWidget);
        final studentCard = find.text('Hồ sơ Học sinh');
        await Scrollable.ensureVisible(
          tester.element(studentCard),
          alignment: 0.35,
        );
        await tester.pumpAndSettle();
        await tester.tap(studentCard);
        await tester.pumpAndSettle();

        await tester.tap(find.text('HS Cấp 1'));
        await tester.pumpAndSettle();
        expect(find.text('student01'), findsOneWidget);
        _expectNoException(tester);
      },
    );

    testWidgets(
      'WebPortalLanding stays overflow-free at 960x800 (with textScale 1.15) and 1920x1080 with equal feature cards',
      (tester) async {
        tester.view.physicalSize = const Size(960, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          ChangeNotifierProvider(
            create: (_) => ThemeManager(),
            child: MaterialApp(
              home: Builder(
                builder: (ctx) => MediaQuery(
                  data: MediaQuery.of(
                    ctx,
                  ).copyWith(textScaler: const TextScaler.linear(1.15)),
                  child: const LoginScreen(),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // 1. 3 thẻ tính năng bằng chiều cao nhau nhờ IntrinsicHeight
        final card1Height = tester
            .getSize(
              find
                  .ancestor(
                    of: find.text('Học trực tuyến & Tại lớp'),
                    matching: find.byType(InkWell),
                  )
                  .first,
            )
            .height;
        final card2Height = tester
            .getSize(
              find
                  .ancestor(
                    of: find.text('Quản lý & Giảng dạy số'),
                    matching: find.byType(InkWell),
                  )
                  .first,
            )
            .height;
        final card3Height = tester
            .getSize(
              find
                  .ancestor(
                    of: find.text('Thư viện & Kết nối gia đình'),
                    matching: find.byType(InkWell),
                  )
                  .first,
            )
            .height;
        expect(card1Height, equals(card2Height));
        expect(card2Height, equals(card3Height));

        // 2. Cuộn xuống Footer ở 960x800 với textScale 1.15 -> 4 cột link + email + bản quyền không tràn
        await Scrollable.ensureVisible(
          tester.element(find.text('lienhe@daiviet.edu.vn').last),
          alignment: 0.3,
        );
        await tester.pumpAndSettle();
        _expectNoException(tester);

        // 3. Mở rộng lên Wide Desktop 1920x1080 -> Footer 5 cột 1 hàng không tràn
        tester.view.physicalSize = const Size(1920, 1080);
        await tester.pumpAndSettle();
        _expectNoException(tester);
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
        _expectNoException(tester);

        // Desktop 1280x800
        tester.view.physicalSize = const Size(1280, 800);
        await tester.pumpAndSettle();

        grid = tester.widget<GridView>(find.byType(GridView));
        expect(
          (grid.gridDelegate as SliverGridDelegateWithFixedCrossAxisCount)
              .crossAxisCount,
          equals(4),
        );
        _expectNoException(tester);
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
        _expectNoException(tester);

        // Desktop 1280x800
        tester.view.physicalSize = const Size(1280, 800);
        await tester.pumpAndSettle();

        grid = tester.widget<GridView>(find.byType(GridView));
        expect(
          (grid.gridDelegate as SliverGridDelegateWithFixedCrossAxisCount)
              .crossAxisCount,
          equals(4),
        );
        _expectNoException(tester);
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
        expect(find.text('Lịch học hôm nay'), findsOneWidget);
        expect(find.byKey(const Key('app_shell_desktop_nav')), findsOneWidget);
        expect(find.byType(NavigationRail), findsNothing);
        expect(find.byType(PortalCutoutBottomBar), findsNothing);
        expect(find.text('TỦ SÁCH & HỌC LIỆU'), findsOneWidget);

        // Giả lập Web Desktop Pinned Sidebar: kiểm tra Thông tin lớp học & Bảng điểm chi tiết nằm ở Sidebar trái
        ResponsiveWebFrame.debugOverrideWebPinnedSidebar = true;
        addTearDown(
          () => ResponsiveWebFrame.debugOverrideWebPinnedSidebar = null,
        );
        tester.view.physicalSize = const Size(1440, 900);
        await tester.pumpAndSettle();
        // Web ≥ 1200px dùng cùng CollapsiblePortalSidebar với Giáo viên.
        final studentSidebar = find.byKey(const Key('student_pinned_sidebar'));
        expect(studentSidebar, findsOneWidget);
        expect(find.byKey(const Key('app_shell_pinned_sidebar')), findsNothing);
        expect(
          find.descendant(
            of: studentSidebar,
            matching: find.text('Bảng điểm'),
          ),
          findsOneWidget,
        );
        ResponsiveWebFrame.debugOverrideWebPinnedSidebar = null;

        // Chuyển Hero tab sang Sách mới
        await tester.tap(find.text('Sách mới'));
        await tester.pumpAndSettle();
        expect(find.text('Mở tủ sách'), findsOneWidget);
        _expectNoException(tester);

        tester.view.physicalSize = const Size(360, 780);
        await tester.pumpAndSettle();
        expect(find.byType(PortalCutoutBottomBar), findsOneWidget);
        expect(find.byKey(const Key('app_shell_desktop_nav')), findsNothing);
        expect(find.byType(NavigationRail), findsNothing);
        _expectNoException(tester);
      },
    );

    testWidgets(
      'TeacherDashboardScreen switches BottomNavigationBar (360x780) to Desktop Top Nav (1280x800)',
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

        expect(
          find.byKey(const Key('teacher_desktop_top_nav')),
          findsOneWidget,
        );
        expect(find.byKey(const Key('teacher_pinned_sidebar')), findsOneWidget);
        expect(find.byType(NavigationRail), findsNothing);
        expect(find.byType(PortalCutoutBottomBar), findsNothing);
        _expectNoException(tester);

        tester.view.physicalSize = const Size(360, 780);
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('teacher_pinned_sidebar')), findsNothing);
        expect(find.byType(PortalCutoutBottomBar), findsOneWidget);
        expect(find.byKey(const Key('teacher_desktop_top_nav')), findsNothing);
        expect(find.byType(NavigationRail), findsNothing);
        _expectNoException(tester);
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
        _expectNoException(tester);
      },
    );

    testWidgets(
      'Wide Desktop (1920x1080) renders full-width Scaffold and 3-col Teacher Grid without outer boxing',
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
        // 1920 - 220 sidebar dock bên trái; shell vẫn tràn viewport, không có
        // outer boxing thừa ngoài sidebar (xem QA.md ghi nhận baseline).
        expect(scaffoldSize.width, equals(1700.0));

        final grid = tester.widget<GridView>(find.byType(GridView).first);
        // 6 thẻ thao tác nhanh được chia đều 3+3 ở desktop rộng.
        expect(
          (grid.gridDelegate as SliverGridDelegateWithFixedCrossAxisCount)
              .crossAxisCount,
          equals(3),
        );
        _expectNoException(tester);
      },
    );

    testWidgets(
      'TC-SHELL-01: Student shell switches at 959/960 and keeps the menu affordance',
      (tester) async {
        tester.view.physicalSize = const Size(959, 800);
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

        expect(find.byType(PortalCutoutBottomBar), findsOneWidget);
        expect(find.byKey(const Key('app_shell_desktop_nav')), findsNothing);
        expect(find.byType(NavigationRail), findsNothing);
        expect(find.byIcon(Icons.menu), findsOneWidget);
        expect(find.byType(AppBar), findsNothing);

        tester.view.physicalSize = const Size(960, 800);
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('app_shell_desktop_nav')), findsOneWidget);
        expect(find.byType(NavigationRail), findsNothing);
        expect(find.byType(PortalCutoutBottomBar), findsNothing);
        expect(find.byIcon(Icons.menu), findsOneWidget);
        _expectNoException(tester);
      },
    );

    testWidgets(
      'TC-SHELL-02: Admin shell switches at 959/960 without bottom navigation',
      (tester) async {
        tester.view.physicalSize = const Size(959, 800);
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

        expect(find.byKey(const Key('app_shell_desktop_nav')), findsNothing);
        expect(find.byType(NavigationRail), findsNothing);
        expect(find.byType(PortalCutoutBottomBar), findsNothing);
        expect(find.byIcon(Icons.menu), findsOneWidget);
        expect(find.byType(AppBar), findsNothing);

        tester.view.physicalSize = const Size(960, 800);
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('app_shell_desktop_nav')), findsOneWidget);
        expect(find.byType(NavigationRail), findsNothing);
        expect(find.byType(PortalCutoutBottomBar), findsNothing);
        expect(find.byIcon(Icons.menu), findsOneWidget);
        _expectNoException(tester);
      },
    );

    testWidgets('TC-SHELL-05: Teacher shell uses bottom navigation at 959', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(959, 800);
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

      expect(find.byType(PortalCutoutBottomBar), findsOneWidget);
      expect(find.byKey(const Key('teacher_desktop_top_nav')), findsNothing);
      expect(find.byType(NavigationRail), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('TC-SHELL-06: Teacher shell uses horizontal top nav at 960', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(960, 800);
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

      expect(find.byKey(const Key('teacher_desktop_top_nav')), findsOneWidget);
      // Top nav teacher cố ý cao 60px (khác nav 50px của AppShell) — QA.md.
      expect(
        tester.getSize(find.byKey(const Key('teacher_desktop_top_nav'))).height,
        equals(60.0),
      );
      expect(find.byType(NavigationRail), findsNothing);
      expect(find.byType(PortalCutoutBottomBar), findsNothing);
      expect(tester.takeException(), isNull);
    });

    test(
      'TC-SHELL-07: AppShell declares the 1440px content cap for web desktop',
      () {
        // Cap chỉ áp dụng khi kIsWeb = true (không thể giả lập trong widget test).
        // Test này khoá hằng số contract; runtime web được đo ở QA CDP 1920.
        expect(AppShell.desktopContentMaxWidth, equals(1440.0));
      },
    );

    testWidgets(
      'TC-SHELL-08: Shell background stays full viewport at 1920x1080',
      (tester) async {
        tester.view.physicalSize = const Size(1920, 1080);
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

        final adminSidebarAt1920 = find.byKey(const Key('admin_pinned_sidebar'));
        expect(adminSidebarAt1920, findsOneWidget);
        expect(
          tester.getSize(adminSidebarAt1920).width +
              tester.getSize(find.byType(Scaffold).first).width,
          equals(1920.0),
        );
        _expectNoException(tester);
      },
    );

    testWidgets(
      'TC-PORTAL-QA-01: StudentDesktopPortalHome handles 960x800 narrow desktop, empty search state, back-to-top and Dark Mode cleanly',
      (tester) async {
        // 1. Màn Desktop tối thiểu 960x800 -> không tràn khung hình
        tester.view.physicalSize = const Size(960, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(
          () => ResponsiveWebFrame.debugOverrideWebPinnedSidebar = null,
        );

        await tester.pumpWidget(
          ChangeNotifierProvider(
            create: (_) => ThemeManager(),
            child: const MaterialApp(home: StudentDashboardScreen()),
          ),
        );
        await tester.pumpAndSettle();
        _expectNoException(tester);

        // 2. Ở 1280x800, kiểm tra Header 72px + Search 42px + Nav 50px + hover feed.
        // Linux VM không có kIsWeb -> bật override để exercise đúng web pinned header.
        tester.view.physicalSize = const Size(1280, 800);
        ResponsiveWebFrame.debugOverrideWebPinnedSidebar = true;
        await tester.pumpAndSettle();

        expect(find.text('CỔNG HỌC SINH'), findsOneWidget);
        expect(find.byIcon(Icons.home_rounded), findsOneWidget);
        expect(
          find.byKey(const Key('app_shell_desktop_backdrop')),
          findsOneWidget,
        );
        expect(
          tester
              .getSize(find.byKey(const Key('app_shell_header_search')))
              .height,
          equals(42.0),
        );
        expect(
          tester.getSize(find.byKey(const Key('app_shell_desktop_nav'))).height,
          equals(50.0),
        );
        expect(find.textContaining('HK I'), findsOneWidget);

        final promoFinder = find.byKey(const Key('portal_promo_rect_banner'));
        expect(promoFinder, findsOneWidget);
        final promoBox = tester.widget<Container>(promoFinder);
        expect(
          (promoBox.decoration as BoxDecoration).borderRadius,
          equals(BorderRadius.zero),
        );

        final viewMoreHeight = tester
            .getSize(
              find
                  .ancestor(
                    of: find.text('Xem thêm').first,
                    matching: find.byType(OutlinedButton),
                  )
                  .first,
            )
            .height;
        expect(viewMoreHeight, greaterThanOrEqualTo(36.0));

        // Kiểm tra hiệu ứng hover chuột trên tab điều hướng, dòng feed và thẻ sách
        final mouse = TestPointer(1, PointerDeviceKind.mouse);
        await tester.sendEventToBinding(
          mouse.hover(tester.getCenter(find.text('Lịch học'))),
        );
        await tester.pumpAndSettle();

        final feedColumn = find.text('Lịch học hôm nay');
        expect(feedColumn, findsOneWidget);
        final xemThemPos = tester.getCenter(find.text('Xem thêm').first);
        await tester.sendEventToBinding(
          mouse.hover(Offset(xemThemPos.dx - 40, xemThemPos.dy - 70)),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Lịch học'));
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byType(TextField).first,
          'khong_ton_tai_xyz',
        );
        await tester.pumpAndSettle();

        expect(
          find.text('Đang lọc kết quả cho "khong_ton_tai_xyz"'),
          findsOneWidget,
        );
        expect(find.byType(AppEmptyCard), findsWidgets);
        _expectNoException(tester);

        // 3. Thu hẹp về 960x800 khi 3 cột đang hiển thị AppEmptyCard -> tự ẩn context pill, không tràn ngang
        // (tắt override để dùng shell desktop thường ở breakpoint thấp).
        ResponsiveWebFrame.debugOverrideWebPinnedSidebar = false;
        tester.view.physicalSize = const Size(960, 800);
        await tester.pumpAndSettle();
        expect(find.textContaining('HK I'), findsNothing);
        _expectNoException(tester);

        // 4. Bấm Xóa lọc và cuộn sâu kiểm tra nút Back-to-top
        await tester.ensureVisible(find.text('Xóa lọc'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Xóa lọc'));
        await tester.pumpAndSettle();
        expect(
          find.text('Đang lọc kết quả cho "khong_ton_tai_xyz"'),
          findsNothing,
        );

        final verticalScroller = find.byWidgetPredicate(
          (w) =>
              w is SingleChildScrollView && w.scrollDirection == Axis.vertical,
        );
        await tester.drag(verticalScroller.first, const Offset(0, -700));
        await tester.pumpAndSettle();

        final backToTopIcon = find.byIcon(Icons.arrow_upward_rounded);
        expect(backToTopIcon, findsOneWidget);
        await tester.tap(backToTopIcon);
        await tester.pumpAndSettle();
        expect(
          tester
              .getTopLeft(find.byKey(const Key('portal_promo_rect_banner')))
              .dy,
          lessThan(280.0),
        );
        _expectNoException(tester);

        // 5. Kiểm tra Dark Mode ở 1280x800
        tester.view.physicalSize = const Size(1280, 800);
        await tester.pumpWidget(
          ChangeNotifierProvider(
            create: (_) => ThemeManager(),
            child: MaterialApp(
              themeMode: ThemeMode.dark,
              darkTheme: ThemeData.dark(),
              home: const StudentDashboardScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Lịch học hôm nay'), findsOneWidget);
        expect(
          find.byKey(const Key('app_shell_desktop_backdrop')),
          findsOneWidget,
        );

        // Mobile breakpoint hides the Desktop-only 2-layer paper backdrop.
        tester.view.physicalSize = const Size(360, 780);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('app_shell_desktop_backdrop')),
          findsNothing,
        );
        _expectNoException(tester);
      },
    );

    testWidgets(
      'TC-WEB-3COL-01 Web 3-column layout pins left sidebar & right promo banner without popping dashboard',
      (tester) async {
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          ResponsiveWebFrame.debugOverrideWebPinnedSidebar = null;
          ResponsiveWebFrame.debugOverrideWebRightBanner = null;
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        ResponsiveWebFrame.debugOverrideWebPinnedSidebar = true;
        ResponsiveWebFrame.debugOverrideWebRightBanner = false;

        // 0. 1280x800: Pinned 256px left sidebar, single-row 108px header, no duplicate Đăng xuất.
        tester.view.physicalSize = const Size(1280, 800);
        await tester.pumpWidget(
          ChangeNotifierProvider(
            create: (_) => ThemeManager(),
            child: const MaterialApp(home: StudentDashboardScreen()),
          ),
        );
        await tester.pumpAndSettle();
        _expectNoException(tester);

        final sidebarFinder = find.byKey(const Key('student_pinned_sidebar'));
        final rightBannerFinder = find.byKey(
          const Key('student_web_right_ad_banner'),
        );
        final desktopNavFinder = find.byKey(const Key('app_shell_desktop_nav'));
        expect(sidebarFinder, findsOneWidget);
        expect(rightBannerFinder, findsNothing);
        expect(tester.getSize(sidebarFinder).width, 220.0);
        expect(tester.getTopLeft(sidebarFinder).dy, 72.0);
        expect(tester.getSize(sidebarFinder).height, 728.0);
        expect(tester.getTopLeft(desktopNavFinder).dy, 84.0);
        expect(find.byKey(const Key('app_shell_brand_emblem')), findsOneWidget);
        expect(find.byKey(const Key('app_shell_header_bell')), findsOneWidget);
        expect(
          find.byKey(const Key('shortcut_timetable_illustration')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('shortcut_books_illustration')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('shortcut_marks_illustration')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('portal_bronze_drum_watermark')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: sidebarFinder, matching: find.text('Trang chủ')),
          findsOneWidget,
        );
        expect(find.text('Đăng xuất'), findsNothing);
        expect(
          find.descendant(
            of: sidebarFinder,
            matching: find.text('Đăng xuất tài khoản'),
          ),
          findsOneWidget,
        );
        expect(find.byIcon(Icons.menu), findsNothing);
        expect(find.text('Tiện ích & Hỗ trợ'), findsNothing);
        final headerIdentityFinder = find.byKey(
          const Key('app_shell_header_identity_card'),
        );
        expect(headerIdentityFinder, findsOneWidget);
        expect(
          find.descendant(
            of: headerIdentityFinder,
            matching: find.byIcon(Icons.face),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: headerIdentityFinder,
            matching: find.textContaining('Mã HS:'),
          ),
          findsOneWidget,
        );

        // 1. 1440x900: Left 256px sidebar + aligned NavBar/Portal + Right 196px banner + 3-col books.
        ResponsiveWebFrame.debugOverrideWebRightBanner = true;
        tester.view.physicalSize = const Size(1440, 900);
        await tester.pumpAndSettle();
        _expectNoException(tester);

        expect(sidebarFinder, findsOneWidget);
        expect(rightBannerFinder, findsOneWidget);
        expect(tester.getSize(sidebarFinder).width, 220.0);
        expect(tester.getSize(sidebarFinder).height, 828.0);
        expect(tester.getTopLeft(sidebarFinder).dx, 0.0);
        expect(tester.getTopLeft(sidebarFinder).dy, 72.0);
        expect(
          tester.getTopLeft(sidebarFinder).dy,
          equals(tester.getTopLeft(rightBannerFinder).dy),
        );
        expect(
          tester.getSize(rightBannerFinder).height,
          equals(tester.getSize(sidebarFinder).height),
        );
        final rightCardFinder = find.byKey(
          const Key('student_web_right_ad_card'),
        );
        final leftCardFinder = find
            .descendant(of: sidebarFinder, matching: find.byType(DecoratedBox))
            .first;
        expect(tester.getTopLeft(leftCardFinder).dy, 84.0);
        expect(tester.getTopLeft(rightCardFinder).dy, 84.0);
        expect(
          tester.getSize(rightCardFinder).height,
          equals(tester.getSize(leftCardFinder).height),
        );
        expect(
          tester.getBottomLeft(rightCardFinder).dy,
          equals(tester.getBottomLeft(leftCardFinder).dy),
        );
        expect(tester.getSize(rightBannerFinder).width, 196.0);
        expect(find.text('KHUYẾN HỌC 2026–2027'), findsOneWidget);
        expect(
          find.descendant(
            of: rightBannerFinder,
            matching: find.byIcon(Icons.check_rounded),
          ),
          findsNWidgets(2),
        );
        expect(find.text('Mở Thư viện SGK →'), findsOneWidget);
        expect(find.text('Lịch học hôm nay'), findsOneWidget);

        // Right promo CTA stays closely grouped below the checklist instead of stretching to bottom edge.
        final lastChecklistBottom = tester
            .getBottomLeft(find.text('Đồng bộ lịch & bài tập'))
            .dy;
        final ctaTop = tester
            .getTopLeft(find.byKey(const Key('student_web_right_ad_cta')))
            .dy;
        expect(ctaTop - lastChecklistBottom, inInclusiveRange(12.0, 48.0));

        // 1440x900 3-col restores PortalPaperBackdrop by default and switches cleanly to school image presets.
        expect(find.byType(PortalPaperBackdrop), findsOneWidget);
        final tm = Provider.of<ThemeManager>(
          tester.element(find.byType(StudentDashboardScreen)),
          listen: false,
        );
        await tm.setBackgroundImage('images/bg_campus.jpg');
        await tester.pumpAndSettle();
        _expectNoException(tester);
        expect(find.byType(PortalPaperBackdrop), findsNothing);
        await tm.setBackgroundImage(ThemeManager.paperBackdropKey);
        await tester.pumpAndSettle();
        _expectNoException(tester);
        expect(find.byType(PortalPaperBackdrop), findsOneWidget);

        // Floating support trigger & menu at 1440x900 (196px right column) fit strictly inside right column bounds.
        final compactTrigger = find.byKey(
          const Key('floating_support_trigger'),
        );
        expect(
          tester.getSize(compactTrigger).height,
          greaterThanOrEqualTo(52.0),
        );
        expect(
          tester.getTopLeft(compactTrigger).dx,
          greaterThanOrEqualTo(tester.getTopLeft(rightBannerFinder).dx),
        );
        await tester.tap(compactTrigger);
        await tester.pumpAndSettle();
        _expectNoException(tester);
        final floatingMenu = find.byKey(const Key('floating_support_menu'));
        expect(floatingMenu, findsOneWidget);
        expect(
          tester.getTopLeft(floatingMenu).dx,
          greaterThanOrEqualTo(tester.getTopLeft(rightBannerFinder).dx),
        );
        expect(
          tester.getTopRight(floatingMenu).dx,
          lessThanOrEqualTo(tester.getTopRight(rightBannerFinder).dx),
        );
        await tester.tap(compactTrigger);
        await tester.pumpAndSettle();
        expect(floatingMenu, findsNothing);

        // All 3 shortcut cards align cleanly with identical height and bottom baseline.
        final scTimetable = find.byKey(const Key('shortcut_card_timetable'));
        final scBooks = find.byKey(const Key('shortcut_card_books'));
        final scMarks = find.byKey(const Key('shortcut_card_marks'));
        expect(scTimetable, findsOneWidget);
        expect(scBooks, findsOneWidget);
        expect(scMarks, findsOneWidget);
        expect(
          tester.getSize(scMarks).height,
          moreOrLessEquals(tester.getSize(scTimetable).height, epsilon: 0.5),
        );
        expect(
          tester.getSize(scBooks).height,
          moreOrLessEquals(tester.getSize(scTimetable).height, epsilon: 0.5),
        );
        expect(
          tester.getBottomLeft(scMarks).dy,
          moreOrLessEquals(tester.getBottomLeft(scTimetable).dy, epsilon: 0.5),
        );

        // Full-width top Header (72px) spans 0..viewportWidth, while NavBar + Portal Card share left/right edges.
        final headerInnerFinder = find.byKey(
          const Key('app_shell_desktop_header_inner'),
        );
        final portalCardFinder = find.byKey(
          const Key('student_desktop_portal_card'),
        );
        expect(headerInnerFinder, findsOneWidget);
        expect(portalCardFinder, findsOneWidget);
        expect(
          find.descendant(
            of: headerInnerFinder,
            matching: headerIdentityFinder,
          ),
          findsOneWidget,
        );
        // Hero Cấp 2/3 trên Desktop hiển thị rõ badge Lớp & Mã HS
        expect(
          find.descendant(
            of: portalCardFinder,
            matching: find.textContaining('Mã HS:'),
          ),
          findsAtLeastNWidgets(1),
        );
        expect(tester.getTopLeft(headerInnerFinder).dx, 0.0);
        expect(tester.getSize(headerInnerFinder).width, 1440.0);
        expect(tester.getSize(headerInnerFinder).height, 72.0);
        expect(tester.getTopLeft(desktopNavFinder).dy, 84.0);
        expect(
          tester.getTopLeft(desktopNavFinder).dx,
          moreOrLessEquals(
            tester.getTopLeft(portalCardFinder).dx,
            epsilon: 0.5,
          ),
        );
        expect(
          tester.getTopRight(desktopNavFinder).dx,
          moreOrLessEquals(
            tester.getTopRight(portalCardFinder).dx,
            epsilon: 0.5,
          ),
        );

        // Tủ sách & Học liệu renders all 3 books on 1 row (same dy) at 1440px.
        final bookCardsFinder = find.descendant(
          of: find.byKey(const Key('student_desktop_book_wrap')),
          matching: find.byType(InkWell),
        );
        expect(bookCardsFinder, findsNWidgets(3));
        final firstBookDy = tester.getTopLeft(bookCardsFinder.at(0)).dy;
        expect(
          tester.getTopLeft(bookCardsFinder.at(1)).dy,
          moreOrLessEquals(firstBookDy, epsilon: 0.5),
        );
        expect(
          tester.getTopLeft(bookCardsFinder.at(2)).dy,
          moreOrLessEquals(firstBookDy, epsilon: 0.5),
        );

        // 2. 1920x1080: Right banner expands to 248px, Header stays full-width, Nav/Portal align cleanly.
        tester.view.physicalSize = const Size(1920, 1080);
        await tester.pumpAndSettle();
        _expectNoException(tester);
        expect(tester.getSize(sidebarFinder).width, 220.0);
        expect(tester.getTopLeft(sidebarFinder).dy, 72.0);
        expect(tester.getSize(sidebarFinder).height, 1008.0);
        expect(
          tester.getTopLeft(sidebarFinder).dy,
          equals(tester.getTopLeft(rightBannerFinder).dy),
        );
        expect(
          tester.getSize(rightBannerFinder).height,
          equals(tester.getSize(sidebarFinder).height),
        );
        expect(
          tester.getBottomLeft(rightCardFinder).dy,
          equals(tester.getBottomLeft(leftCardFinder).dy),
        );
        expect(tester.getSize(rightBannerFinder).width, 248.0);
        expect(tester.getTopLeft(headerInnerFinder).dx, 0.0);
        expect(tester.getSize(headerInnerFinder).width, 1920.0);
        expect(tester.getSize(headerInnerFinder).height, 72.0);
        expect(
          tester.getTopLeft(desktopNavFinder).dx,
          moreOrLessEquals(
            tester.getTopLeft(portalCardFinder).dx,
            epsilon: 0.5,
          ),
        );
        expect(
          tester.getTopRight(desktopNavFinder).dx,
          moreOrLessEquals(
            tester.getTopRight(portalCardFinder).dx,
            epsilon: 0.5,
          ),
        );

        // Tapping pinned sidebar items must NOT pop StudentDashboardScreen.
        await tester.tap(find.text('Trợ giúp & Liên hệ nhà trường'));
        await tester.pumpAndSettle();
        _expectNoException(tester);
        expect(find.byType(StudentDashboardScreen), findsOneWidget);
        final closeButton = find.widgetWithText(TextButton, 'Đóng');
        if (closeButton.evaluate().isNotEmpty) {
          await tester.tap(closeButton.first);
          await tester.pumpAndSettle();
        } else {
          await tester.tapAt(const Offset(10, 10));
          await tester.pumpAndSettle();
        }
        expect(find.byType(StudentDashboardScreen), findsOneWidget);

        await tester.tap(find.text('Đổi mật khẩu'));
        await tester.pumpAndSettle();
        _expectNoException(tester);
        expect(find.byType(StudentDashboardScreen), findsOneWidget);
        final cancelPwdButton = find.widgetWithText(TextButton, 'Hủy');
        if (cancelPwdButton.evaluate().isNotEmpty) {
          await tester.tap(cancelPwdButton.first);
          await tester.pumpAndSettle();
        } else {
          await tester.tapAt(const Offset(10, 10));
          await tester.pumpAndSettle();
        }
        expect(find.byType(StudentDashboardScreen), findsOneWidget);

        final syncButton = find.descendant(
          of: sidebarFinder,
          matching: find.text('Đồng bộ / Tải lại dữ liệu'),
        );
        await tester.tap(syncButton);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        _expectNoException(tester);
        expect(find.byType(StudentDashboardScreen), findsOneWidget);

        // Tapping Header identity card opens Student utilities bottom sheet cleanly.
        await tester.tap(headerIdentityFinder);
        await tester.pumpAndSettle();
        _expectNoException(tester);
        expect(find.text('Tiện ích học sinh'), findsOneWidget);
        await tester.tap(find.byIcon(Icons.close));
        await tester.pumpAndSettle();
        expect(find.text('Tiện ích học sinh'), findsNothing);

        // Tapping notification bell navigates to Thông báo tab, and tapping sidebar 'Trang chủ' returns cleanly.
        await tester.tap(find.byKey(const Key('app_shell_header_bell')));
        await tester.pumpAndSettle();
        _expectNoException(tester);
        expect(find.text('Lịch học hôm nay'), findsNothing);
        final homeDrawerTile = find.descendant(
          of: sidebarFinder,
          matching: find.ancestor(
            of: find.text('Trang chủ'),
            matching: find.byType(ListTile),
          ),
        );
        expect(tester.widget<ListTile>(homeDrawerTile).selected, isFalse);

        final homeTextFinder = find.descendant(
          of: sidebarFinder,
          matching: find.text('Trang chủ'),
        );
        await tester.ensureVisible(homeTextFinder);
        await tester.pumpAndSettle();
        await tester.tap(homeTextFinder);
        await tester.pumpAndSettle();
        _expectNoException(tester);
        expect(find.byType(StudentDashboardScreen), findsOneWidget);
        expect(find.text('Lịch học hôm nay'), findsOneWidget);
        expect(tester.widget<ListTile>(homeDrawerTile).selected, isTrue);

        // Tapping right promo CTA switches out of Home tab to Materials tab.
        final floatingTrigger = find.byKey(
          const Key('floating_support_trigger'),
        );
        expect(floatingTrigger, findsOneWidget);
        expect(
          tester.getTopLeft(floatingTrigger).dy,
          greaterThan(
            tester
                .getBottomLeft(
                  find.byKey(const Key('student_web_right_ad_cta')),
                )
                .dy,
          ),
        );
        await tester.tap(find.byKey(const Key('student_web_right_ad_cta')));
        await tester.pumpAndSettle();
        _expectNoException(tester);
        expect(find.text('Lịch học hôm nay'), findsNothing);

        // 3. Mobile 360x780 fallback hides both pinned sidebar and right banner, and hides floating support dock.
        ResponsiveWebFrame.debugOverrideWebPinnedSidebar = false;
        ResponsiveWebFrame.debugOverrideWebRightBanner = false;
        tester.view.physicalSize = const Size(360, 780);
        await tester.pumpAndSettle();
        _expectNoException(tester);
        expect(sidebarFinder, findsNothing);
        expect(rightBannerFinder, findsNothing);
        expect(floatingTrigger, findsNothing);
      },
    );

    testWidgets(
      'TC-WEB-3COL-02 Dark Mode Student & Admin Dashboard render cleanly with pinned Web sidebar',
      (tester) async {
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          ResponsiveWebFrame.debugOverrideWebPinnedSidebar = null;
          ResponsiveWebFrame.debugOverrideWebRightBanner = null;
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        ResponsiveWebFrame.debugOverrideWebPinnedSidebar = true;
        ResponsiveWebFrame.debugOverrideWebRightBanner = true;
        tester.view.physicalSize = const Size(1440, 900);

        // Student Dark Mode 3-col
        await tester.pumpWidget(
          ChangeNotifierProvider(
            create: (_) => ThemeManager(),
            child: MaterialApp(
              themeMode: ThemeMode.dark,
              darkTheme: ThemeData.dark(),
              home: const StudentDashboardScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();
        _expectNoException(tester);
        expect(
          find.byKey(const Key('student_pinned_sidebar')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('student_web_right_ad_banner')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('app_shell_header_identity_card')),
          findsOneWidget,
        );

        // Admin Dashboard with pinned sidebar keeps identity card & topBarActions Refresh button
        await tester.pumpWidget(
          ChangeNotifierProvider(
            create: (_) => ThemeManager(),
            child: const MaterialApp(home: DashboardScreen()),
          ),
        );
        await tester.pumpAndSettle();
        _expectNoException(tester);
        expect(
          find.byKey(const Key('admin_pinned_sidebar')),
          findsOneWidget,
        );
        final adminSidebarFinder = find.byKey(const Key('admin_pinned_sidebar'));
        expect(tester.getSize(adminSidebarFinder).width, 220.0);
        await tester.tap(find.byKey(const Key('admin_sidebar_toggle_btn')));
        await tester.pumpAndSettle();
        expect(tester.getSize(adminSidebarFinder).width, 68.0);
        await tester.tap(find.byKey(const Key('admin_sidebar_toggle_btn')));
        await tester.pumpAndSettle();
        expect(tester.getSize(adminSidebarFinder).width, 220.0);
        final adminIdentityFinder = find.byKey(
          const Key('app_shell_header_identity_card'),
        );
        expect(adminIdentityFinder, findsOneWidget);
        expect(
          find.descendant(
            of: adminIdentityFinder,
            matching: find.text('admin@school.edu'),
          ),
          findsOneWidget,
        );
        expect(find.byIcon(Icons.refresh), findsOneWidget);
        expect(
          find.descendant(
            of: find.byKey(const Key('app_shell_desktop_header_inner')),
            matching: find.byIcon(Icons.logout),
          ),
          findsNothing,
        );
        expect(find.byIcon(Icons.menu), findsNothing);

        // Tapping Admin pinned sidebar item pushes StudentListScreen without popping DashboardScreen.
        await tester.tap(
          find.descendant(
            of: adminSidebarFinder,
            matching: find.text('Học sinh'),
          ),
        );
        await tester.pumpAndSettle();
        _expectNoException(tester);
        expect(find.byType(DashboardScreen), findsNothing);
        await tester.pageBack();
        await tester.pumpAndSettle();
        _expectNoException(tester);
        expect(find.byType(DashboardScreen), findsOneWidget);
      },
    );

    testWidgets(
      'TC-TIMETABLE-01 Clean StudentTimetableTab renders Desktop 3-col, Dark Mode and Mobile without overflow',
      (tester) async {
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          ResponsiveWebFrame.debugOverrideWebPinnedSidebar = null;
          ResponsiveWebFrame.debugOverrideWebRightBanner = null;
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        ResponsiveWebFrame.debugOverrideWebPinnedSidebar = true;
        ResponsiveWebFrame.debugOverrideWebRightBanner = true;
        tester.view.physicalSize = const Size(1440, 900);

        await tester.pumpWidget(
          ChangeNotifierProvider(
            create: (_) => ThemeManager(),
            child: const MaterialApp(home: StudentDashboardScreen()),
          ),
        );
        await tester.pumpAndSettle();
        _expectNoException(tester);

        // Chuyển sang Tab Lịch học từ DesktopHorizontalNavBar
        await tester.tap(
          find.descendant(
            of: find.byKey(const Key('app_shell_desktop_nav')),
            matching: find.text('Lịch học'),
          ),
        );
        await tester.pumpAndSettle();
        _expectNoException(tester);

        expect(
          find.byKey(const Key('student_timetable_desktop_card')),
          findsOneWidget,
        );
        // Desktop cố ý ẩn tiêu đề "Lịch học của em" (header đã có nhãn tab);
        // kiểm tra nội dung desktop-visible thay thế.
        expect(find.textContaining('Tuần '), findsOneWidget);
        expect(
          find.byKey(const Key('timetable_week_selector')),
          findsOneWidget,
        );
        expect(find.byKey(const Key('timetable_view_toggle')), findsOneWidget);
        expect(find.text('Danh sách tiết học'), findsOneWidget);
        expect(find.text('Tiết 1'), findsOneWidget);
        expect(
          find.byKey(const Key('timetable_break_divider')),
          findsOneWidget,
        );
        expect(find.textContaining('Giờ ra chơi ·'), findsOneWidget);

        // Chuyển sang Thứ 4 và chuyển qua lại Theo tuần / Theo ngày
        await tester.tap(find.byKey(const Key('timetable_day_tab_2')));
        await tester.pumpAndSettle();
        _expectNoException(tester);
        expect(find.text('Tiết 1'), findsOneWidget);

        await tester.tap(find.text('Theo tuần (Toàn bộ)'));
        await tester.pumpAndSettle();
        _expectNoException(tester);
        expect(find.textContaining('Thứ Hai,'), findsOneWidget);

        await tester.tap(find.text('Theo ngày'));
        await tester.pumpAndSettle();
        _expectNoException(tester);
        expect(find.byKey(const Key('timetable_day_tab_0')), findsOneWidget);

        // Dark Mode 1440x900
        await tester.pumpWidget(
          ChangeNotifierProvider(
            create: (_) => ThemeManager(),
            child: MaterialApp(
              themeMode: ThemeMode.dark,
              darkTheme: ThemeData.dark(),
              home: const StudentDashboardScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.descendant(
            of: find.byKey(const Key('app_shell_desktop_nav')),
            matching: find.text('Lịch học'),
          ),
        );
        await tester.pumpAndSettle();
        _expectNoException(tester);
        expect(find.textContaining('Tuần '), findsOneWidget);

        // Mobile 360x780 fallback không overflow
        ResponsiveWebFrame.debugOverrideWebPinnedSidebar = false;
        ResponsiveWebFrame.debugOverrideWebRightBanner = false;
        tester.view.physicalSize = const Size(360, 780);
        await tester.pumpAndSettle();
        _expectNoException(tester);
        expect(find.byKey(const Key('timetable_day_tab_0')), findsOneWidget);
        expect(
          find.byKey(const Key('student_timetable_desktop_card')),
          findsNothing,
        );
      },
    );
  });
}
