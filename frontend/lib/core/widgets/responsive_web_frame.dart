import 'package:flutter/material.dart';

/// Helper bố cục dùng chung cho Flutter Web (Desktop & Mobile Web) và Native.
///
/// Toàn bộ shell ứng dụng (AppBar, NavigationRail, nền, nội dung) sử dụng
/// trọn 100% chiều ngang viewport để hiển thị như Web App chuẩn trên màn hình rộng;
/// các màn hình Form đơn tự giới hạn chiều rộng bên trong (480px / 680px).
class ResponsiveWebFrame {
  ResponsiveWebFrame._();

  static Widget wrap(
    BuildContext context,
    Widget child, {
    double maxWidth = 1200,
  }) {
    return child;
  }

  /// Tính số cột GridView linh hoạt theo bề rộng khả dụng.
  static int gridColumns(
    double availableWidth, {
    int mobile = 2,
    int tablet = 3,
    int desktop = 4,
  }) {
    if (availableWidth >= 840) return desktop;
    if (availableWidth >= 600) return tablet;
    return mobile;
  }
}
