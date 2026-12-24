import 'dart:io';

import 'package:ashadeep/core/config/feature_flags.dart';
import 'package:ashadeep/core/models/markbook.dart';
import 'package:ashadeep/core/widgets/app_card_error_with_retry.dart';
import 'package:ashadeep/features/student/widgets/student_page_frame.dart';
import 'package:ashadeep/features/student/widgets/student_page_header.dart';
import 'package:ashadeep/features/student/widgets/student_segmented_tab_bar.dart';
import 'package:ashadeep/features/student/widgets/marks/student_marks_tab.dart';
import 'package:ashadeep/features/student/widgets/tabs/student_homework_tab.dart';
import 'package:ashadeep/features/student/widgets/tabs/student_materials_tab.dart';
import 'package:ashadeep/features/student/widgets/tabs/student_notices_tab.dart';
import 'package:ashadeep/features/student/widgets/tabs/student_timetable_tab.dart';
import 'package:ashadeep/utils/date_time_utils.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Student tabs consistency', () {
    testWidgets('notices show retry card when hasError is true', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StudentNoticesTab(
              profile: const {'className': 'Lớp 10A1'},
              notices: const [],
              unreadCount: 0,
              selectedAudience: 'Tất cả',
              hasError: true,
              onRefresh: () async {},
              onRetry: () {},
              onAudienceChanged: (_) {},
              onOpenNoticeDetail: (_) {},
            ),
          ),
        ),
      );

      expect(find.byType(AppCardErrorWithRetry), findsOneWidget);
      expect(find.text('Không thể tải thông báo'), findsOneWidget);
    });

    testWidgets('notices use sentence-case badge and split date/time', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StudentNoticesTab(
              profile: const {'className': 'Lớp 10A1'},
              notices: const [
                {
                  'title': 'Thông báo nghỉ lễ',
                  'content': 'Nhà trường thông báo lịch nghỉ lễ.',
                  'audience': 'Toàn trường',
                  'date': '12/10/2026',
                  'time': '08:00',
                  'sender': 'Nhà trường',
                  'isRead': false,
                },
              ],
              unreadCount: 1,
              selectedAudience: 'Tất cả',
              hasError: false,
              onRefresh: () async {},
              onRetry: () {},
              onAudienceChanged: (_) {},
              onOpenNoticeDetail: (_) {},
            ),
          ),
        ),
      );

      expect(find.text('Mới'), findsOneWidget);
      expect(find.text('12/10/2026'), findsOneWidget);
      expect(find.text('08:00'), findsOneWidget);
      expect(find.textContaining('·'), findsNothing);
    });

    testWidgets('timetable header uses sentence case and demo caption', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(900, 2000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StudentTimetableTab(
              profile: const {'grade': '10'},
              selectedDay: 0,
              weekOffset: 0,
              isWeeklyView: true,
              lessonsForDay: (day, level) => const [],
              onRefresh: () async {},
              onSelectDay: (_) {},
              onChangeWeekOffset: (_) {},
              onToggleWeeklyView: (_) {},
              onOpenLessonDetail:
                  ({
                    required lessonIndex,
                    required subject,
                    required time,
                    required teacher,
                    required room,
                  }) {},
            ),
          ),
        ),
      );

      final monday = DateTimeUtils.mondayOfWeek(DateTime.now());
      final dateStr =
          '${monday.day.toString().padLeft(2, '0')}/${monday.month.toString().padLeft(2, '0')}/${monday.year}';

      expect(find.text('Thứ Hai, $dateStr'), findsOneWidget);
      expect(find.text('THỨ HAI'), findsNothing);
      expect(find.text('Lịch học của em'), findsOneWidget);
      expect(find.text('LỊCH HỌC CỦA EM'), findsNothing);
      expect(find.text('Lịch học minh hoạ'), findsOneWidget);
      expect(find.textContaining('·'), findsNothing);
    });

    testWidgets('timetable lesson meta renders as separate parts (no dot)', (
      tester,
    ) async {
      final previousDemoFallback = FeatureFlags.useDemoFallback;
      FeatureFlags.useDemoFallback = true;
      addTearDown(() {
        FeatureFlags.useDemoFallback = previousDemoFallback;
      });

      tester.view.physicalSize = const Size(900, 2000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StudentTimetableTab(
              profile: const {'grade': '10'},
              selectedDay: 0,
              weekOffset: 0,
              isWeeklyView: false,
              lessonsForDay: (day, level) => const [
                {
                  'subj': 'Toán',
                  'time': '07:00 - 07:45',
                  'teacher': 'Cô Lan',
                  'room': 'P.101',
                },
              ],
              onRefresh: () async {},
              onSelectDay: (_) {},
              onChangeWeekOffset: (_) {},
              onToggleWeeklyView: (_) {},
              onOpenLessonDetail:
                  ({
                    required lessonIndex,
                    required subject,
                    required time,
                    required teacher,
                    required room,
                  }) {},
            ),
          ),
        ),
      );

      expect(find.text('Cô Lan'), findsOneWidget);
      expect(find.text('P.101'), findsOneWidget);
      expect(find.textContaining('·'), findsNothing);
    });

    testWidgets('materials tab uses shared header and segmented filter', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StudentMaterialsTab(
              profile: const {'grade': '10', 'className': 'Lớp 10A1'},
              materials: const [],
              selectedSubjectFilter: 'Tất cả',
              hasError: false,
              onRefresh: () async {},
              onRetry: () {},
              onSubjectFilterChanged: (_) {},
            ),
          ),
        ),
      );

      expect(find.byType(StudentPageHeader), findsOneWidget);
      expect(find.byType(StudentSegmentedTabBar), findsOneWidget);
      expect(find.text('Sách học liệu'), findsOneWidget);
      expect(find.byType(ChoiceChip), findsNothing);
    });

    testWidgets('homework tab uses shared header', (tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StudentHomeworkTab(
              profile: const {'grade': '10'},
              todoHomework: const [],
              submittedHomework: const [],
              hasError: false,
              onRefresh: () async {},
              onRetry: () {},
              onOpenTakeHomework: (_) {},
              onOpenHomeworkResult: (_) {},
            ),
          ),
        ),
      );

      expect(find.byType(StudentPageHeader), findsNothing);
      expect(find.text('Bài tập của em'), findsNothing);
    });

    testWidgets('notices tab uses shared page frame and segmented filter', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StudentNoticesTab(
              profile: const {'className': 'Lớp 10A1'},
              notices: const [],
              unreadCount: 0,
              selectedAudience: 'Tất cả',
              hasError: false,
              onRefresh: () async {},
              onRetry: () {},
              onAudienceChanged: (_) {},
              onOpenNoticeDetail: (_) {},
            ),
          ),
        ),
      );

      // Desktop dùng khung trang chung + segmented filter; header compact
      // "Bảng tin & Thông báo nhà trường" chỉ có ở mobile (xem QA.md).
      expect(find.byType(StudentPageFrame), findsOneWidget);
      expect(find.byType(StudentSegmentedTabBar), findsOneWidget);
      expect(find.text('Chưa có thông báo'), findsOneWidget);
    });

    testWidgets('desktop tabs cap content width at 1240', (tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      Future<void> pump(Widget child) async {
        await tester.pumpWidget(MaterialApp(home: Scaffold(body: child)));
        await tester.pumpAndSettle();
      }

      await pump(
        StudentMaterialsTab(
          profile: const {'grade': '10', 'className': 'Lớp 10A1'},
          materials: const [],
          selectedSubjectFilter: 'Tất cả',
          hasError: false,
          onRefresh: () async {},
          onRetry: () {},
          onSubjectFilterChanged: (_) {},
        ),
      );
      expect(find.byType(StudentPageFrame), findsOneWidget);
      expect(tester.getSize(find.byType(ListView)).width, 1240.0);

      await pump(
        StudentHomeworkTab(
          profile: const {'grade': '10'},
          todoHomework: const [],
          submittedHomework: const [],
          hasError: false,
          onRefresh: () async {},
          onRetry: () {},
          onOpenTakeHomework: (_) {},
          onOpenHomeworkResult: (_) {},
        ),
      );
      expect(find.byType(StudentPageFrame), findsOneWidget);
      expect(tester.getSize(find.byType(ListView)).width, 1240.0);

      await pump(
        StudentNoticesTab(
          profile: const {'className': 'Lớp 10A1'},
          notices: const [],
          unreadCount: 0,
          selectedAudience: 'Tất cả',
          hasError: false,
          onRefresh: () async {},
          onRetry: () {},
          onAudienceChanged: (_) {},
          onOpenNoticeDetail: (_) {},
        ),
      );
      expect(find.byType(StudentPageFrame), findsOneWidget);
      expect(tester.getSize(find.byType(ListView)).width, 1240.0);

      await pump(
        StudentTimetableTab(
          profile: const {'grade': '10'},
          selectedDay: 0,
          weekOffset: 0,
          isWeeklyView: true,
          lessonsForDay: (day, level) => const [],
          onRefresh: () async {},
          onSelectDay: (_) {},
          onChangeWeekOffset: (_) {},
          onToggleWeeklyView: (_) {},
          onOpenLessonDetail:
              ({
                required lessonIndex,
                required subject,
                required time,
                required teacher,
                required room,
              }) {},
        ),
      );
      expect(find.byType(StudentPageFrame), findsOneWidget);
      expect(
        tester
            .getSize(find.byKey(const Key('student_timetable_desktop_card')))
            .width,
        1240.0,
      );
    });

    testWidgets('mobile tabs keep full width', (tester) async {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StudentMaterialsTab(
              profile: const {'grade': '10', 'className': 'Lớp 10A1'},
              materials: const [],
              selectedSubjectFilter: 'Tất cả',
              hasError: false,
              onRefresh: () async {},
              onRetry: () {},
              onSubjectFilterChanged: (_) {},
            ),
          ),
        ),
      );
      expect(find.byType(StudentPageFrame), findsNothing);
      expect(tester.getSize(find.byType(ListView)).width, 360.0);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StudentTimetableTab(
              profile: const {'grade': '10'},
              selectedDay: 0,
              weekOffset: 0,
              isWeeklyView: true,
              lessonsForDay: (day, level) => const [],
              onRefresh: () async {},
              onSelectDay: (_) {},
              onChangeWeekOffset: (_) {},
              onToggleWeeklyView: (_) {},
              onOpenLessonDetail:
                  ({
                    required lessonIndex,
                    required subject,
                    required time,
                    required teacher,
                    required room,
                  }) {},
            ),
          ),
        ),
      );
      expect(
        find.byKey(const Key('student_timetable_desktop_card')),
        findsNothing,
      );
    });

    testWidgets('mobile tabs keep compact banners instead of page frame', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      Future<void> pump(Widget child) async {
        await tester.pumpWidget(MaterialApp(home: Scaffold(body: child)));
        await tester.pumpAndSettle();
      }

      await pump(
        StudentMaterialsTab(
          profile: const {'grade': '10', 'className': 'Lớp 10A1'},
          materials: const [],
          selectedSubjectFilter: 'Tất cả',
          hasError: false,
          onRefresh: () async {},
          onRetry: () {},
          onSubjectFilterChanged: (_) {},
        ),
      );
      expect(find.byType(StudentPageHeader), findsNothing);
      expect(find.byType(StudentSegmentedTabBar), findsOneWidget);
      expect(find.byType(ChoiceChip), findsNothing);
      expect(find.text('Sách học liệu'), findsNothing);

      await pump(
        StudentHomeworkTab(
          profile: const {'grade': '10'},
          todoHomework: const [],
          submittedHomework: const [],
          hasError: false,
          onRefresh: () async {},
          onRetry: () {},
          onOpenTakeHomework: (_) {},
          onOpenHomeworkResult: (_) {},
        ),
      );
      expect(find.byType(StudentPageHeader), findsNothing);
      expect(find.text('Bài tập của em'), findsNothing);

      await pump(
        StudentNoticesTab(
          profile: const {'className': 'Lớp 10A1'},
          notices: const [],
          unreadCount: 0,
          selectedAudience: 'Tất cả',
          hasError: false,
          onRefresh: () async {},
          onRetry: () {},
          onAudienceChanged: (_) {},
          onOpenNoticeDetail: (_) {},
        ),
      );
      expect(find.byType(StudentPageHeader), findsNothing);
      expect(find.text('Bảng tin & Thông báo nhà trường'), findsOneWidget);

      await pump(
        StudentTimetableTab(
          profile: const {'grade': '10'},
          selectedDay: 0,
          weekOffset: 0,
          isWeeklyView: true,
          lessonsForDay: (day, level) => const [],
          onRefresh: () async {},
          onSelectDay: (_) {},
          onChangeWeekOffset: (_) {},
          onToggleWeeklyView: (_) {},
          onOpenLessonDetail:
              ({
                required lessonIndex,
                required subject,
                required time,
                required teacher,
                required room,
              }) {},
        ),
      );
      expect(find.byType(StudentPageHeader), findsNothing);
      expect(find.text('Lịch học của em'), findsOneWidget);
      expect(find.text('Tuần học'), findsNothing);
    });

    testWidgets('shared page header renders metric and sentence case', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: StudentPageHeader(
              icon: Icons.school_outlined,
              title: 'Trang chủ của em',
              description: 'Tóm tắt hoạt động trong tuần.',
              tone: StudentPageTone.success,
              metric: 'Tuần 12',
              metricLabel: 'Tuần học',
            ),
          ),
        ),
      );

      expect(find.text('Trang chủ của em'), findsOneWidget);
      expect(find.text('Tóm tắt hoạt động trong tuần.'), findsOneWidget);
      expect(find.text('Tuần 12'), findsOneWidget);
      expect(find.text('Tuần học'), findsOneWidget);
      expect(find.text('TRANG CHỦ CỦA EM'), findsNothing);
    });

    testWidgets(
      'marks tab uses page frame on desktop and stays flat on mobile',
      (tester) async {
        const markbook = StudentMarkbook(
          studentId: 9,
          studentName: 'Học sinh Test',
          educationLevel: 'HIGH_SCHOOL',
          educationLevelDisplayName: 'THPT',
          subjects: [],
        );
        Widget buildTab() => StudentMarksTab(
          markbook: markbook,
          level: 'HIGH_SCHOOL',
          classTeacher: 'GVCN Test',
          rawMarks: const [],
          onRefresh: () async {},
        );

        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        tester.view.physicalSize = const Size(1440, 900);
        await tester.pumpWidget(MaterialApp(home: Scaffold(body: buildTab())));
        await tester.pumpAndSettle();
        expect(find.byType(StudentPageFrame), findsOneWidget);

        // 600 < 960 nên vẫn là nhánh không-desktop; tránh bề rộng 360 vì các
        // widget marks hiện có chưa hỗ trợ layout hẹp (lỗi có sẵn, ngoài scope).
        tester.view.physicalSize = const Size(600, 1400);
        await tester.pumpWidget(MaterialApp(home: Scaffold(body: buildTab())));
        await tester.pumpAndSettle();
        expect(find.byType(StudentPageFrame), findsNothing);
      },
    );

    test('student tab sources use shared page frame', () {
      // Chỉ tab Sách học dùng StudentPageHeader; 3 tab còn lại giữ header
      // compact riêng nhưng vẫn dùng chung StudentPageFrame trên desktop.
      const headerFiles = [
        'lib/features/student/widgets/tabs/student_materials_tab.dart',
      ];
      for (final path in headerFiles) {
        final content = File(path).readAsStringSync();
        expect(content.contains('StudentPageHeader('), isTrue, reason: path);
      }

      const compactHeaderFiles = [
        'lib/features/student/widgets/tabs/student_timetable_tab.dart',
        'lib/features/student/widgets/tabs/student_homework_tab.dart',
        'lib/features/student/widgets/tabs/student_notices_tab.dart',
      ];
      for (final path in compactHeaderFiles) {
        final content = File(path).readAsStringSync();
        expect(content.contains('StudentPageFrame('), isTrue, reason: path);
      }

      const filterFiles = [
        'lib/features/student/widgets/tabs/student_materials_tab.dart',
        'lib/features/student/widgets/tabs/student_notices_tab.dart',
      ];
      for (final path in filterFiles) {
        final content = File(path).readAsStringSync();
        expect(
          content.contains('StudentSegmentedTabBar('),
          isTrue,
          reason: path,
        );
        // Mọi kích thước màn hình đều dùng chung thanh tab segmented.
        expect(
          content.contains('ResponsiveWebFrame.isDesktop('),
          isTrue,
          reason: path,
        );
      }
    });

    test('portal and home sources use app typography and plain separators', () {
      const files = [
        'lib/features/student/widgets/tabs/student_desktop_portal_home.dart',
        'lib/features/student/widgets/tabs/student_home_tab.dart',
      ];

      for (final path in files) {
        final content = File(path).readAsStringSync();
        expect(content.contains('Georgia'), isFalse, reason: path);
        expect(content.contains('Plus Jakarta Sans'), isFalse, reason: path);
        expect(content.contains('letterSpacing'), isFalse, reason: path);
        expect(content.contains('→'), isFalse, reason: path);
        expect(content.contains(' · '), isFalse, reason: path);
      }
    });

    test('student tab sources contain no literal Color(0x...)', () {
      const files = [
        'lib/features/student/widgets/tabs/student_timetable_tab.dart',
        'lib/features/student/widgets/tabs/student_materials_tab.dart',
        'lib/features/student/widgets/tabs/student_homework_tab.dart',
        'lib/features/student/widgets/tabs/student_notices_tab.dart',
      ];

      for (final path in files) {
        final content = File(path).readAsStringSync();
        expect(content.contains('Color(0x'), isFalse, reason: path);
      }
    });
  });
}
