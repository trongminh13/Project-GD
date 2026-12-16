import 'package:ashadeep/core/theme/app_colors.dart';
import 'package:ashadeep/core/widgets/adaptive_portal_modal.dart';
import 'package:ashadeep/utils/status_helper.dart';
import 'package:material_ui/material_ui.dart';

void showStudentAttendanceBottomSheet({
  required BuildContext context,
  required List<Map<String, dynamic>> attendance,
}) {
  AdaptivePortalModal.show<void>(
    context: context,
    maxWidth: 520,
    mobileBackgroundColor: Colors.white,
    mobileShape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
    builder: (ctx, isDesktop) {
      final content = ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(ctx).size.height * 0.75,
        ),
        child: Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: const BoxDecoration(
              border: Border(bottom: BorderSide(color: AppColors.border)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Lịch sử chuyên cần',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textMain,
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.of(ctx).pop(),
                ),
              ],
            ),
          ),
          Expanded(
            child: attendance.isEmpty
                ? const Center(
                    child: Text(
                      'Chưa có dữ liệu điểm danh',
                      style: TextStyle(color: AppColors.textSub),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: attendance.length,
                    separatorBuilder: (_, _) =>
                        const Divider(color: AppColors.border),
                    itemBuilder: (_, i) {
                      final a = attendance[i];
                      final st = a['status']?.toString();
                      final statusInfo = StatusHelper.getAttendanceStatus(st);

                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(
                          statusInfo.icon,
                          color: statusInfo.color,
                          size: 22,
                        ),
                        title: Text(
                          'Ngày: ${a['date'] ?? ''}',
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            color: AppColors.textMain,
                          ),
                        ),
                        subtitle: Text(
                          a['remarks'] != null &&
                                  a['remarks'].toString().isNotEmpty
                              ? '${statusInfo.label} (${a['remarks']})'
                              : statusInfo.label,
                          style: TextStyle(
                            color: statusInfo.color,
                            fontWeight: FontWeight.w500,
                            fontSize: 13,
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
      return isDesktop
          ? Material(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              clipBehavior: Clip.antiAlias,
              child: content,
            )
          : content;
    },
  );
}

// Modal xem Chi tiết Tiết học
