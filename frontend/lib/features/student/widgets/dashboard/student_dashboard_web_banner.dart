import 'package:material_ui/material_ui.dart';
import 'package:ashadeep/core/widgets/responsive_web_frame.dart';

class StudentDashboardWebBanner extends StatelessWidget {
  final VoidCallback onOpenLibrary;
  final VoidCallback onOpenChallenges;

  const StudentDashboardWebBanner({
    super.key,
    required this.onOpenLibrary,
    required this.onOpenChallenges,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bannerWidth = ResponsiveWebFrame.webRightBannerWidth(context);
    final isDark = theme.brightness == Brightness.dark;
    return SizedBox(
      key: const Key('student_web_right_ad_banner'),
      width: bannerWidth,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(0, 12, 0, 16),
        child: Container(
          key: const Key('student_web_right_ad_card'),
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF0E1F4D), Color(0xFF173B8F), Color(0xFF2457C5)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(10),
              bottomLeft: Radius.circular(10),
            ),
            border: Border(
              top: BorderSide(
                color: Colors.white.withValues(alpha: isDark ? 0.14 : 0.24),
              ),
              left: BorderSide(
                color: Colors.white.withValues(alpha: isDark ? 0.14 : 0.24),
              ),
              bottom: BorderSide(
                color: Colors.white.withValues(alpha: isDark ? 0.14 : 0.24),
              ),
            ),
            boxShadow: isDark
                ? null
                : [
                    BoxShadow(
                      color: const Color(0xFF0E1F4D).withValues(alpha: 0.16),
                      blurRadius: 12,
                      offset: const Offset(-2, 4),
                    ),
                  ],
          ),
          child: Stack(
            children: [
              // Hiệu ứng vầng sáng và sao lấp lánh nhẹ ở nền sidebar
              Positioned(
                top: -26,
                right: -24,
                child: IgnorePointer(
                  child: Container(
                    width: 110,
                    height: 110,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: [
                          const Color(0xFFFBBF24).withValues(alpha: 0.22),
                          Colors.transparent,
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                bottom: 42,
                left: -30,
                child: IgnorePointer(
                  child: Container(
                    width: 120,
                    height: 120,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: [
                          const Color(0xFF38BDF8).withValues(alpha: 0.20),
                          Colors.transparent,
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                top: 14,
                right: 12,
                child: IgnorePointer(
                  child: Icon(
                    Icons.auto_awesome_rounded,
                    size: 16,
                    color: const Color(0xFFFDE68A).withValues(alpha: 0.72),
                  ),
                ),
              ),
              LayoutBuilder(
                builder: (context, constraints) => SingleChildScrollView(
                  padding: const EdgeInsets.all(14),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: (constraints.maxHeight - 28).clamp(
                        0.0,
                        double.infinity,
                      ),
                    ),
                    child: IntrinsicHeight(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.start,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Align(
                            alignment: Alignment.centerLeft,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF59E0B),
                                borderRadius: BorderRadius.circular(5),
                              ),
                              child: const Text(
                                'KHUYẾN HỌC 2026–2027',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.3,
                                  color: Color(0xFF0F172A),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          const Text(
                            'Thư viện Học liệu Số 24/7',
                            style: TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w800,
                              height: 1.25,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Kho SGK Chân trời sáng tạo, bài tập ôn luyện theo từng lớp và đề thi học kỳ miễn phí.',
                            style: TextStyle(
                              fontSize: 12.5,
                              height: 1.45,
                              color: Colors.white.withValues(alpha: 0.86),
                            ),
                          ),
                          const SizedBox(height: 14),
                          const Row(
                            children: [
                              Icon(
                                Icons.check_rounded,
                                size: 16,
                                color: Color(0xFF4ADE80),
                              ),
                              SizedBox(width: 7),
                              Expanded(
                                child: Text(
                                  'Sách mới hàng tuần',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          const Row(
                            children: [
                              Icon(
                                Icons.check_rounded,
                                size: 16,
                                color: Color(0xFF4ADE80),
                              ),
                              SizedBox(width: 7),
                              Expanded(
                                child: Text(
                                  'Đồng bộ lịch & bài tập',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          Padding(
                            padding: const EdgeInsets.only(top: 20),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                ElevatedButton(
                                  key: const Key('student_web_right_ad_cta'),
                                  onPressed: () => onOpenLibrary(),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Colors.white,
                                    foregroundColor: const Color(0xFF0E1F4D),
                                    elevation: 0,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 11,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    textStyle: const TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  child: const Text('Mở Thư viện SGK →'),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  'Miễn phí theo tài khoản học sinh',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: Colors.white.withValues(alpha: 0.78),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 16),
                          Divider(
                            height: 1,
                            color: Colors.white.withValues(alpha: 0.16),
                          ),
                          const SizedBox(height: 14),
                          const Row(
                            children: [
                              Icon(
                                Icons.auto_awesome_rounded,
                                size: 14,
                                color: Color(0xFFFCD34D),
                              ),
                              SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  'ĐIỂM NHẤN TUẦN HỌC',
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.5,
                                    color: Color(0xFFFDE68A),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          _buildRightSidebarSparkTile(
                            icon: Icons.local_fire_department_rounded,
                            iconColor: const Color(0xFFFBBF24),
                            title: 'Chuỗi học tập',
                            subtitle: 'Duy trì mỗi ngày · +50 điểm',
                          ),
                          const SizedBox(height: 8),
                          _buildRightSidebarSparkTile(
                            icon: Icons.sports_esports_rounded,
                            iconColor: const Color(0xFF38BDF8),
                            title: 'Ôn luyện & Thử thách',
                            subtitle: 'Làm bài tập tương tác nhanh',
                            onTap: onOpenChallenges,
                          ),
                          const Spacer(),
                          const SizedBox(height: 14),
                          Container(
                            key: const Key('student_web_right_sparkle_footer'),
                            padding: const EdgeInsets.all(11),
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [
                                  Colors.white.withValues(alpha: 0.14),
                                  const Color(0xFF38BDF8)
                                      .withValues(alpha: 0.12),
                                ],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                              borderRadius: BorderRadius.circular(9),
                              border: Border.all(
                                color: const Color(0xFFFDE68A)
                                    .withValues(alpha: 0.30),
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Row(
                                  children: [
                                    Icon(
                                      Icons.workspace_premium_rounded,
                                      size: 15,
                                      color: Color(0xFFFCD34D),
                                    ),
                                    SizedBox(width: 6),
                                    Expanded(
                                      child: Text(
                                        'Mục tiêu tuần · 85%',
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w800,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(99),
                                  child: LinearProgressIndicator(
                                    value: 0.85,
                                    minHeight: 5,
                                    backgroundColor: Colors.white.withValues(
                                      alpha: 0.18,
                                    ),
                                    valueColor:
                                        const AlwaysStoppedAnimation<Color>(
                                          Color(0xFFFBBF24),
                                        ),
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  'Học bạ số 4.0 · Chuẩn Bộ GD&ĐT',
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.white.withValues(alpha: 0.82),
                                  ),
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
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRightSidebarSparkTile({
    required IconData icon,
    required Color iconColor,
    required String title,
    required String subtitle,
    VoidCallback? onTap,
  }) {
    final content = Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
      ),
      child: Row(
        children: [
          Container(
            width: 26,
            height: 26,
            decoration: BoxDecoration(
              color: iconColor.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(7),
            ),
            child: Icon(icon, size: 15, color: iconColor),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                    height: 1.2,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: 10.5,
                    color: Colors.white.withValues(alpha: 0.78),
                    height: 1.2,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
    if (onTap == null) return content;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: content,
    );
  }
}
