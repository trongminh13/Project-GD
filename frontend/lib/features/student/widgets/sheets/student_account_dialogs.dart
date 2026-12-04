import 'package:ashadeep/core/theme/app_colors.dart';
import 'package:flutter/material.dart';

void showStudentChangePasswordDialog(BuildContext context) {
  final oldPassController = TextEditingController();
  final newPassController = TextEditingController();
  final confirmPassController = TextEditingController();

  showDialog(
    context: context,
    builder: (ctx) => AlertDialog(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppColors.cardRadius),
        side: const BorderSide(color: AppColors.cardBorder, width: 1),
      ),
      title: const Row(
        children: [
          Icon(Icons.lock_reset_outlined, size: 20, color: AppColors.primary),
          SizedBox(width: 8),
          Text(
            'Đổi mật khẩu',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: AppColors.textMain,
            ),
          ),
        ],
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Mật khẩu hiện tại:',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppColors.textSub,
              ),
            ),
            const SizedBox(height: 4),
            TextField(
              controller: oldPassController,
              obscureText: true,
              decoration: InputDecoration(
                hintText: 'Nhập mật khẩu hiện tại',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(AppColors.cardRadius),
                ),
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 10,
                ),
              ),
            ),
            const SizedBox(height: 12),
            const Text(
              'Mật khẩu mới:',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppColors.textSub,
              ),
            ),
            const SizedBox(height: 4),
            TextField(
              controller: newPassController,
              obscureText: true,
              decoration: InputDecoration(
                hintText: 'Tối thiểu 6 ký tự',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(AppColors.cardRadius),
                ),
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 10,
                ),
              ),
            ),
            const SizedBox(height: 12),
            const Text(
              'Xác nhận mật khẩu mới:',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppColors.textSub,
              ),
            ),
            const SizedBox(height: 4),
            TextField(
              controller: confirmPassController,
              obscureText: true,
              decoration: InputDecoration(
                hintText: 'Nhập lại mật khẩu mới',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(AppColors.cardRadius),
                ),
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 10,
                ),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          style: TextButton.styleFrom(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppColors.cardRadius),
            ),
          ),
          onPressed: () => Navigator.of(ctx).pop(),
          child: const Text('Hủy', style: TextStyle(color: AppColors.textSub)),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppColors.cardRadius),
            ),
          ),
          onPressed: () {
            if (oldPassController.text.isEmpty ||
                newPassController.text.isEmpty) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Vui lòng nhập đầy đủ thông tin mật khẩu'),
                ),
              );
              return;
            }
            if (newPassController.text != confirmPassController.text) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Mật khẩu mới và xác nhận mật khẩu không khớp'),
                ),
              );
              return;
            }
            Navigator.of(ctx).pop();
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Đổi mật khẩu thành công!'),
                backgroundColor: AppColors.success,
                behavior: SnackBarBehavior.floating,
              ),
            );
          },
          child: const Text('Cập nhật'),
        ),
      ],
    ),
  );
}

void showStudentSupportDialog(BuildContext context) {
  showDialog(
    context: context,
    builder: (ctx) => AlertDialog(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppColors.cardRadius),
        side: const BorderSide(color: AppColors.cardBorder, width: 1),
      ),
      title: const Row(
        children: [
          Icon(
            Icons.support_agent_outlined,
            size: 20,
            color: AppColors.primary,
          ),
          SizedBox(width: 8),
          Text(
            'Trợ giúp & Liên hệ',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: AppColors.textMain,
            ),
          ),
        ],
      ),
      content: const Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Trường Phổ thông Liên cấp Đại Việt',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 14,
              color: AppColors.textMain,
            ),
          ),
          SizedBox(height: 8),
          Text(
            '📞 Tổng đài hỗ trợ: 1900 8888 (Nhánh 1: Học tập, Nhánh 2: Kỹ thuật)',
            style: TextStyle(fontSize: 13, color: AppColors.textSub),
          ),
          SizedBox(height: 6),
          Text(
            '✉️ Email: hotro@Đại Việt.edu.vn',
            style: TextStyle(fontSize: 13, color: AppColors.textSub),
          ),
          SizedBox(height: 6),
          Text(
            '🏢 Phòng Giáo vụ: Tầng 2, Tòa nhà Đại Việt Education',
            style: TextStyle(fontSize: 13, color: AppColors.textSub),
          ),
          SizedBox(height: 6),
          Text(
            '⏰ Thời gian làm việc: 07:30 – 17:30 (Thứ 2 – Thứ 6)',
            style: TextStyle(fontSize: 13, color: AppColors.textSub),
          ),
        ],
      ),
      actions: [
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppColors.cardRadius),
            ),
          ),
          onPressed: () => Navigator.of(ctx).pop(),
          child: const Text('Đã hiểu'),
        ),
      ],
    ),
  );
}
