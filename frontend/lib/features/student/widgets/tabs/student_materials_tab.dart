import 'package:ashadeep/core/enums/education_level.dart';
import 'package:ashadeep/core/theme/app_colors.dart';
import 'package:ashadeep/core/theme/primary_palette.dart';
import 'package:ashadeep/core/widgets/app_card_error_with_retry.dart';
import 'package:ashadeep/core/widgets/app_empty_card.dart';
import 'package:ashadeep/core/widgets/app_filter_chip_row.dart';
import 'package:ashadeep/core/widgets/material_card.dart';
import 'package:ashadeep/core/widgets/responsive_web_frame.dart';
import 'package:ashadeep/core/widgets/student_page_header.dart';
import 'package:flutter/material.dart';

class StudentMaterialsTab extends StatelessWidget {
  final Map<String, dynamic>? profile;
  final List<dynamic> materials;
  final String selectedSubjectFilter;
  final bool hasError;
  final Future<void> Function() onRefresh;
  final VoidCallback onRetry;
  final ValueChanged<String> onSubjectFilterChanged;

  const StudentMaterialsTab({
    super.key,
    required this.profile,
    required this.materials,
    required this.selectedSubjectFilter,
    required this.hasError,
    required this.onRefresh,
    required this.onRetry,
    required this.onSubjectFilterChanged,
  });

  @override
  Widget build(BuildContext context) {
    final educationLevel = EducationLevelHelper.fromGrade(
      profile?['grade'],
      profile?['educationLevel'],
    );
    final isPrimary = educationLevel == EducationLevel.primary;
    final isDesktop = ResponsiveWebFrame.isDesktop(context);
    final subjects = EducationLevelHelper.getDefaultSubjects(educationLevel);
    final levelTitle = EducationLevelHelper.getTitle(educationLevel);
    final activeFilter = subjects.contains(selectedSubjectFilter)
        ? selectedSubjectFilter
        : 'Tất cả';
    final filtered = activeFilter == 'Tất cả'
        ? materials
        : materials
              .where((m) => (m['subjectName'] ?? '').toString() == activeFilter)
              .toList();

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1240),
        child: RefreshIndicator(
          color: AppColors.primary,
          onRefresh: onRefresh,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // Desktop: page frame dùng chung; mobile: banner gọn cũ.
              if (isDesktop)
                StudentPageHeader(
                  icon: Icons.menu_book_outlined,
                  title: 'Sách học liệu',
                  description:
                      'Sách giáo khoa và tài liệu học tập $levelTitle được chia sẻ cho lớp ${profile?['className'] ?? (isPrimary ? 'Lớp 1A' : '10A1')}.',
                  tone: StudentPageTone.primary,
                )
              else
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    border: Border.all(
                      color: isPrimary
                          ? PrimaryPalette.skyBlue.borderColor
                          : AppColors.cardBorder,
                      width: isPrimary ? 1.5 : AppColors.cardBorderWidth,
                    ),
                    borderRadius: AppColors.cardBorderRadius,
                    color: isPrimary
                        ? PrimaryPalette.skyBlue.bgColor
                        : Colors.white,
                  ),
                  child: Text(
                    'Sách giáo khoa và tài liệu học tập $levelTitle được chia sẻ cho lớp ${profile?['className'] ?? (isPrimary ? 'Lớp 1A' : '10A1')}.',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: isPrimary
                          ? FontWeight.w600
                          : FontWeight.normal,
                      color: isPrimary
                          ? PrimaryPalette.skyBlue.textColor
                          : AppColors.textSub,
                    ),
                  ),
                ),
              const SizedBox(height: 16),

              // Bộ lọc môn học
              if (isDesktop)
                AppFilterChipRow(
                  options: subjects,
                  selected: activeFilter,
                  onChanged: onSubjectFilterChanged,
                )
              else
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: subjects.map((subj) {
                      final isSel = activeFilter == subj;
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(subj),
                          selected: isSel,
                          onSelected: (val) {
                            if (val) onSubjectFilterChanged(subj);
                          },
                          selectedColor: isPrimary
                              ? PrimaryPalette.skyBlue.accentColor
                              : AppColors.primary,
                          labelStyle: TextStyle(
                            color: isSel
                                ? Colors.white
                                : (isPrimary
                                      ? PrimaryPalette.skyBlue.textColor
                                      : AppColors.textMain),
                            fontWeight: isSel
                                ? FontWeight.bold
                                : FontWeight.normal,
                            fontSize: 13,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: AppColors.cardBorderRadius,
                          ),
                          side: BorderSide(
                            color: isSel
                                ? (isPrimary
                                      ? PrimaryPalette.skyBlue.accentColor
                                      : AppColors.primary)
                                : (isPrimary
                                      ? PrimaryPalette.skyBlue.borderColor
                                      : AppColors.cardBorder),
                            width: isPrimary ? 1.5 : AppColors.cardBorderWidth,
                          ),
                          backgroundColor: isPrimary
                              ? PrimaryPalette.skyBlue.bgColor
                              : Colors.white,
                        ),
                      );
                    }).toList(),
                  ),
                ),
              const SizedBox(height: 16),

              // Danh sách tài liệu
              if (hasError)
                AppCardErrorWithRetry(
                  title: 'Không thể tải sách học liệu',
                  onRetry: onRetry,
                )
              else if (filtered.isEmpty)
                const AppEmptyCard(
                  title: 'Chưa có sách học',
                  message: 'Thầy cô chưa chia sẻ sách học cho môn này.',
                  icon: Icons.menu_book_outlined,
                )
              else
                ...filtered.toList().asMap().entries.map(
                  (entry) => MaterialCard(
                    data: Map<String, dynamic>.from(entry.value as Map),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  // ===================== TAB 3: BÀI TẬP (LMS) =====================
}
