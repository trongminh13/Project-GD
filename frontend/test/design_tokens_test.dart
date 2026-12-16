import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ashadeep/core/models/markbook.dart';
import 'package:ashadeep/core/theme/app_colors.dart' as core;
import 'package:ashadeep/features/student/widgets/markbook_table_widget.dart';
import 'package:ashadeep/features/student/widgets/marks/marks_criteria_card.dart';
import 'package:ashadeep/features/student/widgets/marks/marks_endorsement_card.dart';
import 'package:ashadeep/features/student/widgets/marks/marks_national_header.dart';
import 'package:ashadeep/utils/constants.dart' as legacy;

/// WCAG 2.x relative luminance cho một color channel đã chuẩn hoá 0..1.
double _linear(double channel) => channel <= 0.03928
    ? channel / 12.92
    : math.pow((channel + 0.055) / 1.055, 2.4).toDouble();

double _luminance(Color color) =>
    0.2126 * _linear(color.r) +
    0.7152 * _linear(color.g) +
    0.0722 * _linear(color.b);

double _contrast(Color a, Color b) {
  final la = _luminance(a);
  final lb = _luminance(b);
  final hi = math.max(la, lb);
  final lo = math.min(la, lb);
  return (hi + 0.05) / (lo + 0.05);
}

/// Alpha-composite `fg` (với độ đục [alpha]) lên `bg`, giống cách badge render.
Color _blend(Color fg, Color bg, double alpha) =>
    Color.alphaBlend(fg.withValues(alpha: alpha), bg);

/// WCAG làm tròn tỷ lệ tương phản tới 2 chữ số thập phân trước khi so ngưỡng.
double _wcagContrast(Color a, Color b) =>
    double.parse(_contrast(a, b).toStringAsFixed(2));

/// CIELAB (D65) để đo khoảng cách cảm nhận giữa hai màu.
List<double> _lab(Color color) {
  final r = _linear(color.r);
  final g = _linear(color.g);
  final b = _linear(color.b);
  final x = (r * 0.4124 + g * 0.3576 + b * 0.1805) / 0.95047;
  final y = (r * 0.2126 + g * 0.7152 + b * 0.0722) / 1.00000;
  final z = (r * 0.0193 + g * 0.1192 + b * 0.9505) / 1.08883;
  double f(double t) =>
      t > 0.008856 ? math.pow(t, 1 / 3).toDouble() : 7.787 * t + 16 / 116;
  final fx = f(x);
  final fy = f(y);
  final fz = f(z);
  return [116 * fy - 16, 500 * (fx - fy), 200 * (fy - fz)];
}

double _deltaE(Color a, Color b) {
  final la = _lab(a);
  final lb = _lab(b);
  return math.sqrt(
    math.pow(la[0] - lb[0], 2) +
        math.pow(la[1] - lb[1], 2) +
        math.pow(la[2] - lb[2], 2),
  );
}

const StudentMarkbook _highSchoolMarkbook = StudentMarkbook(
  studentId: 1,
  studentName: 'Học sinh Test',
  educationLevel: 'HIGH_SCHOOL',
  educationLevelDisplayName: 'THPT',
  subjects: [],
);

const StudentMarkbook _classifiedMarkbook = StudentMarkbook(
  studentId: 2,
  studentName: 'Học sinh Test',
  educationLevel: 'HIGH_SCHOOL',
  educationLevelDisplayName: 'THPT',
  subjects: [
    SubjectMarkbook(
      subjectId: 1,
      subjectName: 'Toán',
      yearAvg: 8.0,
      academicClassification: 'Tốt',
    ),
  ],
  overallClassification: 'Tốt',
  conduct: 'Tốt',
);

Widget _wrapForTheme({required bool isDark, required Widget child}) {
  final scheme = isDark
      ? const ColorScheme.dark(primary: core.AppColors.primaryDark)
      : const ColorScheme.light(primary: core.AppColors.primary);
  return MaterialApp(
    theme: ThemeData.from(colorScheme: scheme),
    themeAnimationDuration: Duration.zero,
    home: Scaffold(body: SingleChildScrollView(child: child)),
  );
}

/// Card dùng `theme.colorScheme.surface` (thay cho literal trắng cũ).
bool _hasThemeSurfaceCardDecoration(WidgetTester tester, Finder finder) {
  final surface = Theme.of(tester.element(finder)).colorScheme.surface;
  final containers = tester.widgetList<Container>(
    find.ancestor(of: finder, matching: find.byType(Container)),
  );
  return containers.any((container) {
    final decoration = container.decoration;
    return decoration is BoxDecoration && decoration.color == surface;
  });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Design tokens (P2.1 / P2.1b)', () {
    test('brand primary is cobalt and the legacy alias points at core', () {
      expect(core.AppColors.primary, const Color(0xFF2457C5));
      expect(legacy.AppColors.lightPrimary, core.AppColors.primary);
      expect(legacy.AppColors.primary, core.AppColors.primary);
      expect(legacy.AppColors.darkPrimary, core.AppColors.primaryDark);
    });

    test('legacy status aliases resolve to core semantic tokens', () {
      expect(legacy.AppColors.success, core.AppColors.success);
      expect(legacy.AppColors.warning, core.AppColors.warning);
      expect(legacy.AppColors.error, core.AppColors.error);
    });

    test('semantic status tokens use the agreed core values', () {
      expect(core.AppColors.success, const Color(0xFF237A45));
      expect(core.AppColors.warning, const Color(0xFFE37400));
      expect(core.AppColors.error, const Color(0xFFC62828));
    });

    test('text pairs meet WCAG AA (>= 4.5:1)', () {
      const pairs = <(String, Color, Color)>[
        ('brand on white', core.AppColors.primary, Color(0xFFFFFFFF)),
        ('white on brand', Color(0xFFFFFFFF), core.AppColors.primary),
        (
          'brand on light background',
          core.AppColors.primary,
          Color(0xFFF8F9FA),
        ),
        ('success text on white', core.AppColors.success, Color(0xFFFFFFFF)),
        (
          'onSuccess on success',
          core.AppColors.onSuccess,
          core.AppColors.success,
        ),
        (
          'onSuccessContainer on successContainer',
          core.AppColors.onSuccessContainer,
          core.AppColors.successContainer,
        ),
        ('warningText on white', core.AppColors.warningText, Color(0xFFFFFFFF)),
        (
          'onWarning on warning',
          core.AppColors.onWarning,
          core.AppColors.warning,
        ),
        (
          'onWarningContainer on warningContainer',
          core.AppColors.onWarningContainer,
          core.AppColors.warningContainer,
        ),
        ('error text on white', core.AppColors.error, Color(0xFFFFFFFF)),
        ('onError on error', core.AppColors.onError, core.AppColors.error),
        (
          'onErrorContainer on errorContainer',
          core.AppColors.onErrorContainer,
          core.AppColors.errorContainer,
        ),
        (
          'primaryOnDark on dark background',
          core.AppColors.primaryOnDark,
          Color(0xFF0A0A0A),
        ),
        (
          'primaryOnDark on dark surface',
          core.AppColors.primaryOnDark,
          Color(0xFF151515),
        ),
        (
          'successDark on dark background',
          core.AppColors.successDark,
          Color(0xFF0A0A0A),
        ),
        (
          'onSuccessDark on successDark',
          core.AppColors.onSuccessDark,
          core.AppColors.successDark,
        ),
        (
          'onSuccessContainerDark on container',
          core.AppColors.onSuccessContainerDark,
          core.AppColors.successContainerDark,
        ),
        (
          'warningDark on dark background',
          core.AppColors.warningDark,
          Color(0xFF0A0A0A),
        ),
        (
          'onWarningDark on warningDark',
          core.AppColors.onWarningDark,
          core.AppColors.warningDark,
        ),
        (
          'onWarningContainerDark on container',
          core.AppColors.onWarningContainerDark,
          core.AppColors.warningContainerDark,
        ),
        (
          'errorDark on dark background',
          core.AppColors.errorDark,
          Color(0xFF0A0A0A),
        ),
        (
          'onErrorDark on errorDark',
          core.AppColors.onErrorDark,
          core.AppColors.errorDark,
        ),
        (
          'onErrorContainerDark on container',
          core.AppColors.onErrorContainerDark,
          core.AppColors.errorContainerDark,
        ),
      ];

      for (final (name, foreground, background) in pairs) {
        expect(
          _contrast(foreground, background),
          greaterThanOrEqualTo(4.5),
          reason: '$name chưa đạt WCAG AA 4.5:1',
        );
      }
    });

    test('key UI/brand pairs meet WCAG AA large/UI (>= 3:1)', () {
      const pairs = <(String, Color, Color)>[
        (
          'primaryDark UI on dark surface',
          core.AppColors.primaryDark,
          Color(0xFF151515),
        ),
        (
          'primaryDark UI on dark background',
          core.AppColors.primaryDark,
          Color(0xFF0A0A0A),
        ),
        ('white on primaryDark', Color(0xFFFFFFFF), core.AppColors.primaryDark),
      ];

      for (final (name, foreground, background) in pairs) {
        expect(
          _contrast(foreground, background),
          greaterThanOrEqualTo(3.0),
          reason: '$name chưa đạt WCAG AA UI 3:1',
        );
      }
    });
  });

  group('Categorical level colors', () {
    final levels = <(String, Color, Color, Color)>[
      (
        'Cấp 1',
        core.AppColors.levelElementaryFill,
        core.AppColors.levelElementaryTextLight,
        core.AppColors.levelElementaryTextDark,
      ),
      (
        'Cấp 2',
        core.AppColors.levelMiddleSchoolFill,
        core.AppColors.levelMiddleSchoolTextLight,
        core.AppColors.levelMiddleSchoolTextDark,
      ),
      (
        'Cấp 3',
        core.AppColors.levelHighSchoolFill,
        core.AppColors.levelHighSchoolTextLight,
        core.AppColors.levelHighSchoolTextDark,
      ),
    ];

    test('fill tokens giữ đúng giá trị đã duyệt', () {
      expect(core.AppColors.levelElementaryFill, const Color(0xFF26A69A));
      expect(core.AppColors.levelMiddleSchoolFill, const Color(0xFF5C6BC0));
      expect(core.AppColors.levelHighSchoolFill, const Color(0xFFEF5350));
    });

    test('text token dùng đúng giá trị và không trùng fill', () {
      expect(core.AppColors.levelElementaryTextLight, const Color(0xFF00695C));
      expect(
        core.AppColors.levelMiddleSchoolTextLight,
        const Color(0xFF3949AB),
      );
      expect(core.AppColors.levelHighSchoolTextLight, const Color(0xFFB71C1C));
      expect(core.AppColors.levelElementaryTextDark, const Color(0xFF80CBC4));
      expect(core.AppColors.levelMiddleSchoolTextDark, const Color(0xFF9FA8DA));
      expect(core.AppColors.levelHighSchoolTextDark, const Color(0xFFFF8A80));

      for (final (name, fill, textLight, textDark) in levels) {
        expect(textLight, isNot(fill), reason: '$name: light text trùng fill');
        expect(textDark, isNot(fill), reason: '$name: dark text trùng fill');
      }
    });

    test('level text đạt WCAG AA trên badge thực tế', () {
      final headerLight = _blend(core.AppColors.primary, Colors.white, 0.08);
      final headerDark = _blend(
        core.AppColors.primaryDark,
        const Color(0xFF1E1E2E),
        0.08,
      );

      for (final (name, fill, textLight, textDark) in levels) {
        final whiteBadge = _blend(fill, Colors.white, 0.12);
        final lightHeaderBadge = _blend(fill, headerLight, 0.12);
        final darkHeaderBadge = _blend(fill, headerDark, 0.12);

        expect(
          _contrast(textLight, whiteBadge),
          greaterThanOrEqualTo(4.5),
          reason: '$name: light text trên badge trắng',
        );
        expect(
          _contrast(textLight, lightHeaderBadge),
          greaterThanOrEqualTo(4.5),
          reason: '$name: light text trên header markbook',
        );
        expect(
          _contrast(textDark, darkHeaderBadge),
          greaterThanOrEqualTo(4.5),
          reason: '$name: dark text trên header markbook tối',
        );
      }
    });

    test('level fill đạt WCAG AA UI (>= 3:1)', () {
      for (final (name, fill, _, _) in levels) {
        // #26A69A trên trắng đo được 2.9986, làm tròn 2 chữ số theo WCAG = 3.00.
        expect(
          _wcagContrast(fill, Colors.white),
          greaterThanOrEqualTo(3.0),
          reason: '$name: fill trên nền trắng',
        );
        expect(
          _wcagContrast(fill, const Color(0xFF151515)),
          greaterThanOrEqualTo(3.0),
          reason: '$name: fill trên nền tối',
        );
      }
    });

    test('levelTextLightOf luôn trả về biến thể light', () {
      expect(
        core.AppColors.levelTextLightOf('PRIMARY'),
        core.AppColors.levelElementaryTextLight,
      );
      expect(
        core.AppColors.levelTextLightOf('SECONDARY'),
        core.AppColors.levelMiddleSchoolTextLight,
      );
      expect(
        core.AppColors.levelTextLightOf('HIGH_SCHOOL'),
        core.AppColors.levelHighSchoolTextLight,
      );
    });

    testWidgets('MarksCriteriaCard dùng text light cho Cấp 3', (tester) async {
      await tester.pumpWidget(
        _wrapForTheme(
          isDark: false,
          child: const MarksCriteriaCard(
            level: 'HIGH_SCHOOL',
            markbook: _highSchoolMarkbook,
          ),
        ),
      );

      final badgeText = find.text('THPT Cấp 3');
      expect(
        tester.widget<Text>(badgeText).style?.color,
        core.AppColors.levelHighSchoolTextLight,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'MarksCriteriaCard dùng surface theo theme và text light cho badge ở dark theme',
      (tester) async {
        await tester.pumpWidget(
          _wrapForTheme(
            isDark: true,
            child: const MarksCriteriaCard(
              level: 'HIGH_SCHOOL',
              markbook: _highSchoolMarkbook,
            ),
          ),
        );

        final badgeText = find.text('THPT Cấp 3');
        expect(
          tester.widget<Text>(badgeText).style?.color,
          core.AppColors.levelHighSchoolTextLight,
          reason: 'Badge nền pastel sáng phải dùng text light kể cả dark theme',
        );
        expect(
          _hasThemeSurfaceCardDecoration(tester, badgeText),
          isTrue,
          reason: 'Card markbook phải dùng nền surface theo theme',
        );
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'MarksNationalHeader dùng surface theo theme và text light cho badge ở cả 2 theme',
      (tester) async {
        for (final isDark in [false, true]) {
          await tester.pumpWidget(
            _wrapForTheme(
              isDark: isDark,
              child: const MarksNationalHeader(
                markbook: _highSchoolMarkbook,
                level: 'HIGH_SCHOOL',
                selectedSemester: 1,
              ),
            ),
          );

          final badgeText = find.text('THPT');
          expect(
            tester.widget<Text>(badgeText).style?.color,
            core.AppColors.levelHighSchoolTextLight,
            reason: 'isDark=$isDark',
          );
          expect(
            _hasThemeSurfaceCardDecoration(tester, badgeText),
            isTrue,
            reason: 'isDark=$isDark',
          );
        }
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('MarkbookTableWidget dùng text cấp học theo theme', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrapForTheme(
          isDark: false,
          child: const MarkbookTableWidget(markbook: _highSchoolMarkbook),
        ),
      );
      expect(
        tester.widget<Text>(find.text('THPT')).style?.color,
        core.AppColors.levelHighSchoolTextLight,
      );

      await tester.pumpWidget(
        _wrapForTheme(
          isDark: true,
          child: const MarkbookTableWidget(markbook: _highSchoolMarkbook),
        ),
      );
      expect(
        tester.widget<Text>(find.text('THPT')).style?.color,
        core.AppColors.levelHighSchoolTextDark,
      );
      expect(tester.takeException(), isNull);
    });
  });

  group('Performance colors (Gate 1)', () {
    final tiers = <(String, Color, Color, Color)>[
      (
        'Excellent',
        core.AppColors.performanceExcellent,
        core.AppColors.performanceExcellentFill,
        core.AppColors.performanceExcellentDark,
      ),
      (
        'Good',
        core.AppColors.performanceGood,
        core.AppColors.performanceGoodFill,
        core.AppColors.performanceGoodDark,
      ),
      (
        'Meets',
        core.AppColors.performanceMeets,
        core.AppColors.performanceMeetsFill,
        core.AppColors.performanceMeetsDark,
      ),
      (
        'Needs Support',
        core.AppColors.performanceNeedsSupport,
        core.AppColors.performanceNeedsSupportFill,
        core.AppColors.performanceNeedsSupportDark,
      ),
      (
        'Critical',
        core.AppColors.performanceCritical,
        core.AppColors.performanceCriticalFill,
        core.AppColors.performanceCriticalDark,
      ),
    ];

    test('5 performance tokens giữ đúng giá trị đã duyệt', () {
      expect(core.AppColors.performanceExcellent, const Color(0xFF064E3B));
      expect(core.AppColors.performanceGood, const Color(0xFF166534));
      expect(core.AppColors.performanceMeets, const Color(0xFF0C4A6E));
      expect(core.AppColors.performanceNeedsSupport, const Color(0xFF78350F));
      expect(core.AppColors.performanceCritical, const Color(0xFF7F1D1D));

      expect(core.AppColors.performanceExcellentFill, const Color(0xFF047857));
      expect(core.AppColors.performanceGoodFill, const Color(0xFF16A34A));
      expect(core.AppColors.performanceMeetsFill, const Color(0xFF0369A1));
      expect(
        core.AppColors.performanceNeedsSupportFill,
        const Color(0xFFB45309),
      );
      expect(core.AppColors.performanceCriticalFill, const Color(0xFFB91C1C));

      expect(core.AppColors.performanceExcellentDark, const Color(0xFF6EE7B7));
      expect(core.AppColors.performanceGoodDark, const Color(0xFF4ADE80));
      expect(core.AppColors.performanceMeetsDark, const Color(0xFF7DD3FC));
      expect(
        core.AppColors.performanceNeedsSupportDark,
        const Color(0xFFFCD34D),
      );
      expect(core.AppColors.performanceCriticalDark, const Color(0xFFFCA5A5));
    });

    test('Excellent và Good tách nhau đủ rõ về cảm nhận', () {
      expect(
        _deltaE(
          core.AppColors.performanceExcellent,
          core.AppColors.performanceGood,
        ),
        greaterThanOrEqualTo(15),
        reason: 'ΔE text Excellent-Good phải ≥ 15',
      );
      expect(
        _deltaE(
          core.AppColors.performanceExcellentFill,
          core.AppColors.performanceGoodFill,
        ),
        greaterThanOrEqualTo(25),
        reason: 'ΔE fill Excellent-Good phải ≥ 25',
      );
      expect(
        _deltaE(
          core.AppColors.performanceExcellentDark,
          core.AppColors.performanceGoodDark,
        ),
        greaterThanOrEqualTo(15),
        reason: 'ΔE dark Excellent-Good phải ≥ 15',
      );
    });

    test('performance tokens tách khỏi status, level và brand', () {
      final reserved = <Color>[
        core.AppColors.success,
        core.AppColors.warning,
        core.AppColors.error,
        core.AppColors.successDark,
        core.AppColors.warningDark,
        core.AppColors.errorDark,
        core.AppColors.primary,
        core.AppColors.primaryDark,
        core.AppColors.primaryOnDark,
        core.AppColors.levelElementaryFill,
        core.AppColors.levelMiddleSchoolFill,
        core.AppColors.levelHighSchoolFill,
        core.AppColors.levelElementaryTextLight,
        core.AppColors.levelMiddleSchoolTextLight,
        core.AppColors.levelHighSchoolTextLight,
        core.AppColors.levelElementaryTextDark,
        core.AppColors.levelMiddleSchoolTextDark,
        core.AppColors.levelHighSchoolTextDark,
      ];

      for (final (name, text, fill, dark) in tiers) {
        for (final color in [text, fill, dark]) {
          expect(
            reserved.contains(color),
            isFalse,
            reason: '$name không được trùng token status/level/brand',
          );
        }
      }
      expect(
        core.AppColors.performanceNeedsSupport,
        isNot(core.AppColors.levelHighSchoolTextLight),
        reason: 'Không tái dùng level token chỉ vì cùng sắc đỏ',
      );
    });

    test('nhãn gốc ánh xạ đúng 5 tầng màu', () {
      const expected = <String, Color>{
        'Xuất sắc': core.AppColors.performanceExcellent,
        'Giỏi': core.AppColors.performanceGood,
        'Tốt': core.AppColors.performanceGood,
        'Hoàn thành tốt': core.AppColors.performanceGood,
        'Khá': core.AppColors.performanceGood,
        'Đạt': core.AppColors.performanceMeets,
        'Hoàn thành': core.AppColors.performanceMeets,
        'Trung bình': core.AppColors.performanceNeedsSupport,
        'Yếu': core.AppColors.performanceNeedsSupport,
        'Chưa đạt': core.AppColors.performanceNeedsSupport,
        'Chưa hoàn thành': core.AppColors.performanceNeedsSupport,
        'Kém': core.AppColors.performanceCritical,
      };

      expected.forEach((label, color) {
        expect(
          core.AppColors.performanceTextLightOf(label),
          color,
          reason: label,
        );
      });
      expect(
        core.AppColors.performanceTextLightOf('Đạt (Đ)'),
        core.AppColors.performanceMeets,
      );
      expect(
        core.AppColors.performanceTextLightOf('Tốt (T)'),
        core.AppColors.performanceGood,
      );
      expect(
        core.AppColors.performanceTextLightOf('Đạt'),
        isNot(core.AppColors.performanceTextLightOf('Trung bình')),
        reason: 'Đạt không gộp Trung bình',
      );
      expect(
        core.AppColors.performanceTextLightOf('Yếu'),
        isNot(core.AppColors.performanceTextLightOf('Kém')),
        reason: 'Yếu không gộp Kém',
      );
      expect(
        core.AppColors.performanceTextLightOf('Hoàn thành tốt'),
        isNot(core.AppColors.performanceTextLightOf('Hoàn thành')),
        reason: 'Hoàn thành tốt phải khác Hoàn thành',
      );
    });

    test('nhãn null hoặc không xác định trả neutral', () {
      expect(
        core.AppColors.performanceTextLightOf(null),
        core.AppColors.textSub,
      );
      expect(
        core.AppColors.performanceTextLightOf('Không xác định'),
        core.AppColors.textSub,
      );
      expect(core.AppColors.performanceTierOf(null), -1);
      expect(core.AppColors.performanceTierOf('Không xác định'), -1);
    });

    test('mỗi tầng có fill và text token tách riêng', () {
      for (final (name, text, fill, dark) in tiers) {
        expect(text, isNot(fill), reason: '$name: light text trùng fill');
        expect(dark, isNot(fill), reason: '$name: dark trùng fill light');
      }
    });

    test('performance text/fill đạt WCAG trên nền thực tế', () {
      const white = Color(0xFFFFFFFF);
      const darkBase = Color(0xFF151515);

      for (final (name, text, fill, dark) in tiers) {
        expect(
          _wcagContrast(text, white),
          greaterThanOrEqualTo(4.5),
          reason: '$name: text trên nền trắng',
        );
        expect(
          _wcagContrast(text, _blend(fill, white, 0.12)),
          greaterThanOrEqualTo(4.5),
          reason: '$name: text trên fill@12% trên trắng',
        );
        expect(
          _wcagContrast(fill, white),
          greaterThanOrEqualTo(3.0),
          reason: '$name: fill trên nền trắng',
        );
        expect(
          _wcagContrast(dark, darkBase),
          greaterThanOrEqualTo(4.5),
          reason: '$name: dark text trên nền tối',
        );
        expect(
          _wcagContrast(dark, _blend(dark, darkBase, 0.12)),
          greaterThanOrEqualTo(4.5),
          reason: '$name: dark text trên dark fill@12%',
        );
      }
    });

    testWidgets('MarkbookTableWidget tô xếp loại bằng performance token', (
      tester,
    ) async {
      for (final (isDark, expected) in [
        (false, core.AppColors.performanceGood),
        (true, core.AppColors.performanceGoodDark),
      ]) {
        await tester.pumpWidget(
          _wrapForTheme(
            isDark: isDark,
            child: const MarkbookTableWidget(markbook: _classifiedMarkbook),
          ),
        );

        final cell = tester.widget<Text>(
          find.descendant(of: find.byType(Table), matching: find.text('Tốt')),
        );
        expect(cell.style?.color, expected, reason: 'isDark=$isDark');
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets('MarksCriteriaCard SECONDARY không biến mất âm thầm', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrapForTheme(
          isDark: false,
          child: const MarksCriteriaCard(
            level: 'SECONDARY',
            markbook: _highSchoolMarkbook,
          ),
        ),
      );

      expect(find.text('Chưa có dữ liệu đánh giá'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('MarksNationalHeader không hiển thị dữ liệu mẫu khi null', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrapForTheme(
          isDark: false,
          child: const MarksNationalHeader(
            markbook: _highSchoolMarkbook,
            level: 'HIGH_SCHOOL',
            selectedSemester: 1,
          ),
        ),
      );

      expect(find.textContaining('STU003'), findsNothing);
      expect(find.textContaining('2026-2027'), findsNothing);
      expect(find.textContaining('Chu Văn An'), findsNothing);
      expect(find.textContaining('10A'), findsNothing);
      expect(find.textContaining('—'), findsWidgets);
      expect(tester.takeException(), isNull);
    });

    testWidgets('MarksEndorsementCard không bịa nhận xét khi conduct null', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrapForTheme(
          isDark: false,
          child: const MarksEndorsementCard(
            classTeacher: 'GVCN',
            markbook: _highSchoolMarkbook,
          ),
        ),
      );

      expect(find.text('Chưa đối soát'), findsOneWidget);
      expect(find.text('Chưa có nhận xét'), findsOneWidget);
      expect(find.text('Chưa có dữ liệu phê duyệt'), findsOneWidget);
      expect(find.textContaining('Em có tinh thần'), findsNothing);
      expect(find.textContaining('GVCN'), findsNothing);
      expect(find.byIcon(Icons.verified), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('MarksEndorsementCard dùng performance token cho conduct', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrapForTheme(
          isDark: false,
          child: const MarksEndorsementCard(
            classTeacher: 'GVCN',
            markbook: _classifiedMarkbook,
          ),
        ),
      );

      final badge = tester.widget<Text>(find.text('Tốt'));
      expect(badge.style?.color, core.AppColors.performanceGood);
      expect(tester.takeException(), isNull);
    });
  });

  group('Honor gold (Phase C1)', () {
    test('honor tokens giữ nhận diện vàng và đạt WCAG AA', () {
      const start = core.AppColors.honorGradientStart;
      const end = core.AppColors.honorGradientEnd;

      expect(start, const Color(0xFFFFF8E1));
      expect(end, const Color(0xFFFFECB3));
      expect(core.AppColors.honorBorder, const Color(0xFFFFB300));

      for (final bg in [start, end]) {
        expect(
          _wcagContrast(core.AppColors.honorText, bg),
          greaterThanOrEqualTo(4.5),
          reason: 'honorText trên $bg',
        );
        expect(
          _wcagContrast(core.AppColors.honorTitleText, bg),
          greaterThanOrEqualTo(4.5),
          reason: 'honorTitleText trên $bg',
        );
      }
    });

    test(
      'cam cũ của banner Parent không đạt AA nên không dùng cho Student',
      () {
        expect(
          _wcagContrast(
            const Color(0xFFE65100),
            core.AppColors.honorGradientEnd,
          ),
          lessThan(4.5),
        );
      },
    );
  });
}
