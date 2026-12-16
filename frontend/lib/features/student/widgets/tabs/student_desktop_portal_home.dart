import 'dart:math' as math;

import 'package:ashadeep/core/enums/education_level.dart';
import 'package:ashadeep/core/widgets/app_card_error_with_retry.dart';
import 'package:ashadeep/core/widgets/app_empty_card.dart';
import 'package:ashadeep/core/widgets/responsive_web_frame.dart';
import 'package:ashadeep/features/student/screens/student_book_detail_screen.dart';
import 'package:ashadeep/features/student/widgets/games/student_portal_games_section.dart';
import 'package:ashadeep/features/student/widgets/mascot/primary_animal_identity_card.dart';
import 'package:ashadeep/utils/constants.dart';
import 'package:ashadeep/utils/date_time_utils.dart';
import 'package:material_ui/material_ui.dart';

typedef StudentDesktopLessonCallback =
    void Function({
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
                painter: _BronzeDrumWatermarkPainter(),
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
                              _HeroStatRow(
                                icon: Icons.schedule_rounded,
                                label: 'Tiết học trong ngày',
                                value: '${widget.todayLessons.length} tiết',
                              ),
                              const SizedBox(height: 8),
                              _HeroStatRow(
                                icon: Icons.assignment_outlined,
                                label: 'Bài tập chưa nộp',
                                value: '${widget.todoHomework.length} bài',
                              ),
                              const SizedBox(height: 8),
                              _HeroStatRow(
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
                  child: _PortalShortcutCard(
                    key: const Key('shortcut_card_timetable'),
                    icon: Icons.calendar_month_rounded,
                    title: 'Thời khóa biểu tuần',
                    subtitle:
                        'Theo dõi lịch học từng buổi, phòng học và giáo viên giảng dạy.',
                    accent: primary,
                    trailingIllustration: const _MiniTimetableIllustration(),
                    onTap: () => widget.onSwitchTab(1),
                  ),
                ),
                const SizedBox(width: 24),
                Expanded(
                  child: _PortalShortcutCard(
                    key: const Key('shortcut_card_books'),
                    icon: Icons.menu_book_rounded,
                    title: 'Kho Sách SGK điện tử',
                    subtitle:
                        'Đọc sách giáo khoa tương tác lật trang theo đúng khối lớp.',
                    accent: const Color(0xFF0A86A5),
                    trailingIllustration:
                        const _MiniTextbookStackIllustration(),
                    onTap: () => widget.onSwitchTab(2),
                  ),
                ),
                const SizedBox(width: 24),
                Expanded(
                  child: _PortalShortcutCard(
                    key: const Key('shortcut_card_marks'),
                    icon: Icons.analytics_rounded,
                    title: 'Bảng điểm TT22 & TT27',
                    subtitle:
                        'Tra cứu điểm thường xuyên, giữa kỳ, cuối kỳ và nhận xét học bạ.',
                    accent: const Color(0xFFE8851A),
                    trailingIllustration: const _MiniMarksIllustration(),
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
                          return _NumberedFeedItem(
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
                            return _NumberedFeedItem(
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
                              return _NumberedFeedItem(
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
        final mainInnerWidth = (constraints.maxWidth - 280 - 56).clamp(
          240.0,
          960.0,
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
                          message:
                              'Thử xóa từ khóa tìm kiếm hoặc mở tab Sách học để xem toàn bộ.',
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
                              child: _DesktopBookShowcaseCard(
                                data: Map<String, dynamic>.from(mat as Map),
                              ),
                            );
                          }).toList(),
                        ),
                      const SizedBox(height: 28),
                      StudentPortalGamesSection(
                        primary: primary,
                        itemWidth: itemWidth,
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

class _HeroStatRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _HeroStatRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 16, color: Colors.white70),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            label,
            style: const TextStyle(fontSize: 12.5, color: Colors.white70),
          ),
        ),
        Text(
          value,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: Colors.white,
          ),
        ),
      ],
    );
  }
}

class _PortalShortcutCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Color accent;
  final Widget? trailingIllustration;
  final VoidCallback onTap;

  const _PortalShortcutCard({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.accent,
    this.trailingIllustration,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: theme.colorScheme.surfaceContainerLowest,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: theme.dividerColor),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(icon, size: 22, color: accent),
                  ),
                  ?trailingIllustration,
                ],
              ),
              const SizedBox(height: 14),
              Text(
                title,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimaryOf(context),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                subtitle,
                style: TextStyle(
                  fontSize: 12.5,
                  height: 1.45,
                  color: AppColors.textSecondaryOf(context),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NumberedFeedItem extends StatefulWidget {
  final int number;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _NumberedFeedItem({
    required this.number,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  State<_NumberedFeedItem> createState() => _NumberedFeedItemState();
}

class _NumberedFeedItemState extends State<_NumberedFeedItem> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final circleColor = isDark
        ? const Color(0xFFA0A0A0)
        : const Color(0xFF858585);
    final linkColor = isDark
        ? const Color(0xFF4CC3DE)
        : const Color(0xFF0B84A0);

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: widget.onTap,
          hoverColor: Colors.transparent,
          splashColor: linkColor.withValues(alpha: 0.12),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            curve: Curves.easeOutCubic,
            constraints: const BoxConstraints(minHeight: 54),
            padding: const EdgeInsets.fromLTRB(6, 8, 6, 8),
            decoration: BoxDecoration(
              color: _hovered
                  ? linkColor.withValues(alpha: isDark ? 0.14 : 0.08)
                  : Colors.transparent,
              border: Border(
                top: BorderSide(color: theme.dividerColor),
                left: BorderSide(
                  color: _hovered ? linkColor : Colors.transparent,
                  width: 3,
                ),
              ),
            ),
            child: Row(
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  width: 24,
                  height: 24,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: _hovered ? linkColor : Colors.transparent,
                    border: Border.all(
                      color: _hovered ? linkColor : circleColor,
                      width: 2,
                    ),
                  ),
                  child: Text(
                    '${widget.number}',
                    style: TextStyle(
                      fontSize: 13.5,
                      height: 1.0,
                      fontWeight: FontWeight.w700,
                      color: _hovered ? Colors.white : circleColor,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        widget.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12.5,
                          height: 18 / 12.5,
                          fontWeight: FontWeight.w700,
                          color: _hovered
                              ? (isDark
                                    ? const Color(0xFF7DD3FC)
                                    : const Color(0xFF07596C))
                              : linkColor,
                          decoration: _hovered
                              ? TextDecoration.underline
                              : TextDecoration.none,
                          decorationColor: linkColor,
                        ),
                      ),
                      Text(
                        widget.subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11,
                          height: 16 / 11,
                          color: _hovered
                              ? AppColors.textPrimaryOf(context)
                              : AppColors.textSecondaryOf(context),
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
    );
  }
}

class _DesktopBookShowcaseCard extends StatefulWidget {
  final Map<String, dynamic> data;

  const _DesktopBookShowcaseCard({required this.data});

  @override
  State<_DesktopBookShowcaseCard> createState() =>
      _DesktopBookShowcaseCardState();
}

class _DesktopBookShowcaseCardState extends State<_DesktopBookShowcaseCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final data = widget.data;
    final title = (data['title'] ?? 'Sách học').toString().trim();
    final subject = (data['subjectName'] ?? data['subject'] ?? 'Học liệu')
        .toString()
        .trim();
    final teacher = (data['teacherName'] ?? '').toString().trim();
    final files = data['files'];
    final firstFile = (files is List && files.isNotEmpty && files.first is Map)
        ? Map<String, dynamic>.from(files.first as Map)
        : null;
    final pageCount =
        (data['pageCount'] ?? firstFile?['pageCount'])?.toString().trim() ?? '';
    final (startColor, endColor) = subjectGradient(subject);

    final metaParts = <String>[
      if (teacher.isNotEmpty) teacher,
      if (pageCount.isNotEmpty) '$pageCount trang',
    ];
    final metaLine = metaParts.isNotEmpty
        ? metaParts.join(', ')
        : 'Sách giáo khoa điện tử';

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => StudentBookDetailScreen(data: data),
            ),
          ),
          borderRadius: BorderRadius.circular(10),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOutCubic,
            decoration: BoxDecoration(
              color: theme.colorScheme.surface,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: _hovered ? startColor : theme.dividerColor,
                width: _hovered ? 1.5 : 1.0,
              ),
              boxShadow: [
                BoxShadow(
                  color: _hovered
                      ? startColor.withValues(alpha: 0.18)
                      : Colors.black.withValues(alpha: isDark ? 0.2 : 0.05),
                  blurRadius: _hovered ? 18 : 8,
                  offset: Offset(0, _hovered ? 6 : 3),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(9),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    height: 118,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        AnimatedScale(
                          scale: _hovered ? 1.04 : 1.0,
                          duration: const Duration(milliseconds: 200),
                          child: Container(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [startColor, endColor],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                            ),
                          ),
                        ),
                        // Gáy sách dọc bên trái tạo chiều sâu thị giác
                        Positioned(
                          top: 0,
                          bottom: 0,
                          left: 0,
                          width: 11,
                          child: Container(
                            color: Colors.black.withValues(alpha: 0.22),
                          ),
                        ),
                        Positioned(
                          right: -8,
                          bottom: -10,
                          child: Icon(
                            Icons.menu_book_rounded,
                            size: 74,
                            color: Colors.white.withValues(alpha: 0.20),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(20, 12, 12, 12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Flexible(
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 3,
                                      ),
                                      decoration: BoxDecoration(
                                        color: Colors.white.withValues(
                                          alpha: 0.22,
                                        ),
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                      child: Text(
                                        subject.toUpperCase(),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.w800,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.black.withValues(
                                        alpha: 0.25,
                                      ),
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: const Text(
                                      'SGK SỐ',
                                      style: TextStyle(
                                        fontSize: 9.5,
                                        fontWeight: FontWeight.w700,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              Text(
                                subject,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                  height: 1.2,
                                  color: Colors.white,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(13),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: _hovered
                                ? startColor
                                : AppColors.textPrimaryOf(context),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                metaLine,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: AppColors.textSecondaryOf(context),
                                ),
                              ),
                            ),
                            Icon(
                              Icons.arrow_forward_ios_rounded,
                              size: 12,
                              color: _hovered
                                  ? startColor
                                  : AppColors.textSecondaryOf(context),
                            ),
                          ],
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
    );
  }
}

/// Watermark họa tiết trống đồng Đông Sơn đồng tâm tinh tế trên banner navy.
class _BronzeDrumWatermarkPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width * 0.68, size.height * 0.50);
    final ringPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.15
      ..color = const Color(0xFFFFFFFF).withValues(alpha: 0.14);
    final softPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.85
      ..color = const Color(0xFFD6E6FF).withValues(alpha: 0.10);

    const radii = [26.0, 46.0, 66.0, 88.0, 112.0, 138.0];
    for (int i = 0; i < radii.length; i++) {
      canvas.drawCircle(center, radii[i], i.isEven ? ringPaint : softPaint);
    }

    // Ngôi sao 12 cánh cách điệu ở tâm trống đồng
    const rayCount = 12;
    for (int i = 0; i < rayCount; i++) {
      final angle = (2 * math.pi * i) / rayCount;
      final start = Offset(
        center.dx + 10 * math.cos(angle),
        center.dy + 10 * math.sin(angle),
      );
      final end = Offset(
        center.dx + 44 * math.cos(angle),
        center.dy + 44 * math.sin(angle),
      );
      canvas.drawLine(start, end, ringPaint);
    }

    // Họa tiết vạch nhịp đồng tâm giữa vòng ngoài
    const tickCount = 36;
    for (int i = 0; i < tickCount; i++) {
      final angle = (2 * math.pi * i) / tickCount;
      final p1 = Offset(
        center.dx + 88 * math.cos(angle),
        center.dy + 88 * math.sin(angle),
      );
      final p2 = Offset(
        center.dx + 112 * math.cos(angle),
        center.dy + 112 * math.sin(angle),
      );
      canvas.drawLine(p1, p2, softPaint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Minh họa lưới thời khóa biểu thu nhỏ đặt góc phải thẻ lối tắt.
class _MiniTimetableIllustration extends StatelessWidget {
  const _MiniTimetableIllustration();

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      key: const Key('shortcut_timetable_illustration'),
      width: 96,
      height: 52,
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1F2633) : const Color(0xFFF6F8FC),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
          color: isDark ? const Color(0xFF333E52) : const Color(0xFFE0E6F0),
        ),
      ),
      child: Column(
        children: [
          Row(
            children: List.generate(
              4,
              (i) => Expanded(
                child: Container(
                  height: 6,
                  margin: EdgeInsets.only(right: i == 3 ? 0 : 3),
                  decoration: BoxDecoration(
                    color: i == 1
                        ? const Color(0xFF1A56DB).withValues(alpha: 0.72)
                        : (isDark
                              ? const Color(0xFF3A465C)
                              : const Color(0xFFD6DFED)),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 4),
          Expanded(
            child: Row(
              children: [
                _slot(const Color(0xFFDAE6FF), const Color(0xFF284378)),
                const SizedBox(width: 3),
                _slot(const Color(0xFFDDF3E8), const Color(0xFF1F5138)),
                const SizedBox(width: 3),
                _slot(const Color(0xFFFFF0D9), const Color(0xFF5C421C)),
                const SizedBox(width: 3),
                _slot(const Color(0xFFECEFF6), const Color(0xFF2F384A)),
              ],
            ),
          ),
          const SizedBox(height: 3),
          Expanded(
            child: Row(
              children: [
                _slot(const Color(0xFFECEFF6), const Color(0xFF2F384A)),
                const SizedBox(width: 3),
                _slot(const Color(0xFFFFE5E8), const Color(0xFF5A2631)),
                const SizedBox(width: 3),
                _slot(const Color(0xFFDAE6FF), const Color(0xFF284378)),
                const SizedBox(width: 3),
                _slot(const Color(0xFFDDF3E8), const Color(0xFF1F5138)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _slot(Color lightColor, Color darkColor) {
    return Expanded(
      child: Builder(
        builder: (context) {
          final isDark = Theme.of(context).brightness == Brightness.dark;
          return Container(
            decoration: BoxDecoration(
              color: isDark ? darkColor : lightColor,
              borderRadius: BorderRadius.circular(2),
            ),
          );
        },
      ),
    );
  }
}

/// Minh họa 3 cuốn SGK thu nhỏ xếp cạnh nhau cho thẻ Kho Sách SGK điện tử.
class _MiniTextbookStackIllustration extends StatelessWidget {
  const _MiniTextbookStackIllustration();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      key: const Key('shortcut_books_illustration'),
      width: 96,
      height: 52,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          _miniBook(
            bg: const Color(0xFFE6F0FF),
            spine: const Color(0xFF1D4ED8),
            label: 'Toán',
          ),
          const SizedBox(width: 4),
          _miniBook(
            bg: const Color(0xFFE7F7EF),
            spine: const Color(0xFF047857),
            label: 'Văn',
          ),
          const SizedBox(width: 4),
          _miniBook(
            bg: const Color(0xFFFFF4DC),
            spine: const Color(0xFFD97706),
            label: 'Anh',
          ),
        ],
      ),
    );
  }

  Widget _miniBook({
    required Color bg,
    required Color spine,
    required String label,
  }) {
    return Container(
      width: 28,
      height: 44,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: spine.withValues(alpha: 0.35), width: 1),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0B1C3D).withValues(alpha: 0.08),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 4,
            decoration: BoxDecoration(
              color: spine,
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(3),
                bottomLeft: Radius.circular(3),
              ),
            ),
          ),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 7,
                    fontWeight: FontWeight.w800,
                    color: spine,
                    height: 1.0,
                  ),
                ),
                const SizedBox(height: 3),
                Container(
                  width: 12,
                  height: 2,
                  decoration: BoxDecoration(
                    color: spine.withValues(alpha: 0.45),
                    borderRadius: BorderRadius.circular(1),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Minh họa thẻ bảng điểm & biểu đồ cột thu nhỏ cho thẻ Bảng điểm TT22 & TT27.
class _MiniMarksIllustration extends StatelessWidget {
  const _MiniMarksIllustration();

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      key: const Key('shortcut_marks_illustration'),
      width: 96,
      height: 52,
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF28221A) : const Color(0xFFFFFBF4),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
          color: isDark ? const Color(0xFF4A3B28) : const Color(0xFFF2DFC4),
        ),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                decoration: BoxDecoration(
                  color: const Color(0xFFE8851A).withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(3),
                ),
                child: const Text(
                  'TT22',
                  style: TextStyle(
                    fontSize: 6.5,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFFE8851A),
                    height: 1.1,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                decoration: BoxDecoration(
                  color: const Color(0xFF10B981).withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(3),
                ),
                child: const Text(
                  '10',
                  style: TextStyle(
                    fontSize: 6.5,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF047857),
                    height: 1.1,
                  ),
                ),
              ),
            ],
          ),
          const Spacer(),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              _bar(12, const Color(0xFF3B82F6)),
              const SizedBox(width: 4),
              _bar(18, const Color(0xFFE8851A)),
              const SizedBox(width: 4),
              _bar(15, const Color(0xFF0A86A5)),
              const SizedBox(width: 4),
              _bar(22, const Color(0xFF10B981)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _bar(double height, Color color) {
    return Expanded(
      child: Container(
        height: height,
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.85),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(2)),
        ),
      ),
    );
  }
}
