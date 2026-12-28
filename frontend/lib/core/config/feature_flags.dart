import 'package:ashadeep/utils/constants.dart' show ApiConstants;
import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

/// Quản lý tập trung các Feature Flags và Boolean Flags của ứng dụng
class FeatureFlags {
  FeatureFlags._();

  static bool? _demoControlsOverride;

  /// Chỉ hiển thị các nút/công tắc Demo (Quick-login chips ở màn Đăng nhập và
  /// Switch Demo Mode ở Tiện ích Học sinh) khi chạy Debug hoặc build có
  /// `--dart-define=DEMO_MODE=true`. Bản Release mặc định ẩn hoàn toàn.
  static bool get canShowDemoControls =>
      _demoControlsOverride ?? (kDebugMode || ApiConstants.isDemoMode);

  /// Cho phép Widget Test mô phỏng trạng thái bản Release (`false`) hoặc Demo (`true`).
  @visibleForTesting
  static void setDemoControlsOverrideForTesting(bool? value) {
    _demoControlsOverride = value;
    if (value == false) {
      useDemoFallback = false;
    }
  }

  /// Boolean flag: Cho phép nạp dữ liệu mẫu (Mock data) khi demo trình chiếu
  /// Nếu false: Tuân thủ 100% dữ liệu thực từ API, hiển thị AppEmptyCard khi rỗng
  /// Nếu true: Bổ sung dữ liệu mẫu minh họa giúp buổi demo trực quan, đầy đủ tính năng
  static bool useDemoFallback = _initDemoFallback();

  static bool _initDemoFallback() {
    // 1. Ưu tiên cờ biên dịch chính thức --dart-define=DEMO_MODE=true (hoạt động cả trên bản release trình chiếu)
    if (ApiConstants.isDemoMode) return true;

    if (!kDebugMode) return false;

    // 2. Cấu hình cục bộ trong .env (chỉ đọc trong môi trường debug)
    try {
      final envVal = dotenv.env['ENABLE_DEMO_DATA'];
      if (envVal != null) {
        return envVal.toLowerCase() == 'true' || envVal == '1';
      }
    } catch (_) {}

    return true;
  }

  /// Khôi phục trạng thái cờ về mặc định
  static void reset() {
    _demoControlsOverride = null;
    useDemoFallback = _initDemoFallback();
  }

  /// Boolean flag: Tự động lưu nháp câu trả lời bài tập (Auto-Save Debounce)
  static const bool enableAutoSave = true;

  /// Boolean flag: Tính năng học liệu số (Digital Materials)
  static const bool enableMaterials = true;

  /// Boolean flag: Tính năng thời khóa biểu (Timetable)
  static const bool enableTimetable = true;
}
