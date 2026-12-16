import 'package:ashadeep/core/services/support_lead_service.dart';
import 'package:ashadeep/core/theme/app_colors.dart';
import 'package:ashadeep/core/widgets/floating_support_dock.dart';
import 'package:material_ui/material_ui.dart';

/// Tạo widget [FloatingSupportDock] chuẩn cho Landing và Cổng Học sinh,
/// dùng chung logic mở "Tư vấn nhanh", "Gói Plus" và mục hỗ trợ thứ 3.
Widget buildStandardSupportDock(
  BuildContext context, {
  String? initialName,
  String consultationSubtitle = 'Giải đáp học tập & lộ trình',
  String thirdTitle = 'Hotline & Liên hệ',
  String thirdSubtitle = 'Tổng đài 1900 8888',
  double menuWidth = 236.0,
  VoidCallback? onThirdTap,
}) {
  return FloatingSupportDock(
    menuWidth: menuWidth,
    actions: [
      FloatingSupportAction(
        key: const Key('floating_support_action_quick_consult'),
        icon: Icons.bolt_rounded,
        title: 'Tư vấn nhanh',
        subtitle: consultationSubtitle,
        accentColor: const Color(0xFFEA580C),
        onTap: () => showQuickConsultationDialog(
          context,
          initialName: initialName,
        ),
      ),
      FloatingSupportAction(
        key: const Key('floating_support_action_plus'),
        icon: Icons.workspace_premium_rounded,
        title: 'Gói Plus',
        subtitle: 'Kho đề & học liệu mở rộng',
        accentColor: const Color(0xFF7C3AED),
        badgeLabel: 'HOT',
        onTap: () => showPlusPackageDialog(
          context,
          onRequestConsult: () => showQuickConsultationDialog(
            context,
            initialName: initialName,
          ),
        ),
      ),
      FloatingSupportAction(
        key: const Key('floating_support_action_hotline'),
        icon: Icons.support_agent_rounded,
        title: thirdTitle,
        subtitle: thirdSubtitle,
        accentColor: const Color(0xFF059669),
        onTap: onThirdTap ?? () => showGeneralHotlineDialog(context),
      ),
    ],
  );
}

/// Khung modal rộng (~96% màn hình, bo góc 16px, chia 2 cột trên Desktop >= 760px)
/// dùng chung cho Tư vấn nhanh và Gói Đại Việt Plus.
class _SupportShowcaseModalShell extends StatelessWidget {
  final Key? dialogKey;
  final IconData icon;
  final String title;
  final String? badgeText;
  final Color accentColor;
  final Widget child;
  final VoidCallback onClose;

  const _SupportShowcaseModalShell({
    this.dialogKey,
    required this.icon,
    required this.title,
    this.badgeText,
    required this.accentColor,
    required this.child,
    required this.onClose,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final size = MediaQuery.sizeOf(context);
    final isWideScreen = size.width >= 760;

    return Dialog(
      key: dialogKey,
      backgroundColor: theme.colorScheme.surface,
      surfaceTintColor: Colors.transparent,
      insetPadding: isWideScreen
          ? const EdgeInsets.all(24)
          : const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: double.infinity,
          maxHeight: size.height - (isWideScreen ? 48 : 32),
        ),
        child: SizedBox(
          width: double.infinity,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: EdgeInsets.symmetric(
                  horizontal: isWideScreen ? 24 : 16,
                  vertical: 14,
                ),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerLowest,
                  border: Border(bottom: BorderSide(color: theme.dividerColor)),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: accentColor.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(9),
                      ),
                      child: Icon(icon, size: 19, color: accentColor),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Wrap(
                        spacing: 10,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            title,
                            style: TextStyle(
                              fontSize: isWideScreen ? 18 : 16,
                              fontWeight: FontWeight.w800,
                              color: theme.colorScheme.onSurface,
                            ),
                          ),
                          if (badgeText != null)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.timetableMutedPillBgOf(
                                  context,
                                ),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                badgeText!,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: onClose,
                      icon: const Icon(Icons.close_rounded),
                      tooltip: 'Đóng',
                    ),
                  ],
                ),
              ),
              Flexible(
                child: SingleChildScrollView(
                  padding: EdgeInsets.all(isWideScreen ? 28 : 16),
                  child: child,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Hộp thoại "Tư vấn nhanh" dạng modal rộng 2 cột trên Desktop & 1 cột trên Mobile.
Future<void> showQuickConsultationDialog(
  BuildContext context, {
  String? initialName,
}) {
  return showDialog<void>(
    context: context,
    builder: (ctx) => _QuickConsultationDialog(initialName: initialName),
  );
}

class _QuickConsultationDialog extends StatefulWidget {
  final String? initialName;

  const _QuickConsultationDialog({this.initialName});

  @override
  State<_QuickConsultationDialog> createState() =>
      _QuickConsultationDialogState();
}

class _QuickConsultationDialogState extends State<_QuickConsultationDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  final _phoneCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();
  String _selectedLevel = 'Tiểu học';
  bool _submitted = false;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.initialName ?? '');
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    SupportLeadService().submitConsultation(
      fullName: _nameCtrl.text,
      phone: _phoneCtrl.text,
      educationLevel: _selectedLevel,
      note: _noteCtrl.text,
      source: 'PORTAL_DOCK',
    );
    setState(() => _submitted = true);
  }

  Widget _buildLeftHighlightPanel(BuildContext context, bool isWide) {
    return Container(
      padding: EdgeInsets.all(isWide ? 28 : 18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF0E1F4D), Color(0xFF1D4ED8), Color(0xFF0284C7)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: const Color(0xFFF59E0B),
              borderRadius: BorderRadius.circular(6),
            ),
            child: const Text(
              'HỖ TRỢ 1-1 TRONG 15 PHÚT',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                color: Color(0xFF0F172A),
                letterSpacing: 0.4,
              ),
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'Đồng hành chọn lộ trình học & khai thác Học liệu Số Đại Việt',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              height: 1.3,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 10),
          const Text(
            'Đội ngũ giáo vụ & cố vấn học tập sẵn sàng hướng dẫn kích hoạt tài khoản, đọc SGK điện tử và lộ trình ôn luyện theo từng khối lớp.',
            style: TextStyle(
              fontSize: 13.5,
              height: 1.5,
              color: Colors.white70,
            ),
          ),
          const SizedBox(height: 20),
          const _OnDarkBullet(
            text: 'Tư vấn lộ trình ôn tập học kỳ phù hợp năng lực.',
          ),
          const SizedBox(height: 10),
          const _OnDarkBullet(
            text: 'Hướng dẫn phụ huynh theo dõi điểm & chuyên cần trực tuyến.',
          ),
          const SizedBox(height: 10),
          const _OnDarkBullet(
            text: 'Hỗ trợ kỹ thuật đăng nhập và đồng bộ lịch học.',
          ),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Colors.white.withValues(alpha: 0.22)),
            ),
            child: const Row(
              children: [
                Icon(Icons.phone_in_talk_rounded, color: Color(0xFFFDE047)),
                SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Tổng đài trực tiếp: 1900 8888',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                      Text(
                        '07:30 – 17:30 (Thứ 2 – Thứ 6)',
                        style: TextStyle(fontSize: 12, color: Colors.white70),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRightFormPanel(BuildContext context, ThemeData theme) {
    final primary = AppColors.primaryOf(context);
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: theme.dividerColor),
      ),
      child: _submitted
          ? Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.successContainerOf(context),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.check_circle_outline,
                        color: AppColors.onSuccessContainerOf(context),
                        size: 24,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Đã ghi nhận yêu cầu tư vấn cấp $_selectedLevel. Bộ phận hỗ trợ sẽ liên hệ lại sớm nhất.',
                          style: TextStyle(
                            fontSize: 14,
                            color: AppColors.onSuccessContainerOf(context),
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  'Tổng đài trực tiếp: 1900 8888 (07:30 – 17:30, Thứ 2 – Thứ 6).',
                  style: TextStyle(
                    fontSize: 13,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 18),
                Align(
                  alignment: Alignment.centerRight,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: primary,
                      foregroundColor: theme.colorScheme.onPrimary,
                    ),
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Đóng'),
                  ),
                ),
              ],
            )
          : Form(
              key: _formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Thông tin nhận tư vấn',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: theme.colorScheme.onSurface,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Điền thông tin bên dưới để nhà trường liên hệ hỗ trợ nhanh nhất.',
                    style: TextStyle(
                      fontSize: 13,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    key: const Key('quick_consult_name_field'),
                    controller: _nameCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Họ và tên học sinh / phụ huynh',
                      border: OutlineInputBorder(),
                    ),
                    validator: (v) => (v == null || v.trim().isEmpty)
                        ? 'Vui lòng nhập họ và tên'
                        : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    key: const Key('quick_consult_phone_field'),
                    controller: _phoneCtrl,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(
                      labelText: 'Số điện thoại liên hệ',
                      hintText: 'Ví dụ: 0912345678',
                      border: OutlineInputBorder(),
                    ),
                    validator: (v) {
                      final digits = (v ?? '').replaceAll(
                        RegExp(r'[^0-9]'),
                        '',
                      );
                      if (digits.length < 9) {
                        return 'Vui lòng nhập số điện thoại hợp lệ';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: _selectedLevel,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Cấp học quan tâm',
                      border: OutlineInputBorder(),
                    ),
                    items: const [
                      DropdownMenuItem(
                        value: 'Tiểu học',
                        child: Text(
                          'Tiểu học (Lớp 1 – 5)',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      DropdownMenuItem(
                        value: 'THCS',
                        child: Text(
                          'THCS (Lớp 6 – 9)',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      DropdownMenuItem(
                        value: 'THPT',
                        child: Text(
                          'THPT (Lớp 10 – 12)',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                    onChanged: (v) {
                      if (v != null) setState(() => _selectedLevel = v);
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _noteCtrl,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'Nội dung cần hỗ trợ (tùy chọn)',
                      hintText: 'Ví dụ: Xin tư vấn Gói Plus hoặc tài khoản học sinh',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Wrap(
                    alignment: WrapAlignment.end,
                    spacing: 10,
                    runSpacing: 8,
                    children: [
                      TextButton(
                        onPressed: () => Navigator.of(context).pop(),
                        child: const Text('Hủy'),
                      ),
                      ElevatedButton.icon(
                        key: const Key('quick_consult_submit_btn'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: primary,
                          foregroundColor: theme.colorScheme.onPrimary,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 14,
                          ),
                        ),
                        onPressed: _submit,
                        icon: const Icon(Icons.send_rounded, size: 17),
                        label: const Text('Gửi yêu cầu'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return _SupportShowcaseModalShell(
      dialogKey: const Key('quick_consult_showcase_dialog'),
      icon: Icons.bolt_rounded,
      title: 'Tư vấn nhanh',
      badgeText: 'Phản hồi trong giờ làm việc',
      accentColor: const Color(0xFFEA580C),
      onClose: () => Navigator.of(context).pop(),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isWide = constraints.maxWidth >= 760;
          if (!isWide) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildLeftHighlightPanel(context, false),
                const SizedBox(height: 16),
                _buildRightFormPanel(context, theme),
              ],
            );
          }
          return IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  flex: 5,
                  child: _buildLeftHighlightPanel(context, true),
                ),
                const SizedBox(width: 24),
                Expanded(
                  flex: 6,
                  child: _buildRightFormPanel(context, theme),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// Hộp thoại giới thiệu "Gói Plus" dạng modal rộng 2 cột trên Desktop & 1 cột trên Mobile.
Future<void> showPlusPackageDialog(
  BuildContext context, {
  VoidCallback? onRequestConsult,
}) {
  final theme = Theme.of(context);
  final primary = AppColors.primaryOf(context);
  final isDark = theme.brightness == Brightness.dark;

  final plansFuture = SupportLeadService().getActivePlans();

  return showDialog<void>(
    context: context,
    builder: (ctx) => _SupportShowcaseModalShell(
      dialogKey: const Key('plus_package_showcase_dialog'),
      icon: Icons.workspace_premium_rounded,
      title: 'Gói Đại Việt Plus',
      badgeText: 'Đang triển khai thử nghiệm · Chưa thu phí trực tuyến',
      accentColor: const Color(0xFF7C3AED),
      onClose: () => Navigator.of(ctx).pop(),
      child: FutureBuilder<List<Map<String, dynamic>>>(
        future: plansFuture,
        initialData: const [],
        builder: (context, snapshot) {
          final plans = snapshot.data ?? const [];
          final featuredPlan = plans.cast<Map<String, dynamic>?>().firstWhere(
                (p) => p?['isFeatured'] == true || p?['code'] == 'PLUS_EXTENDED',
                orElse: () => null,
              );
          final featuredTitle =
              (featuredPlan?['name'] as String?)?.trim().isNotEmpty == true
                  ? featuredPlan!['name'] as String
                  : 'Đại Việt Plus Mở Rộng';
          return LayoutBuilder(
            builder: (context, constraints) {
          final isWide = constraints.maxWidth >= 760;
          final basicCard = Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerLowest,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: theme.dividerColor),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'CƠ BẢN (MẶC ĐỊNH)',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.4,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Miễn phí theo tài khoản trường',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: theme.colorScheme.onSurface,
                  ),
                ),
                const SizedBox(height: 14),
                const _PlusFeatureRow(
                  text: 'Xem thời khóa biểu tuần và thông báo nhà trường.',
                ),
                const SizedBox(height: 10),
                const _PlusFeatureRow(
                  text: 'Tra cứu bảng điểm học bạ điện tử chuẩn TT22 & TT27.',
                ),
                const SizedBox(height: 10),
                const _PlusFeatureRow(
                  text: 'Làm bài tập về nhà được giao trực tiếp trên cổng.',
                ),
              ],
            ),
          );

          final plusCard = Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: isDark
                    ? [const Color(0xFF1E1B4B), const Color(0xFF312E81)]
                    : [const Color(0xFFF5F3FF), const Color(0xFFEFF6FF)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: const Color(0xFF7C3AED).withValues(alpha: 0.45),
                width: 1.4,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [Color(0xFFEA580C), Color(0xFFF59E0B)],
                            ),
                            borderRadius: BorderRadius.circular(5),
                          ),
                          child: const Text(
                            'ĐƯỢC QUAN TÂM NHẤT',
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w900,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      featuredTitle,
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: theme.colorScheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 14),
                    const _PlusFeatureRow(
                      text:
                          'Mở rộng kho đề ôn tập học kỳ có lời giải chi tiết.',
                    ),
                    const SizedBox(height: 10),
                    const _PlusFeatureRow(
                      text:
                          'Thư viện SGK điện tử nâng cao & ghi chú đồng bộ.',
                    ),
                    const SizedBox(height: 10),
                    const _PlusFeatureRow(
                      text:
                          'Báo cáo tiến độ học tập theo tuần gửi phụ huynh.',
                    ),
                    const SizedBox(height: 10),
                    const _PlusFeatureRow(
                      text:
                          'Ưu tiên hỗ trợ cố vấn học tập 1-1 trước kỳ thi.',
                    ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 20),
                  child: Wrap(
                    spacing: 12,
                    runSpacing: 10,
                    alignment: WrapAlignment.end,
                    children: [
                      OutlinedButton(
                        onPressed: () => Navigator.of(ctx).pop(),
                        child: const Text('Đóng'),
                      ),
                      if (onRequestConsult != null)
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: primary,
                            foregroundColor: theme.colorScheme.onPrimary,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 18,
                              vertical: 14,
                            ),
                          ),
                          onPressed: () {
                            Navigator.of(ctx).pop();
                            onRequestConsult();
                          },
                          icon: const Icon(Icons.bolt_rounded, size: 17),
                          label: const Text('Đăng ký tư vấn'),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          );

          if (!isWide) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                plusCard,
                const SizedBox(height: 14),
                basicCard,
              ],
            );
          }

          return IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(flex: 5, child: basicCard),
                const SizedBox(width: 24),
                Expanded(flex: 6, child: plusCard),
              ],
            ),
          );
        },
      );
        },
      ),
    ),
  );
}

/// Hộp thoại Hotline & Liên hệ chung cho trang Landing (không đăng nhập).
Future<void> showGeneralHotlineDialog(BuildContext context) {
  final theme = Theme.of(context);
  final primary = AppColors.primaryOf(context);

  return showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: theme.colorScheme.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      title: Row(
        children: [
          Icon(Icons.support_agent_outlined, size: 20, color: primary),
          const SizedBox(width: 8),
          const Expanded(
            child: Text(
              'Hotline & Liên hệ',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Tổng đài tuyển sinh & hỗ trợ: 1900 8888',
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: theme.colorScheme.onSurface,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Email: tuyensinh@daiviet.edu.vn',
              style: TextStyle(
                fontSize: 13,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Thời gian làm việc: 07:30 – 17:30 (Thứ 2 – Thứ 6)',
              style: TextStyle(
                fontSize: 13,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
      actions: [
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: primary,
            foregroundColor: theme.colorScheme.onPrimary,
          ),
          onPressed: () => Navigator.of(ctx).pop(),
          child: const Text('Đã hiểu'),
        ),
      ],
    ),
  );
}

class _OnDarkBullet extends StatelessWidget {
  final String text;

  const _OnDarkBullet({required this.text});

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(
          Icons.check_circle_rounded,
          size: 16,
          color: Color(0xFF4ADE80),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(
              fontSize: 13,
              height: 1.4,
              color: Colors.white,
            ),
          ),
        ),
      ],
    );
  }
}

class _PlusFeatureRow extends StatelessWidget {
  final String text;

  const _PlusFeatureRow({required this.text});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(
          Icons.check_rounded,
          size: 16,
          color: AppColors.successOf(context),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: TextStyle(
              fontSize: 13,
              height: 1.35,
              color: theme.colorScheme.onSurface,
            ),
          ),
        ),
      ],
    );
  }
}
