import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ashadeep/core/config/feature_flags.dart';
import 'package:ashadeep/features/teacher/screens/student_attendance_screen.dart';
import 'package:ashadeep/features/teacher/screens/teacher_leave_approval_screen.dart';

void main() {
  setUp(() {
    FeatureFlags.useDemoFallback = true;
  });

  tearDown(() {
    FeatureFlags.reset();
  });

  group('Teacher Attendance & Leave Approval Tests (Demo Mode)', () {
    testWidgets(
      'TC-TEACHER-ATT-01: Displays Vietnamese student names and toggles Có mặt / Vắng',
      (tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: StudentAttendanceScreen(
              classId: '301',
              classKey: '3-A',
              className: 'Lớp 3A',
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Lớp 3A — Điểm danh'), findsOneWidget);
        expect(find.text('Nguyễn Minh Anh'), findsOneWidget);
        expect(find.text('Mã HS: HS3A01'), findsOneWidget);
        expect(find.text('Lưu điểm danh'), findsOneWidget);

        // Chạm Vắng ở học sinh đầu tiên -> số Vắng tăng từ 0 lên 1
        final absentButtons = find.text('Vắng');
        expect(absentButtons, findsWidgets);
        await tester.tap(absentButtons.at(1));
        await tester.pumpAndSettle();

        expect(find.text('1'), findsWidgets);

        // Nhấn Có mặt tất cả -> tất cả quay lại Có mặt
        await tester.tap(find.text('Có mặt tất cả'));
        await tester.pumpAndSettle();
        expect(find.text('6'), findsWidgets);
      },
    );

    testWidgets(
      'TC-TEACHER-LEAVE-01: Displays demo leave requests and approves first request',
      (tester) async {
        await tester.pumpWidget(
          const MaterialApp(home: TeacherLeaveApprovalScreen()),
        );
        await tester.pumpAndSettle();

        expect(find.text('Duyệt đơn xin nghỉ phép'), findsOneWidget);
        expect(find.textContaining('Nguyễn Minh Anh'), findsOneWidget);
        expect(find.text('Chờ duyệt'), findsWidgets);

        await tester.tap(find.text('Duyệt').first);
        await tester.pumpAndSettle();

        expect(find.text('Xác nhận duyệt'), findsOneWidget);
        await tester.tap(find.text('Xác nhận duyệt'));
        await tester.pumpAndSettle();

        expect(find.text('Đã duyệt đơn nghỉ phép!'), findsOneWidget);
      },
    );
  });
}
