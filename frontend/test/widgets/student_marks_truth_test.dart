import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ashadeep/core/models/markbook.dart';
import 'package:ashadeep/features/student/data/student_demo_data.dart';
import 'package:ashadeep/core/theme/app_colors.dart' as core;
import 'package:ashadeep/features/student/widgets/markbook_table_widget.dart';
import 'package:ashadeep/features/student/widgets/marks/marks_criteria_card.dart';
import 'package:ashadeep/features/student/widgets/marks/marks_endorsement_card.dart';
import 'package:ashadeep/features/student/widgets/marks/marks_hero_kpi_card.dart';
import 'package:ashadeep/features/student/widgets/marks/student_marks_tab.dart';

const StudentMarkbook _noDataMarkbook = StudentMarkbook(
  studentId: 1,
  studentName: 'Học sinh Test',
  educationLevel: 'HIGH_SCHOOL',
  educationLevelDisplayName: 'THPT',
  subjects: [],
);

const StudentMarkbook _primaryMarkbook = StudentMarkbook(
  studentId: 2,
  studentName: 'Học sinh Test',
  educationLevel: 'PRIMARY',
  educationLevelDisplayName: 'Tiểu học',
  className: '1A',
  subjects: [],
);

const StudentMarkbook _threeSubjectMarkbook = StudentMarkbook(
  studentId: 3,
  studentName: 'Học sinh Test',
  educationLevel: 'HIGH_SCHOOL',
  educationLevelDisplayName: 'THPT',
  conduct: 'Tốt',
  subjects: [
    SubjectMarkbook(
      subjectId: 1,
      subjectName: 'Toán',
      semester1: SemesterMark(semester: 1, avg: 9.5),
    ),
    SubjectMarkbook(
      subjectId: 2,
      subjectName: 'Văn',
      semester1: SemesterMark(semester: 1, avg: 8.5),
    ),
    SubjectMarkbook(
      subjectId: 3,
      subjectName: 'Anh',
      semester1: SemesterMark(semester: 1, avg: 7.0),
    ),
  ],
);

const StudentMarkbook _classifiedMarkbook = StudentMarkbook(
  studentId: 4,
  studentName: 'Học sinh Test',
  educationLevel: 'HIGH_SCHOOL',
  educationLevelDisplayName: 'THPT',
  conduct: 'Tốt',
  subjects: [
    SubjectMarkbook(
      subjectId: 1,
      subjectName: 'Toán',
      yearAvg: 8.0,
      academicClassification: 'Tốt',
    ),
  ],
  overallClassification: 'Tốt',
);

Widget _wrap(Widget child, {bool isDark = false}) {
  final scheme = isDark
      ? const ColorScheme.dark(
          primary: core.AppColors.primaryDark,
          surface: Color(0xFF101010),
        )
      : const ColorScheme.light(primary: core.AppColors.primary);
  return MaterialApp(
    theme: ThemeData.from(colorScheme: scheme),
    themeAnimationDuration: Duration.zero,
    home: Scaffold(
      body: SingleChildScrollView(
        child: Padding(padding: const EdgeInsets.all(16), child: child),
      ),
    ),
  );
}

MarksHeroKpiCard _kpiCard({
  required int evaluatedCount,
  required int count9,
  required int count8,
  double? avgScore,
}) {
  return MarksHeroKpiCard(
    avgScore: avgScore,
    academicRank: avgScore == null ? 'Chưa có điểm' : 'Giỏi',
    rankIcon: Icons.hourglass_empty_rounded,
    rankColor: core.AppColors.textSub,
    rankBg: core.AppColors.surfaceAlt,
    selectedSemester: 1,
    evaluatedCount: evaluatedCount,
    count9: count9,
    count8: count8,
  );
}

String? _kpiValue(WidgetTester tester, String label) {
  return tester.widget<Text>(find.byKey(ValueKey('kpi-value-$label'))).data;
}

List<String> _rowTexts(WidgetTester tester, Finder criteriaFinder) {
  final row = find
      .ancestor(of: criteriaFinder, matching: find.byType(Row))
      .first;
  return tester
      .widgetList<Text>(find.descendant(of: row, matching: find.byType(Text)))
      .map((text) => text.data)
      .whereType<String>()
      .toList();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('KPI truth', () {
    testWidgets('nhãn và giá trị KPI khớp đại lượng thật', (tester) async {
      await tester.pumpWidget(
        _wrap(_kpiCard(evaluatedCount: 3, count9: 1, count8: 2, avgScore: 9.0)),
      );

      expect(find.text('Số môn đánh giá'), findsOneWidget);
      expect(find.text('Môn đạt ≥ 9.0'), findsOneWidget);
      expect(find.text('Môn đạt ≥ 8.0'), findsOneWidget);

      expect(_kpiValue(tester, 'Số môn đánh giá'), '3');
      expect(_kpiValue(tester, 'Môn đạt ≥ 9.0'), '1');
      expect(_kpiValue(tester, 'Môn đạt ≥ 8.0'), '2');

      expect(find.textContaining('100%'), findsNothing);
      expect(find.textContaining('Tiến độ'), findsNothing);
      expect(find.textContaining('môn 10'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('không có môn đánh giá thì hiển thị —, không phải 0', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(_kpiCard(evaluatedCount: 0, count9: 0, count8: 0)),
      );

      expect(_kpiValue(tester, 'Số môn đánh giá'), '—');
      expect(_kpiValue(tester, 'Môn đạt ≥ 9.0'), '—');
      expect(_kpiValue(tester, 'Môn đạt ≥ 8.0'), '—');
      expect(tester.takeException(), isNull);
    });

    testWidgets('StudentMarksTab tính count9/count8 từ học kỳ đang chọn', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1200, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.from(
            colorScheme: const ColorScheme.light(
              primary: core.AppColors.primary,
            ),
          ),
          home: Scaffold(
            body: StudentMarksTab(
              markbook: _threeSubjectMarkbook,
              level: 'HIGH_SCHOOL',
              classTeacher: 'GVCN',
              rawMarks: const [],
              onRefresh: () async {},
            ),
          ),
        ),
      );

      expect(_kpiValue(tester, 'Số môn đánh giá'), '3');
      expect(_kpiValue(tester, 'Môn đạt ≥ 9.0'), '1');
      expect(_kpiValue(tester, 'Môn đạt ≥ 8.0'), '2');
      expect(find.textContaining('100%'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });

  group('Criteria truth', () {
    testWidgets('PRIMARY không dựng sẵn phẩm chất/năng lực', (tester) async {
      await tester.pumpWidget(
        _wrap(
          const MarksCriteriaCard(level: 'PRIMARY', markbook: _primaryMarkbook),
        ),
      );

      expect(find.text('Chưa có dữ liệu đánh giá'), findsOneWidget);
      expect(find.textContaining('Yêu nước'), findsNothing);
      expect(find.textContaining('Nhân ái'), findsNothing);
      expect(find.textContaining('Tự chủ và tự học'), findsNothing);
      expect(find.textContaining('Đạt (Đ)'), findsNothing);
      expect(find.textContaining('Tốt (T)'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('SECONDARY có empty state rõ nghĩa', (tester) async {
      await tester.pumpWidget(
        _wrap(
          const MarksCriteriaCard(
            level: 'SECONDARY',
            markbook: _noDataMarkbook,
          ),
        ),
      );

      expect(find.text('Chưa có dữ liệu đánh giá'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('conduct null là Chưa đối soát, không phải Đạt/Chưa đạt', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(
          const MarksCriteriaCard(
            level: 'HIGH_SCHOOL',
            markbook: _noDataMarkbook,
          ),
        ),
      );

      final row1 = _rowTexts(
        tester,
        find.text('1. Kết quả rèn luyện đạt mức TỐT'),
      );
      expect(row1, contains('Chưa đối soát'));
      expect(row1, isNot(contains('Đạt')));
      expect(row1, isNot(contains('Chưa đạt')));

      final row2 = _rowTexts(
        tester,
        find.textContaining('2. Các môn nhận xét'),
      );
      expect(row2, contains('Chưa đối soát'));
      expect(row2, isNot(contains('Đạt')));

      final row3 = _rowTexts(
        tester,
        find.textContaining('3. Không có môn học nào dưới 6.5'),
      );
      expect(row3, contains('Chưa đối soát'));
      expect(row3, isNot(contains('Chưa đạt')));

      final row4 = _rowTexts(
        tester,
        find.textContaining('4. Có ít nhất 06 môn đạt ĐTB ≥ 8.0'),
      );
      expect(row4, contains('Chưa đối soát'));
      expect(row4, isNot(contains('Chưa đạt')));

      final row5 = _rowTexts(
        tester,
        find.textContaining('5. Có ít nhất 06 môn đạt ĐTB ≥ 9.0'),
      );
      expect(row5, contains('Chưa đối soát'));
      expect(row5, isNot(contains('Chưa đạt')));
      expect(tester.takeException(), isNull);
    });

    testWidgets('conduct có dữ liệu Tốt thì row 1 là Đạt', (tester) async {
      await tester.pumpWidget(
        _wrap(
          const MarksCriteriaCard(
            level: 'HIGH_SCHOOL',
            markbook: _classifiedMarkbook,
          ),
        ),
      );

      final row1 = _rowTexts(
        tester,
        find.text('1. Kết quả rèn luyện đạt mức TỐT'),
      );
      expect(row1, contains('Đạt'));
      expect(row1, isNot(contains('Chưa đối soát')));
      expect(tester.takeException(), isNull);
    });

    testWidgets('conduct có dữ liệu Khá thì row 1 là Chưa đạt', (tester) async {
      const markbook = StudentMarkbook(
        studentId: 5,
        studentName: 'Học sinh Test',
        educationLevel: 'HIGH_SCHOOL',
        educationLevelDisplayName: 'THPT',
        conduct: 'Khá',
      );
      await tester.pumpWidget(
        _wrap(
          const MarksCriteriaCard(level: 'HIGH_SCHOOL', markbook: markbook),
        ),
      );

      final row1 = _rowTexts(
        tester,
        find.text('1. Kết quả rèn luyện đạt mức TỐT'),
      );
      expect(row1, contains('Chưa đạt'));
      expect(row1, isNot(contains('Chưa đối soát')));
      expect(tester.takeException(), isNull);
    });
  });

  group('Endorsement truth', () {
    testWidgets('không bịa nhận xét, tên giáo viên hay phê duyệt', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(
          const MarksEndorsementCard(
            classTeacher: 'GVCN',
            markbook: _noDataMarkbook,
          ),
        ),
      );

      expect(find.text('Chưa có nhận xét'), findsOneWidget);
      expect(find.text('Chưa đối soát'), findsOneWidget);
      expect(find.text('Chưa có dữ liệu phê duyệt'), findsOneWidget);
      expect(find.textContaining('Em có tinh thần'), findsNothing);
      expect(find.textContaining('GVCN'), findsNothing);
      expect(find.byIcon(Icons.verified), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });

  group('Dark table surface', () {
    testWidgets('MarkbookTableWidget dùng colorScheme.surface, không #1E1E2E', (
      tester,
    ) async {
      const sentinel = Color(0xFF101010);
      await tester.pumpWidget(
        _wrap(
          const MarkbookTableWidget(markbook: _classifiedMarkbook),
          isDark: true,
        ),
      );

      // Nền bảng được tô bằng TableRow.decoration (BoxDecoration), không phải
      // Container, nên đọc trực tiếp từ các TableRow của Table.
      final tables = tester.widgetList<Table>(find.byType(Table));
      final colors = tables
          .expand((table) => table.children)
          .map((row) => row.decoration)
          .whereType<BoxDecoration>()
          .map((decoration) => decoration.color)
          .toList();

      expect(colors, contains(sentinel));
      expect(colors, isNot(contains(const Color(0xFF1E1E2E))));
      expect(tester.takeException(), isNull);
    });
  });

  group('Adaptive 3-level Markbook Demo Data', () {
    test('buildAdaptiveMarkbook resolves PRIMARY, SECONDARY, HIGH_SCHOOL from grade even without educationLevel', () {
      final primary = StudentDemoData.buildAdaptiveMarkbook({'grade': '1', 'name': 'An'});
      expect(primary.educationLevel, equals('PRIMARY'));
      expect(primary.subjects.length, equals(9));
      expect(primary.subjects.first.semester1, isNotNull);
      expect(primary.subjects.first.semester2, isNotNull);
      expect(primary.subjects.first.yearAvg, isNotNull);

      final secondary = StudentDemoData.buildAdaptiveMarkbook({'grade': '6', 'name': 'Bình'});
      expect(secondary.educationLevel, equals('SECONDARY'));
      expect(secondary.subjects.length, equals(11));
      expect(secondary.subjects.first.semester1, isNotNull);
      expect(secondary.subjects.first.semester2, isNotNull);
      expect(secondary.subjects.first.yearAvg, isNotNull);

      final high = StudentDemoData.buildAdaptiveMarkbook({'grade': '10', 'name': 'Chi'});
      expect(high.educationLevel, equals('HIGH_SCHOOL'));
      expect(high.subjects, isNotEmpty);
      expect(high.subjects.first.semester1, isNotNull);
      expect(high.subjects.first.semester2, isNotNull);
      expect(high.subjects.first.yearAvg, isNotNull);
    });

    testWidgets('mặc định hiển thị bảng lưới ô vuông học bạ và chuyển sang thẻ mở rộng vẫn mở sẵn', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1200, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      const gridMarkbook = StudentMarkbook(
        studentId: 9,
        studentName: 'Học sinh Grid',
        educationLevel: 'HIGH_SCHOOL',
        educationLevelDisplayName: 'THPT',
        subjects: [
          SubjectMarkbook(
            subjectId: 1,
            subjectName: 'Toán',
            semester1: SemesterMark(
              semester: 1,
              txScores: [9.0, 10.0, 9.5],
              gkScore: 9.0,
              ckScore: 9.5,
              avg: 9.4,
            ),
          ),
          SubjectMarkbook(
            subjectId: 2,
            subjectName: 'Văn',
            semester1: SemesterMark(semester: 1, avg: 8.5),
          ),
          SubjectMarkbook(
            subjectId: 3,
            subjectName: 'Anh',
            semester1: SemesterMark(semester: 1, avg: 7.0),
          ),
        ],
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.from(
            colorScheme: const ColorScheme.light(primary: core.AppColors.primary),
          ),
          themeAnimationDuration: Duration.zero,
          home: Scaffold(
            body: StudentMarksTab(
              markbook: gridMarkbook,
              level: 'HIGH_SCHOOL',
              classTeacher: 'Cô Hoa',
              rawMarks: const [],
              onRefresh: () async {},
            ),
          ),
        ),
      );
      await tester.pump();

      // Mặc định là bảng lưới Table với các ô TX tách rời (9, 10, 9.5)
      expect(find.byType(Table), findsOneWidget);
      expect(find.text('Điểm TX (HK1)'), findsOneWidget);
      expect(find.text('10'), findsOneWidget);

      // Chuyển sang chế độ thẻ mở rộng
      await tester.tap(find.byIcon(Icons.view_agenda_outlined));
      await tester.pump();

      expect(find.byIcon(Icons.keyboard_arrow_up), findsNWidgets(3));
      expect(find.byIcon(Icons.keyboard_arrow_down), findsNothing);

      await tester.ensureVisible(find.text('Toán'));
      await tester.tap(find.text('Toán'));
      await tester.pump();

      expect(find.byIcon(Icons.keyboard_arrow_down), findsOneWidget);
      expect(find.byIcon(Icons.keyboard_arrow_up), findsNWidgets(2));
      expect(tester.takeException(), isNull);
    });
  });
}
