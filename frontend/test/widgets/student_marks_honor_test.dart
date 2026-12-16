import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ashadeep/core/models/markbook.dart';
import 'package:ashadeep/core/theme/app_colors.dart';
import 'package:ashadeep/features/student/widgets/marks/marks_honor_banner.dart';
import 'package:ashadeep/features/student/widgets/marks/student_marks_tab.dart';

const _bannerKey = Key('student_marks_honor_banner');

const StudentMarkbook _honorMarkbook = StudentMarkbook(
  studentId: 1,
  studentName: 'Học sinh Test',
  educationLevel: 'HIGH_SCHOOL',
  educationLevelDisplayName: 'THPT',
  honorTitle: 'Học sinh Giỏi',
  subjects: [SubjectMarkbook(subjectId: 1, subjectName: 'Toán', yearAvg: 8.5)],
);

const StudentMarkbook _noHonorMarkbook = StudentMarkbook(
  studentId: 2,
  studentName: 'Học sinh Test',
  educationLevel: 'HIGH_SCHOOL',
  educationLevelDisplayName: 'THPT',
  subjects: [SubjectMarkbook(subjectId: 1, subjectName: 'Toán', yearAvg: 8.5)],
);

Widget _wrap(Widget child) {
  return MaterialApp(
    theme: ThemeData.from(
      colorScheme: const ColorScheme.light(primary: AppColors.primary),
    ),
    home: Scaffold(body: SingleChildScrollView(child: child)),
  );
}

Widget _wrapTab(StudentMarkbook markbook) {
  return MaterialApp(
    theme: ThemeData.from(
      colorScheme: const ColorScheme.light(primary: AppColors.primary),
    ),
    home: Scaffold(
      body: StudentMarksTab(
        markbook: markbook,
        level: 'HIGH_SCHOOL',
        classTeacher: 'GVCN',
        rawMarks: const [],
        onRefresh: () async {},
      ),
    ),
  );
}

TextSpan _bannerSpan(WidgetTester tester) {
  final rich = tester.widget<RichText>(
    find.descendant(
      of: find.byKey(_bannerKey),
      matching: find.byWidgetPredicate(
        (widget) =>
            widget is RichText &&
            widget.text.toPlainText().contains('Danh hiệu khen thưởng:'),
      ),
    ),
  );
  return rich.text as TextSpan;
}

TextSpan _leafSpan(TextSpan root, String text) {
  TextSpan? found;
  void visit(InlineSpan span) {
    if (span is! TextSpan) return;
    if (span.text == text) found = span;
    span.children?.forEach(visit);
  }

  visit(root);
  return found!;
}

void main() {
  group('MarksHonorBanner', () {
    testWidgets('render copy, gradient và token honor', (tester) async {
      await tester.pumpWidget(
        _wrap(const MarksHonorBanner(honorTitle: 'Học sinh Giỏi')),
      );

      expect(find.byKey(_bannerKey), findsOneWidget);

      final container = tester.widget<Container>(find.byKey(_bannerKey));
      final decoration = container.decoration! as BoxDecoration;
      final gradient = decoration.gradient! as LinearGradient;
      expect(gradient.colors, [
        AppColors.honorGradientStart,
        AppColors.honorGradientEnd,
      ]);
      expect((decoration.border! as Border).top.color, AppColors.honorBorder);

      final span = _bannerSpan(tester);
      expect(span.toPlainText(), 'Danh hiệu khen thưởng: Học sinh Giỏi');

      final label = _leafSpan(span, 'Danh hiệu khen thưởng: ');
      expect(label.style?.color, AppColors.honorText);
      expect(label.style?.letterSpacing, 0);

      final title = _leafSpan(span, 'Học sinh Giỏi');
      expect(title.style?.color, AppColors.honorTitleText);
      expect(title.style?.fontWeight, FontWeight.w700);
      expect(title.style?.letterSpacing, 0);
      expect(tester.takeException(), isNull);
    });

    testWidgets('honorTitle rỗng thì không render banner', (tester) async {
      await tester.pumpWidget(_wrap(const MarksHonorBanner(honorTitle: '   ')));

      expect(find.byKey(_bannerKey), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });

  group('StudentMarksTab honor', () {
    testWidgets('có honorTitle thì hiện banner', (tester) async {
      tester.view.physicalSize = const Size(1200, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(_wrapTab(_honorMarkbook));

      expect(find.byKey(_bannerKey), findsOneWidget);
      expect(
        find.textContaining('Học sinh Giỏi', findRichText: true),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('không có honorTitle thì ẩn banner', (tester) async {
      tester.view.physicalSize = const Size(1200, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(_wrapTab(_noHonorMarkbook));

      expect(find.byKey(_bannerKey), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });
}
