import 'package:material_ui/material_ui.dart';
import 'package:ashadeep/core/widgets/app_shell.dart';

/// Khung trang dùng chung cho các tab Student trên web/desktop.
///
/// Một khối chữ nhật vuông (không bo góc), giới hạn nội dung tối đa 1240px và
/// căn giữa, viền theo `theme.dividerColor`, shadow nhẹ chỉ ở light mode —
/// đồng bộ với tab Lịch học.
///
/// Mobile không dùng khung này; các tab tự quyết định nhánh render theo
/// `ResponsiveWebFrame.isDesktop(context)`.
class StudentPageFrame extends StatelessWidget {
  final Widget child;

  /// Gắn key lên chính `DecoratedBox` để giữ các key test cũ
  /// (ví dụ `student_timetable_desktop_card`).
  final Key? frameKey;

  /// Padding ngoài khung (trước viền), mặc định đồng bộ tab Lịch học.
  final EdgeInsetsGeometry padding;

  /// Bề rộng nội dung tối đa, mặc định 1240.
  final double maxWidth;

  const StudentPageFrame({
    super.key,
    required this.child,
    this.frameKey,
    this.padding = const EdgeInsets.fromLTRB(16, 16, 16, 20),
    this.maxWidth = 1240,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final inSidebarShell = AppShellSidebarScope.of(context);

    if (inSidebarShell) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(8, 8, 8, 20),
        child: DecoratedBox(
          key: frameKey,
          decoration: const BoxDecoration(color: Colors.transparent),
          child: SizedBox(width: double.infinity, child: child),
        ),
      );
    }

    return Center(
      child: Padding(
        padding: padding,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxWidth),
          child: DecoratedBox(
            key: frameKey,
            decoration: BoxDecoration(
              color: theme.colorScheme.surface,
              border: Border.all(color: theme.dividerColor),
              boxShadow: isDark
                  ? null
                  : [
                      BoxShadow(
                        color: theme.colorScheme.shadow.withValues(alpha: 0.03),
                        blurRadius: 10,
                        offset: const Offset(0, 2),
                      ),
                    ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.zero,
              child: SizedBox(width: double.infinity, child: child),
            ),
          ),
        ),
      ),
    );
  }
}
