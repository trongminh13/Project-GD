import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';

/// Helper bố cục dùng chung cho Flutter Web (Desktop & Mobile Web) và Native.
///
/// Shell/nền dùng trọn 100% chiều ngang viewport. Riêng vùng nội dung chính
/// trên desktop web được giới hạn tối đa 1440px và căn giữa; dưới 1440px dùng
/// full bề rộng khả dụng, trên 1440px phần dư thành outer margin.
/// Các màn hình Form đơn tự giới hạn chiều rộng bên trong (480px / 680px).
class ResponsiveWebFrame {
  ResponsiveWebFrame._();

  /// Ngưỡng shell chính: 60rem = 960px với root 16px.
  ///
  /// Mọi quyết định sidebar/top bar vs mobile navigation đều đi qua hằng số này.
  /// Không rải `960`, `900`, `840`, `600` trực tiếp trong widget.
  static const double desktopBreakpoint = 960;
  static const double desktopBreakpointRem = 60;
  static const double webPinnedSidebarBreakpoint = 1200;
  static const double webRightBannerBreakpoint = 1440;
  static const double webRightBannerWideBreakpoint = 1680;

  /// Breakpoint nội bộ cho grid/content — không quyết định shell hay navigation.
  static const double gridTabletBreakpoint = 840;
  static const double gridCompactBreakpoint = 600;

  /// Test-only overrides so widget tests (`kIsWeb == false` on Linux VM)
  /// can verify Web-only 3-column layout without altering production behavior.
  @visibleForTesting
  static bool? debugOverrideWebPinnedSidebar;

  @visibleForTesting
  static bool? debugOverrideWebRightBanner;

  static bool get isWeb => kIsWeb;

  static bool isDesktop(BuildContext context) => false;

  /// Web desktop: nhánh mobile luôn chạy layout điện thoại.
  static bool isWebDesktop(BuildContext context) => false;

  static bool isWebPinnedSidebar(BuildContext context) =>
      debugOverrideWebPinnedSidebar ?? false;

  static bool isWebRightBannerVisible(BuildContext context) =>
      debugOverrideWebRightBanner ?? false;

  static double webRightBannerWidth(BuildContext context) =>
      MediaQuery.sizeOf(context).width >= webRightBannerWideBreakpoint
          ? 248.0
          : 196.0;

  /// Trên nhánh mobile, nếu mở trên màn hình rộng (> 520px) thì căn giữa khung
  /// điện thoại `maxWidth: 430` để giữ đúng tỉ lệ mobile.
  static Widget wrap(
    BuildContext context,
    Widget child, {
    double maxWidth = 430,
  }) {
    final screenWidth = MediaQuery.sizeOf(context).width;
    if (screenWidth <= 520) {
      return child;
    }
    return ColoredBox(
      color: const Color(0xFF0F172A),
      child: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxWidth),
          child: ClipRect(child: child),
        ),
      ),
    );
  }

  /// Tính số cột GridView linh hoạt theo bề rộng khả dụng.
  static int gridColumns(
    double availableWidth, {
    int mobile = 2,
    int tablet = 3,
    int desktop = 4,
  }) {
    if (availableWidth >= gridTabletBreakpoint) return desktop;
    if (availableWidth >= gridCompactBreakpoint) return tablet;
    return mobile;
  }
}
