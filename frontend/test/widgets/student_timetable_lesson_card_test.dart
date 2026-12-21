import 'package:ashadeep/core/config/feature_flags.dart';
import 'package:ashadeep/features/student/widgets/tabs/student_timetable_tab.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

const List<Map<String, String>> _lessons = [
  {
    'subj': 'Toán',
    'time': '07:00 - 07:45',
    'teacher': 'Cô Lan',
    'room': 'P.101',
  },
  {
    'subj': 'Ngữ văn',
    'time': '07:55 - 08:40',
    'teacher': 'Thầy Minh',
    'room': 'P.202',
  },
  {'subj': 'Tin học', 'time': '08:50 - 09:35', 'teacher': '', 'room': ''},
];

void main() {
  final previousDemoFallback = FeatureFlags.useDemoFallback;

  setUp(() {
    FeatureFlags.useDemoFallback = true;
  });

  tearDown(() {
    FeatureFlags.useDemoFallback = previousDemoFallback;
  });

  Future<void> pumpTimetable(
    WidgetTester tester, {
    required double width,
    bool dark = false,
    int weekOffset = 0,
    void Function({
      required int lessonIndex,
      required String subject,
      required String time,
      required String teacher,
      required String room,
    })?
    onOpenLessonDetail,
  }) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = Size(width, 900);
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      MaterialApp(
        theme: dark ? ThemeData(brightness: Brightness.dark) : ThemeData(),
        home: Scaffold(
          body: StudentTimetableTab(
            profile: const {'grade': '10', 'className': 'Lớp 10A1'},
            selectedDay: 0,
            weekOffset: weekOffset,
            isWeeklyView: false,
            lessonsForDay: (day, level) => _lessons,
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
                }) {
                  onOpenLessonDetail?.call(
                    lessonIndex: lessonIndex,
                    subject: subject,
                    time: time,
                    teacher: teacher,
                    room: room,
                  );
                },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Finder lessonCardOf(String subject) => find
      .ancestor(of: find.text(subject), matching: find.byType(InkWell))
      .first;

  Finder tintOf(String subject) => find
      .ancestor(of: find.text(subject), matching: find.byType(ColoredBox))
      .first;

  testWidgets('desktop tách 2 vùng: giáo viên và phòng học luôn hiện', (
    tester,
  ) async {
    // weekOffset: -1 để status luôn là "Đã hoàn thành" (tránh phụ thuộc DateTime.now()).
    await pumpTimetable(tester, width: 1440, weekOffset: -1);

    expect(tester.takeException(), isNull);

    // Mỗi tiết có đủ 2 nhãn thông tin, không cần bấm mở modal.
    expect(find.text('Giáo viên'), findsNWidgets(3));
    expect(find.text('Phòng học'), findsNWidgets(3));
    expect(find.text('Cô Lan'), findsOneWidget);
    expect(find.text('P.101'), findsOneWidget);
    expect(find.text('Thầy Minh'), findsOneWidget);
    expect(find.text('P.202'), findsOneWidget);

    // Ô trống ghi "—", không bịa dữ liệu.
    expect(find.text('—'), findsNWidgets(2));

    // Cột trái vẫn giữ tiết, giờ và badge trạng thái.
    expect(find.text('Tiết 1'), findsOneWidget);
    expect(find.text('Tiết 3'), findsOneWidget);
    expect(find.text('07:00 – 07:45'), findsOneWidget);
    expect(find.text('Đã hoàn thành'), findsNWidgets(3));
  });

  testWidgets('desktop cao gấp đôi hàng mobile (182px)', (tester) async {
    await pumpTimetable(tester, width: 1440);
    final desktopHeight = tester.getSize(lessonCardOf('Toán')).height;
    expect(desktopHeight, 182.0);

    await pumpTimetable(tester, width: 600);
    final mobileHeight = tester.getSize(lessonCardOf('Toán')).height;
    expect(mobileHeight, lessThan(182.0));
    expect(desktopHeight, greaterThanOrEqualTo(mobileHeight * 2));
  });

  testWidgets('desktop bấm vẫn mở modal chi tiết tiết học', (tester) async {
    ({int index, String subject, String teacher, String room})? opened;
    await pumpTimetable(
      tester,
      width: 1440,
      onOpenLessonDetail:
          ({
            required lessonIndex,
            required subject,
            required time,
            required teacher,
            required room,
          }) {
            opened = (
              index: lessonIndex,
              subject: subject,
              teacher: teacher,
              room: room,
            );
          },
    );

    await tester.tap(find.text('Toán'));
    await tester.pumpAndSettle();

    expect(opened, isNotNull);
    expect(opened!.index, 1);
    expect(opened!.subject, 'Toán');
    expect(opened!.teacher, 'Cô Lan');
    expect(opened!.room, 'P.101');
  });

  testWidgets('nền trái random ổn định theo môn + tiết', (tester) async {
    await pumpTimetable(tester, width: 1440);
    Color tintOfSubject(String subject) =>
        tester.widget<ColoredBox>(tintOf(subject)).color;

    final toan = tintOfSubject('Toán');
    final van = tintOfSubject('Ngữ văn');

    // Hai môn khác nhau nhận hai sắc nền khác nhau.
    expect(toan, isNot(van));

    // Rebuild lại không đổi màu (pseudo-random ổn định, không nhấp nháy).
    await pumpTimetable(tester, width: 1440);
    expect(tintOfSubject('Toán'), toan);
    expect(tintOfSubject('Ngữ văn'), van);
    expect(tester.takeException(), isNull);
  });

  testWidgets('desktop dark mode giữ nền tối và không overflow', (
    tester,
  ) async {
    await pumpTimetable(tester, width: 1440, dark: true);

    expect(tester.takeException(), isNull);
    expect(find.text('Giáo viên'), findsNWidgets(3));
    final tint = tester.widget<ColoredBox>(tintOf('Toán')).color;
    expect(tint.computeLuminance(), lessThan(0.2));
  });

  testWidgets('mobile giữ hàng gọn, không có 2 nhãn desktop', (tester) async {
    await pumpTimetable(tester, width: 600);

    expect(tester.takeException(), isNull);
    expect(find.text('Giáo viên'), findsNothing);
    expect(find.text('Phòng học'), findsNothing);
    // Meta mobile cũ vẫn hiện giáo viên/phòng dưới tên môn.
    expect(find.text('Cô Lan'), findsOneWidget);
    expect(find.text('P.101'), findsOneWidget);
    expect(find.text('Tiết 1'), findsOneWidget);
  });
}
