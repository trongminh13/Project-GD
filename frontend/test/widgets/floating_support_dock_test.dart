import 'dart:ui';

import 'package:ashadeep/core/widgets/floating_support_dialogs.dart';
import 'package:ashadeep/core/widgets/floating_support_dock.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('FloatingSupportDock & Dialogs Widget Tests', () {
    testWidgets(
      'Hovering trigger opens menu upward with 180ms exit delay and cleans timer on dispose',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (context) => Stack(
                  children: [
                    const SizedBox.expand(),
                    Positioned(
                      right: 24,
                      bottom: 24,
                      child: buildStandardSupportDock(context),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );

        expect(find.byKey(const Key('floating_support_trigger')), findsOneWidget);
        expect(
          tester
              .getSize(find.byKey(const Key('floating_support_trigger')))
              .height,
          greaterThanOrEqualTo(52.0),
        );
        expect(find.byKey(const Key('floating_support_menu')), findsNothing);

        final gesture = await tester.createGesture(
          kind: PointerDeviceKind.mouse,
        );
        await gesture.addPointer(location: Offset.zero);
        addTearDown(gesture.removePointer);

        await gesture.moveTo(
          tester.getCenter(find.byKey(const Key('floating_support_trigger'))),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('floating_support_menu')), findsOneWidget);
        expect(find.text('Hỗ trợ & Gói học'), findsOneWidget);
        expect(find.text('Tư vấn nhanh'), findsOneWidget);
        expect(find.text('Gói Plus'), findsOneWidget);
        expect(find.text('HOT'), findsOneWidget);
        expect(find.text('Hotline & Liên hệ'), findsOneWidget);

        // Menu phải nằm phía trên trigger
        final menuBottom = tester
            .getBottomLeft(find.byKey(const Key('floating_support_menu')))
            .dy;
        final triggerTop = tester
            .getTopLeft(find.byKey(const Key('floating_support_trigger')))
            .dy;
        expect(menuBottom, lessThan(triggerTop));

        // Rời chuột ra ngoài: chưa hết 180ms vẫn còn mở, sau 200ms đóng sạch
        await gesture.moveTo(const Offset(10, 10));
        await tester.pump(const Duration(milliseconds: 100));
        expect(find.byKey(const Key('floating_support_menu')), findsOneWidget);

        await tester.pump(const Duration(milliseconds: 120));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('floating_support_menu')), findsNothing);

        // Không còn pending timer khi unmount
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );

    testWidgets(
      'Tap toggles menu, outside tap closes, Quick Consultation validates & submits, and Plus opens cleanly in Dark Mode',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            themeMode: ThemeMode.dark,
            darkTheme: ThemeData.dark(),
            home: Scaffold(
              body: Builder(
                builder: (context) => Stack(
                  children: [
                    const Align(
                      alignment: Alignment.topLeft,
                      child: SizedBox(width: 200, height: 200),
                    ),
                    Positioned(
                      right: 24,
                      bottom: 24,
                      child: buildStandardSupportDock(
                        context,
                        initialName: 'Hoàng Văn Thư',
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );

        // Tap mở menu
        await tester.tap(find.byKey(const Key('floating_support_trigger')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('floating_support_menu')), findsOneWidget);

        // Tap ngoài để đóng
        await tester.tapAt(const Offset(20, 20));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('floating_support_menu')), findsNothing);

        // Mở lại và chọn Gói Plus -> bấm Đăng ký tư vấn -> mở Form Tư vấn nhanh
        await tester.tap(find.byKey(const Key('floating_support_trigger')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('floating_support_action_plus')));
        await tester.pumpAndSettle();
        expect(find.text('Gói Đại Việt Plus'), findsOneWidget);
        expect(find.byType(FloatingSupportDock), findsOneWidget);

        await tester.ensureVisible(find.text('Đăng ký tư vấn'));
        await tester.tap(find.text('Đăng ký tư vấn'));
        await tester.pumpAndSettle();
        expect(find.text('Tư vấn nhanh'), findsOneWidget);
        expect(find.text('Hoàng Văn Thư'), findsOneWidget);

        // Validate SĐT rỗng / sai định dạng
        await tester.ensureVisible(
          find.byKey(const Key('quick_consult_submit_btn')),
        );
        await tester.tap(find.byKey(const Key('quick_consult_submit_btn')));
        await tester.pumpAndSettle();
        expect(find.text('Vui lòng nhập số điện thoại hợp lệ'), findsOneWidget);

        // Nhập SĐT hợp lệ & submit
        await tester.enterText(
          find.byKey(const Key('quick_consult_phone_field')),
          '0912345678',
        );
        await tester.ensureVisible(
          find.byKey(const Key('quick_consult_submit_btn')),
        );
        await tester.tap(find.byKey(const Key('quick_consult_submit_btn')));
        await tester.pumpAndSettle();
        expect(find.textContaining('Đã ghi nhận yêu cầu tư vấn'), findsOneWidget);

        await tester.tap(find.text('Đóng'));
        await tester.pumpAndSettle();
        expect(find.text('Tư vấn nhanh'), findsNothing);
      },
    );

    testWidgets(
      'Near-fullscreen showcase dialogs span ~96% width (2 cols) on Desktop 1440x900 and stack cleanly on Mobile 360x780',
      (tester) async {
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        // 1. Desktop 1440x900: rộng ~1392px và chia 2 cột cạnh nhau
        tester.view.physicalSize = const Size(1440, 900);
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (context) => Center(
                  child: buildStandardSupportDock(context),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.byKey(const Key('floating_support_trigger')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('floating_support_action_plus')));
        await tester.pumpAndSettle();

        final plusDialog = find.byKey(const Key('plus_package_showcase_dialog'));
        expect(plusDialog, findsOneWidget);
        expect(tester.getSize(plusDialog).width, greaterThanOrEqualTo(1350.0));
        expect(
          tester.getTopLeft(find.text('Đại Việt Plus Mở Rộng')).dx,
          greaterThan(
            tester.getTopRight(find.text('CƠ BẢN (MẶC ĐỊNH)')).dx,
          ),
        );
        expect(tester.takeException(), isNull);

        await tester.tap(find.text('Đăng ký tư vấn'));
        await tester.pumpAndSettle();

        final consultDialog = find.byKey(
          const Key('quick_consult_showcase_dialog'),
        );
        expect(consultDialog, findsOneWidget);
        expect(
          tester.getSize(consultDialog).width,
          greaterThanOrEqualTo(1350.0),
        );
        expect(
          tester.getTopLeft(find.text('Thông tin nhận tư vấn')).dx,
          greaterThan(
            tester.getTopRight(find.text('HỖ TRỢ 1-1 TRONG 15 PHÚT')).dx,
          ),
        );
        expect(tester.takeException(), isNull);

        await tester.tap(find.byTooltip('Đóng'));
        await tester.pumpAndSettle();

        // 2. Mobile 360x780: tự xếp dọc 1 cột cuộn sạch, không overflow
        tester.view.physicalSize = const Size(360, 780);
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('floating_support_trigger')));
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const Key('floating_support_action_quick_consult')),
        );
        await tester.pumpAndSettle();
        expect(consultDialog, findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.tap(find.byTooltip('Đóng'));
        await tester.pumpAndSettle();
      },
    );
  });
}
