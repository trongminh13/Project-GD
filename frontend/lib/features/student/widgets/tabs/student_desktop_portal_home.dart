import 'dart:math' as math;

import 'package:ashadeep/core/enums/education_level.dart';
import 'package:ashadeep/core/widgets/app_card_error_with_retry.dart';
import 'package:ashadeep/core/widgets/app_empty_card.dart';
import 'package:ashadeep/core/widgets/responsive_web_frame.dart';
import 'package:ashadeep/features/student/widgets/games/student_portal_games_section.dart';
import 'package:ashadeep/features/student/widgets/mascot/primary_animal_identity_card.dart';
import 'package:ashadeep/utils/constants.dart';
import 'package:ashadeep/utils/date_time_utils.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ashadeep/features/student/widgets/portal_home/portal_home_cards_and_feed.dart';
import 'package:ashadeep/features/student/widgets/portal_home/portal_home_book_showcase_card.dart';
import 'package:ashadeep/features/student/widgets/portal_home/portal_home_shortcut_illustrations.dart';

typedef StudentDesktopLessonCallback = void Function({
  required int lessonIndex,
  required String subject,
  required String time,
  required String teacher,
  required String room,
});

/// Bố cục Desktop Portal sau đăng nhập cho Trang chủ Học sinh (>= 960px):
/// Khung trắng 1240px căn giữa gồm: Banner thông báo trường, Hero + 3 Tab đáy nhô 5px,
/// Section 3 card lối tắt, Danh sách 3 cột đánh số có vạch dọc, Main + Sidebar phải và Back-to-top.
class StudentDesktopPortalHome extends StatefulWidget {
  final String studentName;
  final String studentCode;
  final String className;
  final String levelShortTitle;
  final String schoolName;
  final String classTeacher;
  final String greeting;
  final String dobDisplay;
  final EducationLevel educationLevel;
  final List<dynamic> todoHomework;
  final List<dynamic> materials;
  final List<Map<String, String>> todayLessons;
  final bool hasHomeworkError;
  final bool hasMaterialsError;
  final Future<void> Function() onRefresh;
  final VoidCallback onRetryHomework;
  final VoidCallback onRetryMaterials;
  final ValueChanged<int> onSwitchTab;
  final VoidCallback onOpenMoreSheet;
  final VoidCallback onLogout;
  final ValueChanged<dynamic> onOpenTakeHomework;
  final StudentDesktopLessonCallback onOpenLessonDetail;
  final String searchQuery;
  final VoidCallback? onClearSearch;

  const StudentDesktopPortalHome({
    super.key,
    required this.studentName,
    this.studentCode = '',
    required this.className,
    required this.levelShortTitle,
    required this.schoolName,
    required this.classTeacher,
    required this.greeting,
    required this.dobDisplay,
    required this.educationLevel,
    required this.todoHomework,
    required this.materials,
    required this.todayLessons,
    required this.hasHomeworkError,
    required this.hasMaterialsError,
    required this.onRefresh,
    required this.onRetryHomework,
    required this.onRetryMaterials,
    required this.onSwitchTab,
    required this.onOpenMoreSheet,
    required this.onLogout,
    required this.onOpenTakeHomework,
    required this.onOpenLessonDetail,
    this.searchQuery = '',
    this.onClearSearch,
  });

  @override
  State<StudentDesktopPortalHome> createState() =>
      _StudentDesktopPortalHomeState();
}

class _StudentDesktopPortalHomeState extends State<StudentDesktopPortalHome> {
  final ScrollController _scrollController = ScrollController();
  int _heroTabIndex = 0;

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToTop() {
    if (_scrollController.hasClients) {
      _scrollController.animateTo(
        0,
        duration: const Duration(milliseconds: 420),
        curve: Curves.easeOutCubic,
      );
    }
  }

  bool _matchesSearch(String text) {
    final q = widget.searchQuery.trim().toLowerCase();
    if (q.isEmpty) return true;
    return text.toLowerCase().contains(q);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final primary = AppColors.primaryOf(context);
    final now = DateTime.now();

    final filteredHomework = widget.todoHomework
        .where(
          (hw) => _matchesSearch('${hw['title'] ?? ''} ${hw['subject'] ?? ''}'),
        )
        .toList();
    final filteredMaterials = widget.materials
        .where(
          (mat) => _matchesSearch(
            '${mat['title'] ?? ''} ${mat['subjectName'] ?? mat['subject'] ?? ''}',
          ),
        )
        .toList();
    final filteredLessons = widget.todayLessons
        .where(
          (l) => _matchesSearch('${l['subj'] ?? ''} ${l['teacher'] ?? ''}'),
        )
        .toList();

    return Stack(
      children: [
        RefreshIndicator(
          color: primary,
          onRefresh: widget.onRefresh,
          child: SingleChildScrollView(
            controller: _scrollController,
            physics: const AlwaysScrollableScrollPhysics(),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 8, 24),
              child: ConstrainedBox(
                key: const Key('student_desktop_portal_card'),
                constraints: const BoxConstraints(maxWidth: double.infinity),
                child: DecoratedBox(
                  decoration: const BoxDecoration(color: Colors.transparent),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _buildPromoRectBanner(context, primary),
                      _buildNoticeBanner(context, primary),
                      _buildHeroWithBottomTabs(context, primary, now),
                      if (widget.searchQuery.trim().isNotEmpty)
                        _buildSearchFilterBanner(context, primary),
                      const SizedBox(height: 12),
                      _sectionSurface(
                        theme,
                        child: _buildShortcutCardsSection(context, primary),
                      ),
                      const SizedBox(height: 12),
                      _sectionSurface(
                        theme,
                        child: _buildThreeColumnFeedSection(
                          context,
                          primary: primary,
                          lessons: filteredLessons,
                          homework: filteredHomework,
                          materials: filteredMaterials,
                        ),
                      ),
                      const SizedBox(height: 12),
                      _buildMiddleAnnouncementRibbon(context, primary),
                      const SizedBox(height: 12),
                      _sectionSurface(
                        theme,
                        child: _buildMainWithRightSidebar(
                          context,
                          primary: primary,
                          materials: filteredMaterials,
                        ),
                      ),
                      const SizedBox(height: 12),
                      _sectionSurface(
                        theme,
                        child: _buildPortalFooter(context),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        Positioned(
          right: 20,
          bottom: ResponsiveWebFrame.isWebRightBannerVisible(context) ? 20 : 88,
          child: AnimatedBuilder(
            animation: _scrollController,
            builder: (context, _) {
              final visible =
                  _scrollController.hasClients &&
                  _scrollController.offset > 240;
              return IgnorePointer(
                ignoring: !visible,
                child: AnimatedOpacity(
                  opacity: visible ? 1.0 : 0.0,
                  duration: const Duration(milliseconds: 200),
                  child: Material(
                    color: primary,
                    elevation: 4,
                    borderRadius: BorderRadius.circular(8),
                    child: InkWell(
                      onTap: _scrollToTop,
                      borderRadius: BorderRadius.circular(8),
                      child: const SizedBox(
                        width: 44,
                        height: 44,
                        child: Icon(
                          Icons.arrow_upward_rounded,
                          color: Colors.white,
                          size: 20,
                        ),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildSearchFilterBanner(BuildContext context, Color primary) {
    final theme = Theme.of(context);
    final query = widget.searchQuery.trim();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 12),
      decoration: BoxDecoration(
        color: primary.withValues(alpha: 0.07),
        border: Border(bottom: BorderSide(color: theme.dividerColor)),
      ),
      child: Row(
        children: [
          Icon(Icons.filter_alt_outlined, size: 18, color: primary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Đang lọc kết quả cho "$query"',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimaryOf(context),
              ),
            ),
          ),
          TextButton.icon(
            onPressed: widget.onClearSearch,
            icon: const Icon(Icons.close, size: 15),
            label: const Text('Xóa lọc'),
          ),
        ],
      ),
    );
  }

  Widget _buildPromoRectBanner(BuildContext context, Color primary) {
    return Container(
      key: const Key('portal_promo_rect_banner'),
      constraints: const BoxConstraints(minHeight: 118),
      decoration: const BoxDecoration(
        borderRadius: BorderRadius.zero,
        gradient: LinearGradient(
          colors: [Color(0xFF04091E), Color(0xFF173B8F), Color(0xFF2457C5)],
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
        ),
      ),
      child: Stack(
        children: [
          Positioned.fill(
            child: Opacity(
              opacity: 0.22,
              child: Image.asset(
                'images/bg_campus.jpg',
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => const SizedBox.shrink(),
              ),
            ),
          ),
          Positioned.fill(
            child: RepaintBoundary(
              child: CustomPaint(
                key: const Key('portal_bronze_drum_watermark'),
                painter: BronzeDrumWatermarkPainter(),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 20),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: const BoxDecoration(
                          color: Color(0xFFF59E0B),
                          borderRadius: BorderRadius.zero,
                        ),
                        child: const Text(
                          'CỔNG HỌC LIỆU & TUYỂN SINH 2026–2027',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF04091E),
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Khám phá Kho Sách Giáo Khoa Điện Tử & Lộ Trình Ôn Tập Học Kỳ',
                        style: TextStyle(
                          fontSize: 18.5,
                          fontWeight: FontWeight.w800,
                          height: 1.25,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Đọc lật trang sắc nét, bài tập phân môn trực tuyến và học bạ chuẩn Bộ GD&ĐT.',
                        style: TextStyle(fontSize: 13, color: Colors.white70),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 24),
                ElevatedButton(
                  onPressed: () => widget.onSwitchTab(2),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: const Color(0xFF04091E),
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 14,
                    ),
                    shape: const RoundedRectangleBorder(
                      borderRadius: BorderRadius.zero,
                    ),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Mở Thư viện SGK',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      SizedBox(width: 6),
                      Icon(Icons.arrow_forward_rounded, size: 16),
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

  Widget _buildNoticeBanner(BuildContext context, Color primary) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: () => widget.onSwitchTab(5),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
        decoration: BoxDecoration(
          color: primary.withValues(alpha: 0.08),
          border: Border(bottom: BorderSide(color: theme.dividerColor)),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: primary,
                borderRadius: BorderRadius.circular(6),
              ),
              child: const Text(
                'NĂM HỌC 2025–2026',
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                '${widget.schoolName}, cập nhật lịch học tuần, bài tập trực tuyến và học bạ chuẩn TT22/27.',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimaryOf(context),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Xem thông báo',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: primary,
                  ),
                ),
                const SizedBox(width: 4),
                Icon(Icons.arrow_forward_rounded, size: 15, color: primary),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeroWithBottomTabs(
    BuildContext context,
    Color primary,
    DateTime now,
  ) {
    final heroFocusLine = switch (_heroTabIndex) {
      1 =>
        'Hiện có ${widget.materials.length} sách & tài liệu học tập mới sẵn sàng mở đọc trực tuyến.',
      2 =>
        widget.todoHomework.isEmpty
            ? 'Tuyệt vời! Em đã hoàn thành toàn bộ bài tập được giao.'
            : 'Có ${widget.todoHomework.length} bài tập đang chờ hoàn thành — bấm để làm ngay.',
      _ =>
        'Hôm nay (${DateTimeUtils.formatVietnameseFullDate(now)}) có ${widget.todayLessons.length} tiết học theo thời khóa biểu.',
    };

    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFF392B96), Color(0xFF5340C2)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(32, 26, 32, 24),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  flex: 6,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            widget.greeting.toUpperCase(),
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: Colors.white70,
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              widget.levelShortTitle,
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                              ),
                            ),
                          ),
                          if (widget.studentCode.isNotEmpty)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.16),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                '${widget.className}, Mã HS: ${widget.studentCode}',
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        widget.studentName,
                        style: const TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '${widget.className}, ${widget.schoolName}, GVCN ${widget.classTeacher}',
                        style: const TextStyle(
                          fontSize: 13.5,
                          color: Colors.white70,
                        ),
                      ),
                      const SizedBox(height: 16),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.2),
                          ),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                heroFocusLine,
                                style: const TextStyle(
                                  fontSize: 13.5,
                                  height: 1.45,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            ElevatedButton(
                              onPressed: () {
                                if (_heroTabIndex == 1) {
                                  widget.onSwitchTab(2);
                                } else if (_heroTabIndex == 2) {
                                  widget.onSwitchTab(3);
                                } else {
                                  widget.onSwitchTab(1);
                                }
                              },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.white,
                                foregroundColor: const Color(0xFF392B96),
                                elevation: 0,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 10,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(8),
                                ),
                              ),
                              child: Text(
                                _heroTabIndex == 1
                                    ? 'Mở tủ sách'
                                    : _heroTabIndex == 2
                                    ? 'Xem bài tập'
                                    : 'Xem lịch tuần',
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 24),
                if (widget.educationLevel == EducationLevel.primary)
                  Flexible(
                    flex: 5,
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 420),
                        child: PrimaryAnimalIdentityCard(
                          studentName: widget.studentName,
                          className: widget.className,
                          dateStr:
                              '${now.day.toString().padLeft(2, '0')}/${now.month.toString().padLeft(2, '0')}/${now.year}',
                          dobDMY: widget.dobDisplay,
                          teacherName: widget.classTeacher,
                          timeOverride: now,
                          onTapMore: widget.onOpenMoreSheet,
                          onLogout: widget.onLogout,
                        ),
                      ),
                    ),
                  )
                else
                  Flexible(
                    flex: 5,
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 340),
                        child: Container(
                          padding: const EdgeInsets.all(18),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.2),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  const Expanded(
                                    child: Text(
                                      'TỔNG QUAN HÔM NAY',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        color: Colors.white70,
                                      ),
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.white.withValues(
                                        alpha: 0.14,
                                      ),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      widget.studentCode.isNotEmpty
                                          ? '${widget.className}, ${widget.studentCode}'
                                          : widget.className,
                                      style: const TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              PortalHeroStatRow(
                                icon: Icons.schedule_rounded,
                                label: 'Tiết học trong ngày',
                                value: '${widget.todayLessons.length} tiết',
                              ),
                              const SizedBox(height: 8),
                              PortalHeroStatRow(
                                icon: Icons.assignment_outlined,
                                label: 'Bài tập chưa nộp',
                                value: '${widget.todoHomework.length} bài',
                              ),
                              const SizedBox(height: 8),
                              PortalHeroStatRow(
                                icon: Icons.menu_book_outlined,
                                label: 'Sách & học liệu mới',
                                value: '${widget.materials.length} đầu sách',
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
          // Thanh 3 Tab chia đều dưới đáy Hero (Tab active nhô lên 5px)
          Row(
            children: [
              _buildHeroBottomTab(index: 0, label: 'Hôm nay'),
              _buildHeroBottomTab(index: 1, label: 'Sách mới'),
              _buildHeroBottomTab(index: 2, label: 'Bài tập gấp'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildHeroBottomTab({required int index, required String label}) {
    final active = _heroTabIndex == index;
    return Expanded(
      child: Transform.translate(
        offset: Offset(0, active ? -5 : 0),
        child: Material(
          color: active
              ? const Color(0xFF281D72)
              : Colors.black.withValues(alpha: 0.22),
          child: InkWell(
            onTap: () => setState(() => _heroTabIndex = index),
            child: Container(
              height: 48,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                border: Border(
                  top: BorderSide(
                    color: active ? Colors.amberAccent : Colors.transparent,
                    width: 2.5,
                  ),
                  right: BorderSide(
                    color: Colors.white.withValues(alpha: 0.14),
                  ),
                ),
              ),
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: active ? FontWeight.w800 : FontWeight.w600,
                  color: Colors.white,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _sectionSurface(ThemeData theme, {required Widget child}) {
    return Container(
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        border: Border.all(color: theme.dividerColor),
        borderRadius: BorderRadius.circular(14),
      ),
      clipBehavior: Clip.antiAlias,
      child: child,
    );
  }

  Widget _buildShortcutCardsSection(BuildContext context, Color primary) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(32, 32, 32, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.only(bottom: 10),
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: theme.dividerColor)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                RichText(
                  text: TextSpan(
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimaryOf(context),
                    ),
                    children: [
                      const TextSpan(text: 'LỐI TẮT '),
                      TextSpan(
                        text: 'HỌC TẬP',
                        style: TextStyle(color: primary),
                      ),
                    ],
                  ),
                ),
                TextButton.icon(
                  onPressed: () => widget.onSwitchTab(1),
                  icon: const Text('Xem lịch tuần'),
                  label: const Icon(Icons.arrow_forward_rounded, size: 16),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: PortalShortcutCard(
                    key: const Key('shortcut_card_timetable'),
                    icon: Icons.calendar_month_rounded,
                    title: 'Thời khóa biểu tuần',
                    subtitle: 'Theo dõi lịch học từng buổi, phòng học và giáo viên giảng dạy.',
                    accent: primary,
                    trailingIllustration: const MiniTimetableIllustration(),
                    onTap: () => widget.onSwitchTab(1),
                  ),
                ),
                const SizedBox(width: 24),
                Expanded(
                  child: PortalShortcutCard(
                    key: const Key('shortcut_card_books'),
                    icon: Icons.menu_book_rounded,
                    title: 'Kho Sách SGK điện tử',
                    subtitle: 'Đọc sách giáo khoa tương tác lật trang theo đúng khối lớp.',
                    accent: const Color(0xFF0A86A5),
                    trailingIllustration: const MiniTextbookStackIllustration(),
                    onTap: () => widget.onSwitchTab(2),
                  ),
                ),
                const SizedBox(width: 24),
                Expanded(
                  child: PortalShortcutCard(
                    key: const Key('shortcut_card_marks'),
                    icon: Icons.analytics_rounded,
                    title: 'Bảng điểm TT22 & TT27',
                    subtitle: 'Tra cứu điểm thường xuyên, giữa kỳ, cuối kỳ và nhận xét học bạ.',
                    accent: const Color(0xFFE8851A),
                    trailingIllustration: const MiniMarksIllustration(),
                    onTap: () => widget.onSwitchTab(4),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildThreeColumnFeedSection(
    BuildContext context, {
    required Color primary,
    required List<Map<String, String>> lessons,
    required List<dynamic> homework,
    required List<dynamic> materials,
  }) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(0, 20, 0, 13),
      decoration: BoxDecoration(
        border: Border(
          top: BorderSide(color: theme.dividerColor),
          bottom: BorderSide(color: theme.dividerColor),
        ),
      ),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: _buildFeedColumn(
                context,
                titlePrefix: 'Lịch học ',
                titleAccent: 'hôm nay',
                showLeftBorder: false,
                onViewMore: () => widget.onSwitchTab(1),
                child: lessons.isEmpty
                    ? const AppEmptyCard(
                        title: 'Hôm nay không có tiết',
                        message:
                            'Không có tiết học nào được xếp lịch cho hôm nay.',
                        icon: Icons.event_available_outlined,
                      )
                    : Column(
                        children: lessons.take(3).toList().asMap().entries.map((
                          entry,
                        ) {
                          final idx = entry.key;
                          final l = entry.value;
                          return PortalNumberedFeedItem(
                            number: idx + 1,
                            title: l['subj'] ?? 'Môn học',
                            subtitle:
                                '${l['time'] ?? ''}, phòng ${l['room'] ?? ''}',
                            onTap: () => widget.onOpenLessonDetail(
                              lessonIndex: idx + 1,
                              subject: l['subj'] ?? '',
                              time: l['time'] ?? '',
                              teacher: l['teacher'] ?? '',
                              room: l['room'] ?? '',
                            ),
                          );
                        }).toList(),
                      ),
              ),
            ),
            Expanded(
              child: _buildFeedColumn(
                context,
                titlePrefix: 'Bài tập ',
                titleAccent: 'cần làm',
                showLeftBorder: true,
                onViewMore: () => widget.onSwitchTab(3),
                child: widget.hasHomeworkError
                    ? AppCardErrorWithRetry(
                        title: 'Không thể tải bài tập về nhà',
                        onRetry: widget.onRetryHomework,
                      )
                    : homework.isEmpty
                    ? const AppEmptyCard(
                        title: 'Không còn bài cần làm',
                        message: 'Em đã nộp tất cả bài tập được giao.',
                        icon: Icons.check_circle_outline,
                      )
                    : Column(
                        children: homework.take(3).toList().asMap().entries.map(
                          (entry) {
                            final idx = entry.key;
                            final hw = entry.value as Map;
                            final subj = hw['subject']?.toString() ?? 'Bài tập';
                            final due = hw['dueDate']?.toString() ?? 'Sắp tới';
                            return PortalNumberedFeedItem(
                              number: idx + 1,
                              title: hw['title']?.toString() ?? 'Bài tập mới',
                              subtitle: '$subj, hạn: $due',
                              onTap: () =>
                                  widget.onOpenTakeHomework(entry.value),
                            );
                          },
                        ).toList(),
                      ),
              ),
            ),
            Expanded(
              child: _buildFeedColumn(
                context,
                titlePrefix: 'Sách đọc ',
                titleAccent: 'mới',
                showLeftBorder: true,
                onViewMore: () => widget.onSwitchTab(2),
                child: widget.hasMaterialsError
                    ? AppCardErrorWithRetry(
                        title: 'Không thể tải sách đọc mới',
                        onRetry: widget.onRetryMaterials,
                      )
                    : materials.isEmpty
                    ? const AppEmptyCard(
                        title: 'Chưa có sách đọc mới',
                        message: 'Thầy cô chưa chia sẻ sách đọc mới cho lớp.',
                        icon: Icons.menu_book_outlined,
                      )
                    : Column(
                        children: materials
                            .take(3)
                            .toList()
                            .asMap()
                            .entries
                            .map((entry) {
                              final idx = entry.key;
                              final mat = entry.value as Map;
                              return PortalNumberedFeedItem(
                                number: idx + 1,
                                title:
                                    mat['title']?.toString() ??
                                    'Sách giáo khoa',
                                subtitle:
                                    (mat['subjectName'] ?? mat['subject'])
                                        ?.toString() ??
                                    'Học liệu số',
                                onTap: () => widget.onSwitchTab(2),
                              );
                            })
                            .toList(),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFeedColumn(
    BuildContext context, {
    required String titlePrefix,
    required String titleAccent,
    required bool showLeftBorder,
    required VoidCallback onViewMore,
    required Widget child,
  }) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final accentBrown = isDark
        ? const Color(0xFFE09145)
        : const Color(0xFFB5651D);
    final linkColor = isDark
        ? const Color(0xFF4CC3DE)
        : const Color(0xFF0B84A0);

    return Container(
      decoration: BoxDecoration(
        border: showLeftBorder
            ? Border(left: BorderSide(color: theme.dividerColor))
            : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(25, 6, 25, 3),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 50),
              child: Align(
                alignment: Alignment.topLeft,
                child: Text.rich(
                  TextSpan(
                    style: TextStyle(
                      fontSize: 19.5,
                      height: 25 / 19.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimaryOf(context),
                    ),
                    children: [
                      TextSpan(text: titlePrefix),
                      TextSpan(
                        text: titleAccent,
                        style: TextStyle(color: accentBrown),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 25),
            child: child,
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(25, 14, 15, 0),
            child: Align(
              alignment: Alignment.centerRight,
              child: OutlinedButton(
                onPressed: onViewMore,
                style: OutlinedButton.styleFrom(
                  backgroundColor: isDark
                      ? theme.colorScheme.surface
                      : Colors.white,
                  foregroundColor: linkColor,
                  overlayColor: linkColor.withValues(alpha: 0.10),
                  side: BorderSide(
                    color: isDark
                        ? theme.dividerColor
                        : const Color(0xFF8DB9C7),
                    width: 1.2,
                  ),
                  minimumSize: const Size(124, 36),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(6),
                  ),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Xem thêm',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        height: 1.15,
                      ),
                    ),
                    SizedBox(width: 6),
                    Icon(Icons.arrow_forward_rounded, size: 15),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMiddleAnnouncementRibbon(BuildContext context, Color primary) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 14),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withValues(
          alpha: 0.35,
        ),
        border: Border(bottom: BorderSide(color: theme.dividerColor)),
      ),
      child: Row(
        children: [
          Icon(Icons.auto_stories_rounded, size: 18, color: primary),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Khu vực học liệu & Hỗ trợ trực tuyến — Chọn đầu sách để mở trình đọc lật trang sắc nét.',
              style: TextStyle(
                fontSize: 13,
                color: AppColors.textSecondaryOf(context),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMainWithRightSidebar(
    BuildContext context, {
    required Color primary,
    required List<dynamic> materials,
  }) {
    final theme = Theme.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final mainInnerWidth = math.max(
          240.0,
          constraints.maxWidth - 280 - 56,
        );
        final cols = mainInnerWidth >= 560 ? 3 : 2;
        const spacing = 16.0;
        final itemWidth = ((mainInnerWidth - spacing * (cols - 1)) / cols)
            .floorToDouble();

        return IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Main Left (~70-75%)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(28),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Container(
                        padding: const EdgeInsets.only(bottom: 10),
                        decoration: BoxDecoration(
                          border: Border(
                            bottom: BorderSide(color: theme.dividerColor),
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'TỦ SÁCH & HỌC LIỆU',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                color: primary,
                              ),
                            ),
                            TextButton(
                              onPressed: () => widget.onSwitchTab(2),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text('Mở thư viện'),
                                  SizedBox(width: 4),
                                  Icon(Icons.arrow_forward_rounded, size: 14),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      if (materials.isEmpty)
                        const AppEmptyCard(
                          title: 'Không có học liệu phù hợp',
                          message: 'Thử xóa từ khóa tìm kiếm hoặc mở tab Sách học để xem toàn bộ.',
                          icon: Icons.library_books_outlined,
                        )
                      else
                        Wrap(
                          key: const Key('student_desktop_book_wrap'),
                          spacing: spacing,
                          runSpacing: spacing,
                          children: materials.take(3).map((mat) {
                            return SizedBox(
                              width: itemWidth,
                              child: DesktopBookShowcaseCard(
                                data: Map<String, dynamic>.from(mat as Map),
                              ),
                            );
                          }).toList(),
                        ),
                      const SizedBox(height: 28),
                      StudentPortalGamesSection(
                        primary: primary,
                        itemWidth: ((mainInnerWidth - spacing) / 2).floorToDouble(),
                        spacing: spacing,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildPortalFooter(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 18),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: theme.dividerColor)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            'Đại Việt School Portal, Giáo dục Đại Việt',
            style: TextStyle(
              fontSize: 12,
              color: AppColors.textSecondaryOf(context),
            ),
          ),
          OutlinedButton.icon(
            onPressed: widget.onLogout,
            icon: const Icon(Icons.logout, size: 15, color: AppColors.error),
            label: const Text(
              'Đăng xuất tài khoản',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.bold,
                color: AppColors.error,
              ),
            ),
            style: OutlinedButton.styleFrom(
              side: BorderSide(color: AppColors.error.withValues(alpha: 0.35)),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
