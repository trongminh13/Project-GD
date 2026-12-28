import 'package:ashadeep/core/config/feature_flags.dart';
import 'package:ashadeep/core/enums/education_level.dart';
import 'package:ashadeep/core/theme/app_colors.dart';
import 'package:ashadeep/core/widgets/adaptive_portal_modal.dart';
import 'package:ashadeep/utils/format_utils.dart';
import 'package:material_ui/material_ui.dart';

void showStudentMoreBottomSheet({
  required BuildContext context,
  required Map<String, dynamic>? profile,
  required ValueChanged<int> onSwitchTab,
  required VoidCallback onOpenThemeSheet,
  required VoidCallback onOpenAttendanceSheet,
  required VoidCallback onReloadData,
  required VoidCallback onLogout,
}) {
  final studentName = profile?['name'] ?? 'Nguyễn Minh Anh';
  final studentId =
      profile?['admissionNumber'] ??
      profile?['rollNo'] ??
      profile?['studentId'] ??
      'HS001';
  final className = FormatUtils.formatClassName(
    grade: profile?['grade']?.toString(),
    section: profile?['section']?.toString(),
    fallback: profile?['className']?.toString(),
  );
  final teacher = profile?['classTeacher'] ?? 'Cô Lê Thu Hà';
  final educationLevel = EducationLevelHelper.fromGrade(
    profile?['grade'],
    profile?['educationLevel'],
  );
  final schoolName =
      profile?['schoolName']?.toString() ??
      EducationLevelHelper.getSchoolName(educationLevel);

  AdaptivePortalModal.show<void>(
    context: context,
    maxWidth: 520,
    builder: (ctx, isDesktop) => StatefulBuilder(
      builder: (context, setSheetState) => Material(
        color: Colors.white,
        borderRadius: isDesktop
            ? BorderRadius.circular(20)
            : const BorderRadius.vertical(top: Radius.circular(16)),
        clipBehavior: Clip.antiAlias,
        child: SafeArea(
          top: false,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(context).size.height * 0.9,
            ),
            child: SingleChildScrollView(
              padding: EdgeInsets.only(
                top: 16,
                left: 16,
                right: 16,
                bottom: MediaQuery.of(context).viewInsets.bottom + 24,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 36,
                      height: 4,
                      margin: const EdgeInsets.only(bottom: 12),
                      decoration: BoxDecoration(
                        color: AppColors.border,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Tiện ích học sinh',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: AppColors.textMain,
                        ),
                      ),
                      IconButton(
                        icon: const Icon(
                          Icons.close,
                          color: AppColors.textSub,
                          size: 22,
                        ),
                        onPressed: () => Navigator.of(ctx).pop(),
                        tooltip: 'Đóng',
                      ),
                    ],
                  ),
                  const Divider(
                    height: 16,
                    thickness: 1,
                    color: AppColors.border,
                  ),
                  const SizedBox(height: 8),

                  // Thẻ thông tin cá nhân tóm tắt
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      border: Border.all(
                        color: AppColors.cardBorder,
                        width: AppColors.cardBorderWidth,
                      ),
                      borderRadius: BorderRadius.zero,
                      color: Colors.white,
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            border: Border.all(
                              color: AppColors.primary.withValues(alpha: 0.3),
                            ),
                          ),
                          child: const Icon(
                            Icons.person,
                            color: AppColors.primary,
                            size: 26,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                studentName,
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.textMain,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Mã: $studentId · $className · $schoolName',
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  color: AppColors.textSub,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Các chức năng
                  Material(
                    color: Colors.white,
                    shape: const RoundedRectangleBorder(
                      side: BorderSide(color: AppColors.border),
                    ),
                    child: Column(
                      children: [
                        _buildMoreRow(
                          title: 'Bảng điểm & Kết quả học tập',
                          sub: 'Xem chi tiết kết quả học tập & điểm thi',
                          icon: Icons.analytics_outlined,
                          onTap: () {
                            Navigator.of(ctx).pop();
                            onSwitchTab(4);
                          },
                        ),
                        const Divider(
                          height: 1,
                          thickness: 1,
                          color: AppColors.border,
                        ),
                        _buildMoreRow(
                          title: 'Lịch sử Chuyên cần / Điểm danh',
                          icon: Icons.event_available_outlined,
                          onTap: () {
                            Navigator.of(ctx).pop();
                            onOpenAttendanceSheet();
                          },
                        ),
                        const Divider(
                          height: 1,
                          thickness: 1,
                          color: AppColors.border,
                        ),
                        _buildMoreRow(
                          title: 'Thông tin giáo viên chủ nhiệm',
                          sub: teacher,
                          icon: Icons.school_outlined,
                          onTap: () {},
                        ),
                        const Divider(
                          height: 1,
                          thickness: 1,
                          color: AppColors.border,
                        ),
                        _buildMoreRow(
                          title: 'Giao diện & Cá nhân hóa',
                          sub: 'Màu chữ & 8 hình nền học đường',
                          icon: Icons.palette_outlined,
                          onTap: () {
                            Navigator.of(ctx).pop();
                            onOpenThemeSheet();
                          },
                        ),
                        const Divider(
                          height: 1,
                          thickness: 1,
                          color: AppColors.border,
                        ),
                        if (FeatureFlags.canShowDemoControls) ...[
                          SwitchListTile(
                            value: FeatureFlags.useDemoFallback,
                            onChanged: (val) {
                              setSheetState(() {
                                FeatureFlags.useDemoFallback = val;
                              });
                              onReloadData();
                            },
                            title: const Text(
                              'Chế độ Dữ liệu Demo (Demo Mode)',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textMain,
                              ),
                            ),
                            subtitle: Text(
                              FeatureFlags.useDemoFallback
                                  ? 'Đang bật dữ liệu mẫu phục vụ trình chiếu với ban lãnh đạo'
                                  : 'Đang dùng 100% dữ liệu thực từ máy chủ API',
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.textSub,
                              ),
                            ),
                            secondary: const Icon(
                              Icons.slideshow_outlined,
                              color: AppColors.primary,
                            ),
                            activeThumbColor: AppColors.primary,
                          ),
                          const Divider(
                            height: 1,
                            thickness: 1,
                            color: AppColors.border,
                          ),
                        ],
                        _buildMoreRow(
                          title: 'Đăng xuất',
                          icon: Icons.logout,
                          color: AppColors.error,
                          onTap: () {
                            Navigator.of(ctx).pop();
                            onLogout();
                          },
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

Widget _buildMoreRow({
  required String title,
  String? sub,
  required IconData icon,
  Color? color,
  required VoidCallback onTap,
}) {
  return InkWell(
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        children: [
          Icon(icon, color: color ?? AppColors.textSub, size: 22),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                    color: color ?? AppColors.textMain,
                  ),
                ),
                if (sub != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    sub,
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppColors.textSub,
                    ),
                  ),
                ],
              ],
            ),
          ),
          Icon(
            Icons.chevron_right,
            color: color ?? AppColors.textSub,
            size: 20,
          ),
        ],
      ),
    ),
  );
}

// BottomSheet xem Chuyên cần
