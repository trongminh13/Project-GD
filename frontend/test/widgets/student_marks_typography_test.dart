import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ashadeep/core/models/markbook.dart';
import 'package:ashadeep/core/theme/app_colors.dart';
import 'package:ashadeep/features/student/widgets/marks/marks_criteria_card.dart';
import 'package:ashadeep/features/student/widgets/marks/marks_endorsement_card.dart';
import 'package:ashadeep/features/student/widgets/marks/marks_hero_kpi_card.dart';

const StudentMarkbook _highSchoolMarkbook = StudentMarkbook(
  studentId: 1,
  studentName: 'Học sinh Test',
  educationLevel: 'HIGH_SCHOOL',
  educationLevelDisplayName: 'THPT',
  conduct: 'Tốt',
  subjects: [
    SubjectMarkbook(subjectId: 1, subjectName: 'Toán', yearAvg: 9.0),
    SubjectMarkbook(subjectId: 2, subjectName: 'Văn', yearAvg: 8.0),
  ],
);

Widget _wrap(Widget child) {
  return MaterialApp(
    theme: ThemeData.from(
      colorScheme: const ColorScheme.light(primary: AppColors.primary),
    ),
    home: Scaffold(
      body: SingleChildScrollView(
        child: Padding(padding: const EdgeInsets.all(16), child: child),
      ),
    ),
  );
}

Iterable<Text> _texts(WidgetTester tester) =>
    tester.widgetList<Text>(find.byType(Text));

void _expectWeightAtMost(WidgetTester tester, int maxWeight) {
  for (final text in _texts(tester)) {
    final weight = text.style?.fontWeight;
    expect(weight, isNotNull, reason: 'Text "${text.data}" thiếu fontWeight');
    expect(
      weight!.value,
      lessThanOrEqualTo(maxWeight),
      reason: 'Text "${text.data}" vượt quá w$maxWeight',
    );
  }
}

void _expectNoTracking(WidgetTester tester) {
  final texts = _texts(tester).toList();
  expect(texts, isNotEmpty, reason: 'Không tìm thấy Text để kiểm tra tracking');
  for (final text in texts) {
    expect(
      text.style?.letterSpacing,
      0,
      reason: 'Text "${text.data}" phải khai báo letterSpacing: 0',
    );
  }
}

int _w900Count(WidgetTester tester) {
  return _texts(
    tester,
  ).where((text) => text.style?.fontWeight == FontWeight.w900).length;
}

void main() {
  group('Markbook typography', () {
    testWidgets('Hero KPI: số ĐTB là w900 duy nhất, label sentence case', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(
          MarksHeroKpiCard(
            avgScore: 9.0,
            academicRank: 'Xuất sắc',
            rankIcon: Icons.emoji_events_rounded,
            rankColor: AppColors.performanceTextLightOf('Xuất sắc'),
            rankBg: AppColors.surfaceAlt,
            selectedSemester: 1,
            evaluatedCount: 3,
            count9: 1,
            count8: 2,
          ),
        ),
      );

      final sectionLabel = tester.widget<Text>(
        find.text('Điểm trung bình học kỳ I'),
      );
      expect(sectionLabel.style?.fontWeight, FontWeight.w600);
      expect(sectionLabel.style?.letterSpacing, 0);

      final average = tester.widget<Text>(find.text('9.0'));
      expect(average.style?.fontWeight, FontWeight.w900);

      final kpiLabel = tester.widget<Text>(find.text('Số môn đánh giá'));
      expect(kpiLabel.style?.fontWeight, FontWeight.w600);
      expect(kpiLabel.style?.letterSpacing, 0);

      final kpiValue = tester.widget<Text>(find.text('3'));
      expect(kpiValue.style?.fontWeight, FontWeight.w700);
      expect(kpiValue.style?.letterSpacing, 0);

      expect(_w900Count(tester), 1);
      _expectNoTracking(tester);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Criteria: title/header sentence case, không còn w900', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(
          const MarksCriteriaCard(
            level: 'HIGH_SCHOOL',
            markbook: _highSchoolMarkbook,
          ),
        ),
      );

      final title = tester.widget<Text>(
        find.text('Tiêu chuẩn danh hiệu THPT (TT 22/2021)'),
      );
      expect(title.style?.fontWeight, FontWeight.w700);

      final criteriaHeader = tester.widget<Text>(
        find.text('Tiêu chí xét danh hiệu (TT 22/2021)'),
      );
      expect(criteriaHeader.style?.fontWeight, FontWeight.w600);
      expect(criteriaHeader.style?.letterSpacing, 0);

      final resultHeader = tester.widget<Text>(find.text('Kết quả đối soát'));
      expect(resultHeader.style?.fontWeight, FontWeight.w600);
      expect(resultHeader.style?.letterSpacing, 0);

      expect(find.text('1. Kết quả rèn luyện đạt mức TỐT'), findsOneWidget);
      expect(find.textContaining('Rèn luyện'), findsNothing);

      _expectWeightAtMost(tester, 700);
      _expectNoTracking(tester);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Endorsement: title sentence case, không còn w900/tracking', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(
          const MarksEndorsementCard(
            classTeacher: '',
            markbook: _highSchoolMarkbook,
          ),
        ),
      );

      final title = tester.widget<Text>(
        find.text('Đánh giá rèn luyện & khen thưởng'),
      );
      expect(title.style?.fontWeight, FontWeight.w700);

      final label = tester.widget<Text>(
        find.text('Xếp loại rèn luyện / hạnh kiểm:'),
      );
      expect(label.style?.fontSize, 13);

      _expectWeightAtMost(tester, 700);
      _expectNoTracking(tester);
      expect(tester.takeException(), isNull);
    });
  });
}
