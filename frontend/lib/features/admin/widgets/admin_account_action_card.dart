import 'package:ashadeep/core/services/auth_service.dart';
import 'package:ashadeep/utils/constants.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

/// Thẻ thao tác quản lý tài khoản dùng chung cho Admin (StudentDetail / TeacherDetail)
class AdminAccountActionCard extends StatefulWidget {
  final int? userId;
  final String displayName;
  final String? username;
  final bool initialIsLocked;
  final AuthService? authService;

  const AdminAccountActionCard({
    super.key,
    required this.userId,
    required this.displayName,
    this.username,
    this.initialIsLocked = false,
    this.authService,
  });

  @override
  State<AdminAccountActionCard> createState() => _AdminAccountActionCardState();
}

class _AdminAccountActionCardState extends State<AdminAccountActionCard> {
  late final AuthService _authService;
  late bool _isLocked;
  bool _isBusy = false;

  @override
  void initState() {
    super.initState();
    _authService = widget.authService ?? AuthService();
    _isLocked = widget.initialIsLocked;
  }

  int? get _effectiveUserId {
    if (widget.userId != null) return widget.userId;
    if (_authService.isDemoMode) return 1001;
    return null;
  }

  Future<void> _confirmAndResetPassword() async {
    final targetId = _effectiveUserId;
    if (targetId == null) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cấp lại mật khẩu tạm'),
        content: Text(
          'Hệ thống sẽ tạo mật khẩu tạm thời mới và yêu cầu ${widget.displayName} đổi mật khẩu ở lần đăng nhập kế tiếp.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Hủy'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Xác nhận'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _isBusy = true);
    final res = await _authService.adminResetUserPassword(targetId);
    if (!mounted) return;
    setState(() => _isBusy = false);

    if (res['success'] == true) {
      setState(() => _isLocked = false);
      final tempPass = res['temporaryPassword']?.toString() ?? '';
      await _showTempPasswordDialog(tempPass);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            res['message']?.toString() ?? 'Không thể cấp lại mật khẩu.',
          ),
          backgroundColor: AppColors.error,
        ),
      );
    }
  }

  Future<void> _showTempPasswordDialog(String tempPassword) {
    return showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Mật khẩu tạm thời'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Mật khẩu tạm chỉ hiển thị một lần. Người dùng bắt buộc phải đổi mật khẩu sau khi đăng nhập:',
              style: TextStyle(fontSize: 13.5, height: 1.4),
            ),
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: AppColors.primaryOf(ctx).withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: AppColors.primaryOf(ctx).withValues(alpha: 0.25),
                ),
              ),
              child: SelectableText(
                tempPassword,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1.1,
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton.icon(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: tempPassword));
              if (ctx.mounted) {
                ScaffoldMessenger.of(ctx).showSnackBar(
                  const SnackBar(
                    content: Text('Đã sao chép mật khẩu tạm thời.'),
                    backgroundColor: AppColors.success,
                  ),
                );
              }
            },
            icon: const Icon(Icons.copy, size: 18),
            label: const Text('Sao chép mật khẩu'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Đóng'),
          ),
        ],
      ),
    );
  }

  Future<void> _unlockAccount() async {
    final targetId = _effectiveUserId;
    if (targetId == null) return;

    setState(() => _isBusy = true);
    final res = await _authService.adminUnlockUser(targetId);
    if (!mounted) return;
    setState(() => _isBusy = false);

    if (res['success'] == true) {
      setState(() => _isLocked = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            res['message']?.toString() ?? 'Đã mở khóa tài khoản.',
          ),
          backgroundColor: AppColors.success,
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            res['message']?.toString() ?? 'Không thể mở khóa tài khoản.',
          ),
          backgroundColor: AppColors.error,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasAccount = _effectiveUserId != null;
    final statusColor = _isLocked ? AppColors.error : AppColors.success;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: Theme.of(context).dividerColor.withValues(alpha: 0.25),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.manage_accounts_outlined,
                    color: AppColors.primaryOf(context),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      'Quản lý tài khoản',
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.heading2(context).copyWith(fontSize: 16),
                    ),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  hasAccount
                      ? (_isLocked ? 'Đang tạm khóa' : 'Đang hoạt động')
                      : 'Chưa liên kết tài khoản',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: hasAccount
                        ? statusColor
                        : AppColors.textSecondaryOf(context),
                  ),
                ),
              ),
            ],
          ),
          if (widget.username != null && widget.username!.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              'Tên đăng nhập: ${widget.username}',
              style: AppTextStyles.body(context).copyWith(fontSize: 13),
            ),
          ],
          const SizedBox(height: 14),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              ElevatedButton.icon(
                key: const ValueKey('admin_reset_password_btn'),
                onPressed: (!hasAccount || _isBusy)
                    ? null
                    : _confirmAndResetPassword,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.warning,
                  foregroundColor: Colors.white,
                ),
                icon: const Icon(Icons.lock_reset, size: 18),
                label: const Text('Cấp lại mật khẩu'),
              ),
              OutlinedButton.icon(
                key: const ValueKey('admin_unlock_account_btn'),
                onPressed: (!hasAccount || _isBusy) ? null : _unlockAccount,
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.success,
                  side: const BorderSide(color: AppColors.success),
                ),
                icon: const Icon(Icons.lock_open, size: 18),
                label: const Text('Mở khóa tài khoản'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
