import 'package:ashadeep/core/enums/education_level.dart';
import 'package:ashadeep/core/theme/app_colors.dart';
import 'package:ashadeep/core/theme/primary_palette.dart';
import 'package:ashadeep/core/widgets/app_card_error_with_retry.dart';
import 'package:ashadeep/core/widgets/app_empty_card.dart';
import 'package:ashadeep/core/widgets/app_section_header.dart';
import 'package:ashadeep/core/widgets/homework_card.dart';
import 'package:ashadeep/core/widgets/responsive_web_frame.dart';
import 'package:ashadeep/core/widgets/student_page_frame.dart';
import 'package:ashadeep/core/widgets/student_page_header.dart';
import 'package:material_ui/material_ui.dart';

class StudentHomeworkTab extends StatelessWidget {
  final Map<String, dynamic>? profile;
  final List<dynamic> todoHomework;
  final List<dynamic> submittedHomework;
  final bool hasError;
  final Future<void> Function() onRefresh;
  final VoidCallback onRetry;
  final ValueChanged<dynamic> onOpenTakeHomework;
  final ValueChanged<dynamic> onOpenHomeworkResult;

  const StudentHomeworkTab({
    super.key,
    required this.profile,
    required this.todoHomework,
    required this.submittedHomework,
    required this.hasError,
    required this.onRefresh,
    required this.onRetry,
    required this.onOpenTakeHomework,
    required this.onOpenHomeworkResult,
  });

  @override
  Widget build(BuildContext context) {
    final educationLevel = EducationLevelHelper.fromGrade(
      profile?['grade'],
      profile?['educationLevel'],
    );
    final isPrimary = educationLevel == EducationLevel.primary;
    final isDesktop = ResponsiveWebFrame.isDesktop(context);

    final content = RefreshIndicator(
      color: AppColors.primary,
      onRefresh: onRefresh,
      child: ListView(
        padding: EdgeInsets.all(isDesktop ? 22 : 16),
        children: [
          // Desktop: page frame dùng chung; mobile: banner gọn cũ.
          if (isDesktop)
            const StudentPageHeader(
              icon: Icons.assignment_outlined,
              title: 'Bài tập của em',
              description:
                  'Làm bài ngay trong ứng dụng. Bài làm được lưu nháp tự động, hạn nộp tính theo giờ máy chủ.',
              tone: StudentPageTone.warning,
            )
          else
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                border: Border.all(
                  color: isPrimary
                      ? PrimaryPalette.warmAmber.borderColor
                      : AppColors.cardBorder,
                  width: isPrimary ? 1.5 : AppColors.cardBorderWidth,
                ),
                borderRadius: AppColors.cardBorderRadius,
                color: isPrimary
                    ? PrimaryPalette.warmAmber.bgColor
                    : Colors.white,
              ),
              child: Text(
                'Làm bài ngay trong ứng dụng. Bài làm được lưu nháp tự động, hạn nộp tính theo giờ máy chủ.',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: isPrimary ? FontWeight.w600 : FontWeight.normal,
                  color: isPrimary
                      ? PrimaryPalette.warmAmber.textColor
                      : AppColors.textSub,
                ),
              ),
            ),
          const SizedBox(height: 20),

          if (hasError)
            AppCardErrorWithRetry(
              title: 'Không thể tải danh sách bài tập',
              onRetry: onRetry,
            )
          else
            LayoutBuilder(
              builder: (context, constraints) {
                final todo = _buildHomeworkSection(
                  title: 'Cần làm (${todoHomework.length})',
                  items: todoHomework,
                  isPrimary: isPrimary,
                  onOpen: onOpenTakeHomework,
                  empty: const AppEmptyCard(
                    title: 'Không còn bài cần làm',
                    message: 'Em đã nộp tất cả bài tập được giao.',
                    icon: Icons.check_circle_outline,
                  ),
                );
                final submitted = _buildHomeworkSection(
                  title: 'Đã nộp (${submittedHomework.length})',
                  items: submittedHomework,
                  isPrimary: isPrimary,
                  onOpen: onOpenHomeworkResult,
                  empty: const AppEmptyCard(
                    title: 'Chưa nộp bài nào',
                    message: 'Bài đã nộp sẽ hiện ở đây cùng điểm số.',
                    icon: Icons.history_edu_outlined,
                  ),
                );
                if (!isDesktop || constraints.maxWidth < 1080) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [todo, const SizedBox(height: 24), submitted],
                  );
                }
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: todo),
                    const SizedBox(width: 16),
                    Expanded(child: submitted),
                  ],
                );
              },
            ),
        ],
      ),
    );

    if (!isDesktop) {
      return Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1240),
          child: content,
        ),
      );
    }
    return StudentPageFrame(child: content);
  }

  Widget _buildHomeworkSection({
    required String title,
    required List<dynamic> items,
    required bool isPrimary,
    required AppEmptyCard empty,
    required ValueChanged<dynamic> onOpen,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppSectionHeader(title: title),
        const SizedBox(height: 8),
        if (items.isEmpty)
          empty
        else
          ...items.toList().asMap().entries.map(
            (entry) => HomeworkCard(
              data: Map<String, dynamic>.from(entry.value as Map),
              mode: HomeworkCardMode.studentTake,
              isPrimary: isPrimary,
              paletteIndex: entry.key,
              onPrimaryAction: () => onOpen(entry.value),
              onCardTap: () => onOpen(entry.value),
            ),
          ),
      ],
    );
  }

  // ===================== TAB 4: BẢNG ĐIỂM & KẾT QUẢ HỌC TẬP (CHUẨN BỘ GD&ĐT VIỆT NAM) =====================
}
