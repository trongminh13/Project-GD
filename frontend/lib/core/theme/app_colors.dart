import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:ashadeep/core/theme/theme_manager.dart';

/// Bộ bảng màu chuẩn cho toàn bộ hệ thống (trích xuất từ bản mẫu Demo HTML).
///
/// Đây là nguồn token chuẩn cho brand và semantic color. `utils/constants.dart`
/// chỉ giữ alias tương thích tạm thời trong giai đoạn migrate; không định nghĩa
/// màu brand/status mới trong từng feature.
class AppColors {
  AppColors._();

  /// Màu xanh chính thương hiệu (Primary Blue) #2457C5
  static const Color primary = Color(0xFF2457C5);
  static const Color primaryBlue = primary;

  /// Biến thể brand cho nền tối, dùng cho fill/UI (không dùng cho chữ thường).
  static const Color primaryDark = Color(0xFF5C6BC0);

  /// Biến thể sáng hơn cho chữ/icon trên nền tối (contrast >= 4.5).
  static const Color primaryOnDark = Color(0xFF8FA2F2);

  /// Màu chữ chính mặc định (Main Text) #202124
  static const Color textMain = Color(0xFF202124);

  /// Màu chữ phụ mặc định (Sub / Muted Text) #5F6368
  static const Color textSub = Color(0xFF5F6368);
  static const Color textMuted = textSub;

  /// Các biến thể màu chữ cá nhân hóa
  static const Color textGreen = Color(0xFF1B5E20);
  static const Color textEmerald = Color(0xFF004D40);
  static const Color textPink = Color(0xFFAD1457);

  /// Màu viền phân cách phẳng (Border) #DADCE0
  static const Color border = Color(0xFFDADCE0);
  static const Color borderColor = border;

  /// Màu viền thẻ/hộp nội dung sắc nét (High-contrast Black Card Border)
  static const Color cardBorder = Colors.black;
  static const double cardBorderWidth = 1.0;
  static const double cardRadius = 16.0;
  static const BorderRadius cardBorderRadius = BorderRadius.all(
    Radius.circular(cardRadius),
  );

  /// Màu nền Card / Box trắng #FFFFFF
  static const Color cardBg = Color(0xFFFFFFFF);

  /// Màu nền ứng dụng / nền phụ #F8F9FA
  static const Color background = Color(0xFFF8F9FA);
  static const Color bgColor = background;

  /// Màu xám nhạt cho badge, thanh tiến trình #F1F3F4
  static const Color surfaceAlt = Color(0xFFF1F3F4);

  // ---------------------------------------------------------------------------
  // Semantic status (light)
  // ---------------------------------------------------------------------------

  /// Màu thành công / Đã nộp / Có mặt #237A45
  static const Color success = Color(0xFF237A45);
  static const Color okGreen = success;

  /// Nền container cho trạng thái thành công.
  static const Color successContainer = Color(0xFFE6F4EA);

  /// Chữ/icon trên nền [success].
  static const Color onSuccess = Color(0xFFFFFFFF);

  /// Chữ/icon trên nền [successContainer].
  static const Color onSuccessContainer = Color(0xFF1B5E20);

  /// Màu cảnh báo / Chờ chấm / Đi muộn #E37400
  static const Color warning = Color(0xFFE37400);
  static const Color warningAmber = warning;

  /// Nền container cho trạng thái cảnh báo.
  static const Color warningContainer = Color(0xFFFFF4E5);

  /// Chữ/icon trên nền [warning] (đạt contrast trên fill cam).
  static const Color onWarning = Color(0xFF202124);

  /// Chữ/icon trên nền [warningContainer].
  static const Color onWarningContainer = Color(0xFF6B3B00);

  /// Chữ cảnh báo trên nền sáng (đạt contrast >= 4.5).
  static const Color warningText = Color(0xFF8A4B00);

  /// Màu lỗi / Quá hạn / Vắng mặt #C62828
  static const Color error = Color(0xFFC62828);
  static const Color dangerRed = Color(0xFFC5221F);

  /// Nền container cho trạng thái lỗi.
  static const Color errorContainer = Color(0xFFFCE8E6);

  /// Chữ/icon trên nền [error].
  static const Color onError = Color(0xFFFFFFFF);

  /// Chữ/icon trên nền [errorContainer].
  static const Color onErrorContainer = Color(0xFF8C1D18);

  // ---------------------------------------------------------------------------
  // Semantic status (dark) — biến thể đã kiểm tra contrast trên nền tối.
  // ---------------------------------------------------------------------------

  static const Color successDark = Color(0xFF4CAF50);
  static const Color successContainerDark = Color(0xFF12351F);
  static const Color onSuccessDark = Color(0xFF0A0A0A);
  static const Color onSuccessContainerDark = Color(0xFFB7E1C0);

  static const Color warningDark = Color(0xFFFFA726);
  static const Color warningContainerDark = Color(0xFF3D2600);
  static const Color onWarningDark = Color(0xFF202124);
  static const Color onWarningContainerDark = Color(0xFFFFD8A8);
  static const Color warningTextDark = warningDark;

  static const Color errorDark = Color(0xFFEF5350);
  static const Color errorContainerDark = Color(0xFF3B0A08);
  static const Color onErrorDark = Color(0xFF0A0A0A);
  static const Color onErrorContainerDark = Color(0xFFFFB4AB);

  // ---------------------------------------------------------------------------
  // Shimmer / skeleton
  // ---------------------------------------------------------------------------

  static const Color shimmer = Color(0xFFE8EAED);
  static const Color shimmerHighlight = Color(0xFFF8F9FA);
  static const Color shimmerDark = Color(0xFF2A2A2A);
  static const Color shimmerHighlightDark = Color(0xFF3A3A3A);

  /// Màu tím / Điểm nhấn bổ trợ #5C2D91
  static const Color purple = Color(0xFF5C2D91);

  static bool _isDark(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark;

  // ---------------------------------------------------------------------------
  // Categorical level colors — nhận diện cấp học, KHÔNG phải semantic status.
  //
  // Fill dùng cho nền badge, border và icon trang trí. Text dùng cho nhãn/chữ
  // nhỏ. `levelHighSchoolFill` trùng giá trị `errorDark` nhưng là token riêng:
  // #EF5350 ở đây là màu cấp 3, không phải màu lỗi.
  // ---------------------------------------------------------------------------

  static const Color levelElementaryFill = Color(0xFF26A69A);
  static const Color levelMiddleSchoolFill = Color(0xFF5C6BC0);
  static const Color levelHighSchoolFill = Color(0xFFEF5350);

  static const Color levelElementaryTextLight = Color(0xFF00695C);
  static const Color levelMiddleSchoolTextLight = Color(0xFF3949AB);
  static const Color levelHighSchoolTextLight = Color(0xFFB71C1C);

  static const Color levelElementaryTextDark = Color(0xFF80CBC4);
  static const Color levelMiddleSchoolTextDark = Color(0xFF9FA8DA);
  static const Color levelHighSchoolTextDark = Color(0xFFFF8A80);

  /// Text cấp học theo theme cho surface theme-aware (ví dụ bảng markbook).
  static Color levelTextOf(BuildContext context, String level) {
    final isDark = _isDark(context);
    switch (level) {
      case 'PRIMARY':
        return isDark ? levelElementaryTextDark : levelElementaryTextLight;
      case 'SECONDARY':
        return isDark ? levelMiddleSchoolTextDark : levelMiddleSchoolTextLight;
      case 'HIGH_SCHOOL':
        return isDark ? levelHighSchoolTextDark : levelHighSchoolTextLight;
      default:
        return isDark ? const Color(0xFFE0E0E0) : textSub;
    }
  }

  /// Text cấp học bản light, dùng cho card luôn giữ nền trắng ở cả 2 theme.
  static Color levelTextLightOf(String level) {
    switch (level) {
      case 'PRIMARY':
        return levelElementaryTextLight;
      case 'SECONDARY':
        return levelMiddleSchoolTextLight;
      case 'HIGH_SCHOOL':
        return levelHighSchoolTextLight;
      default:
        return textSub;
    }
  }

  // ---------------------------------------------------------------------------
  // Ordinal performance colors — xếp loại kết quả học tập / rèn luyện.
  //
  // Đây là trục ordinal riêng, KHÔNG phải system status (success/warning/error),
  // KHÔNG phải level color và KHÔNG dùng brand cobalt. Nhãn gốc trong dữ liệu
  // được giữ nguyên text, chỉ ánh xạ về 5 tầng màu khi hiển thị.
  //
  // `performanceCriticalFill` (#B91C1C) và `error` (#C62828) là hai token khác
  // nhau; `performanceNeedsSupport` (#78350F) và `levelHighSchoolTextLight`
  // (#B71C1C) cũng là hai token khác nhau dù cùng sắc đỏ.
  //
  // Excellent và Good phải tách nhau đủ rõ về độ sáng/bão hoà, không chỉ khác
  // hue: ΔE text 20.2, ΔE fill 34.4, ΔE dark 26.5 (đo bằng CIELAB).
  // ---------------------------------------------------------------------------

  static const Color performanceExcellent = Color(0xFF064E3B);
  static const Color performanceGood = Color(0xFF166534);
  static const Color performanceMeets = Color(0xFF0C4A6E);
  static const Color performanceNeedsSupport = Color(0xFF78350F);
  static const Color performanceCritical = Color(0xFF7F1D1D);

  static const Color performanceExcellentFill = Color(0xFF047857);
  static const Color performanceGoodFill = Color(0xFF16A34A);
  static const Color performanceMeetsFill = Color(0xFF0369A1);
  static const Color performanceNeedsSupportFill = Color(0xFFB45309);
  static const Color performanceCriticalFill = Color(0xFFB91C1C);

  static const Color performanceExcellentDark = Color(0xFF6EE7B7);
  static const Color performanceGoodDark = Color(0xFF4ADE80);
  static const Color performanceMeetsDark = Color(0xFF7DD3FC);
  static const Color performanceNeedsSupportDark = Color(0xFFFCD34D);
  static const Color performanceCriticalDark = Color(0xFFFCA5A5);

  static const List<Color> _performanceTextLight = [
    performanceExcellent,
    performanceGood,
    performanceMeets,
    performanceNeedsSupport,
    performanceCritical,
  ];

  static const List<Color> _performanceFillLight = [
    performanceExcellentFill,
    performanceGoodFill,
    performanceMeetsFill,
    performanceNeedsSupportFill,
    performanceCriticalFill,
  ];

  static const List<Color> _performanceDark = [
    performanceExcellentDark,
    performanceGoodDark,
    performanceMeetsDark,
    performanceNeedsSupportDark,
    performanceCriticalDark,
  ];

  // ---------------------------------------------------------------------------
  // Honor / achievement gold — light-only vì 4 card markbook luôn nền trắng.
  //
  // Danh hiệu khen thưởng là thành tích riêng, không phải xếp loại học lực nên
  // không dùng performance tier. `honorTitleText` (#BF360C) đạt WCAG AA
  // (≈4.77:1) trên cả hai đầu gradient; cam #E65100 của banner Parent cũ chỉ đạt
  // ≈3.23:1 nên không tái sử dụng cho banner Student.
  // ---------------------------------------------------------------------------

  static const Color honorGradientStart = Color(0xFFFFF8E1);
  static const Color honorGradientEnd = Color(0xFFFFECB3);
  static const Color honorBorder = Color(0xFFFFB300);
  static const Color honorText = Color(0xFF5D4037);
  static const Color honorTitleText = Color(0xFFBF360C);

  /// Trả về chỉ số tầng performance (0..4) hoặc -1 nếu nhãn null/không xác định.
  ///
  /// Thứ tự kiểm tra rất quan trọng: "chưa đạt"/"chưa hoàn thành" phải đứng
  /// trước "đạt"/"hoàn thành", và "hoàn thành tốt" phải đứng trước "hoàn thành".
  static int performanceTierOf(String? label) {
    if (label == null) return -1;
    final value = label.toLowerCase().trim();
    if (value.isEmpty) return -1;
    if (value.contains('xuất sắc')) return 0;
    if (value.contains('chưa đạt')) return 3;
    if (value.contains('chưa hoàn thành')) return 3;
    if (value.contains('hoàn thành tốt')) return 1;
    if (value.contains('kém')) return 4;
    if (value.contains('yếu')) return 3;
    if (value.contains('trung bình')) return 3;
    if (value.contains('khá')) return 1;
    if (value.contains('giỏi')) return 1;
    if (value.contains('tốt')) return 1;
    if (value.contains('đạt')) return 2;
    if (value.contains('hoàn thành')) return 2;
    return -1;
  }

  static Color? _performanceTextLightFor(String? label) {
    final tier = performanceTierOf(label);
    return tier < 0 ? null : _performanceTextLight[tier];
  }

  static Color? _performanceFillLightFor(String? label) {
    final tier = performanceTierOf(label);
    return tier < 0 ? null : _performanceFillLight[tier];
  }

  /// Text/icon performance theo theme (dùng cho surface theme-aware).
  static Color performanceTextOf(BuildContext context, String? label) {
    final tier = performanceTierOf(label);
    if (tier < 0) {
      return _isDark(context) ? const Color(0xFFE0E0E0) : textSub;
    }
    return _isDark(context)
        ? _performanceDark[tier]
        : _performanceTextLight[tier];
  }

  /// Text/icon performance bản light, dùng cho card luôn giữ nền trắng.
  static Color performanceTextLightOf(String? label) =>
      _performanceTextLightFor(label) ?? textSub;

  /// Fill performance theo theme (nền badge, border, icon trang trí).
  static Color performanceFillOf(BuildContext context, String? label) {
    final tier = performanceTierOf(label);
    if (tier < 0) {
      return _isDark(context) ? const Color(0xFFE0E0E0) : textSub;
    }
    return _isDark(context)
        ? _performanceDark[tier]
        : _performanceFillLight[tier];
  }

  /// Fill performance bản light, dùng cho card luôn giữ nền trắng.
  static Color performanceFillLightOf(String? label) =>
      _performanceFillLightFor(label) ?? textSub;

  // ---------------------------------------------------------------------------
  // Theme-aware helpers
  // ---------------------------------------------------------------------------

  /// Brand color theo theme: cobalt ở light, biến thể indigo ở dark.
  static Color primaryOf(BuildContext context) =>
      Theme.of(context).colorScheme.primary;

  /// Brand color dành cho chữ/icon trên nền tối.
  static Color primaryOnDarkOf(BuildContext context) => primaryOnDark;

  static Color successOf(BuildContext context) =>
      _isDark(context) ? successDark : success;

  static Color successContainerOf(BuildContext context) =>
      _isDark(context) ? successContainerDark : successContainer;

  static Color onSuccessOf(BuildContext context) =>
      _isDark(context) ? onSuccessDark : onSuccess;

  static Color onSuccessContainerOf(BuildContext context) =>
      _isDark(context) ? onSuccessContainerDark : onSuccessContainer;

  static Color warningOf(BuildContext context) =>
      _isDark(context) ? warningDark : warning;

  static Color warningContainerOf(BuildContext context) =>
      _isDark(context) ? warningContainerDark : warningContainer;

  static Color onWarningOf(BuildContext context) =>
      _isDark(context) ? onWarningDark : onWarning;

  static Color onWarningContainerOf(BuildContext context) =>
      _isDark(context) ? onWarningContainerDark : onWarningContainer;

  static Color warningTextOf(BuildContext context) =>
      _isDark(context) ? warningTextDark : warningText;

  static Color errorOf(BuildContext context) =>
      _isDark(context) ? errorDark : error;

  static Color errorContainerOf(BuildContext context) =>
      _isDark(context) ? errorContainerDark : errorContainer;

  static Color onErrorOf(BuildContext context) =>
      _isDark(context) ? onErrorDark : onError;

  static Color onErrorContainerOf(BuildContext context) =>
      _isDark(context) ? onErrorContainerDark : onErrorContainer;

  static Color shimmerOf(BuildContext context) =>
      _isDark(context) ? shimmerDark : shimmer;

  static Color shimmerHighlightOf(BuildContext context) =>
      _isDark(context) ? shimmerHighlightDark : shimmerHighlight;

  static Color surfaceAltOf(BuildContext context) => surfaceAlt;

  /// Helper thích ứng theo tùy chọn ThemeManager
  static Color textMainOf(BuildContext context) {
    try {
      final tm = Provider.of<ThemeManager>(context, listen: true);
      return tm.textMain;
    } catch (_) {
      return textMain;
    }
  }

  static Color textSubOf(BuildContext context) {
    try {
      final tm = Provider.of<ThemeManager>(context, listen: true);
      return tm.textSub;
    } catch (_) {
      return textSub;
    }
  }

  // ---------------------------------------------------------------------------
  // Timetable minimal tokens (light/dark, không màu mè)
  // ---------------------------------------------------------------------------

  static const Color _timetableSelectedNavyLight = Color(0xFF133B7C);
  static const Color _timetableSelectedNavyDark = Color(0xFF1E3A8A);
  static const Color timetableTodayDot = Color(0xFFF59E0B);

  static const Color _timetableMutedPillLight = Color(0xFFF3F5F9);
  static const Color _timetableMutedPillDark = Color(0xFF252A36);

  static const Color _timetablePeriodBgLight = Color(0xFFEFF4FF);
  static const Color _timetablePeriodBgDark = Color(0xFF1E293B);
  static const Color _timetablePeriodTextLight = Color(0xFF1D4ED8);
  static const Color _timetablePeriodTextDark = Color(0xFF93C5FD);

  static Color timetableSelectedDayBgOf(BuildContext context) =>
      _isDark(context) ? _timetableSelectedNavyDark : _timetableSelectedNavyLight;

  static Color timetableMutedPillBgOf(BuildContext context) =>
      _isDark(context) ? _timetableMutedPillDark : _timetableMutedPillLight;

  static Color timetablePeriodBadgeBgOf(BuildContext context) =>
      _isDark(context) ? _timetablePeriodBgDark : _timetablePeriodBgLight;

  static Color timetablePeriodBadgeTextOf(BuildContext context) =>
      _isDark(context) ? _timetablePeriodTextDark : _timetablePeriodTextLight;

  // Nền pastel nửa trái thẻ tiết học desktop (chỉ chế độ "Theo ngày").
  // Chọn ổn định theo môn + số tiết (pseudo-random) để không đổi màu khi
  // rebuild/scroll; màu nhạt, tương phản đủ với `onSurface` ở light và dark.
  static const List<Color> _lessonTintLight = <Color>[
    Color(0xFFEAF2FF),
    Color(0xFFE8F7EE),
    Color(0xFFFFF3E2),
    Color(0xFFF2ECFF),
    Color(0xFFFFEDF1),
    Color(0xFFEEF6E5),
  ];
  static const List<Color> _lessonTintDark = <Color>[
    Color(0xFF1A2637),
    Color(0xFF172B22),
    Color(0xFF2D2419),
    Color(0xFF241D33),
    Color(0xFF2E1F25),
    Color(0xFF222B1B),
  ];

  static int _lessonTintIndex(String subject, int lessonIndex) {
    var sum = 0;
    for (final unit in subject.codeUnits) {
      sum = (sum + unit) % 100000;
    }
    return (sum + lessonIndex * 7) % _lessonTintLight.length;
  }

  static Color lessonTintOf(
    BuildContext context,
    String subject,
    int lessonIndex,
  ) {
    final palette = _isDark(context) ? _lessonTintDark : _lessonTintLight;
    return palette[_lessonTintIndex(subject, lessonIndex)];
  }
}
