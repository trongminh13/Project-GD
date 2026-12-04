import 'package:ashadeep/core/enums/education_level.dart';
import 'package:ashadeep/core/theme/app_colors.dart';
import 'package:ashadeep/core/widgets/app_card_error_with_retry.dart';
import 'package:ashadeep/core/widgets/app_empty_card.dart';
import 'package:ashadeep/core/widgets/material_card.dart';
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

    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: onRefresh,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Banner thông tin
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              border: Border.all(
                color: isPrimary
                    ? const Color(0xFF93C5FD)
                    : AppColors.cardBorder,
                width: isPrimary ? 1.5 : AppColors.cardBorderWidth,
              ),
              borderRadius: isPrimary
                  ? BorderRadius.circular(14)
                  : AppColors.cardBorderRadius,
              color: isPrimary ? const Color(0xFFF0F7FF) : Colors.white,
            ),
            child: Text(
              'Sách giáo khoa và tài liệu học tập $levelTitle được chia sẻ cho lớp ${profile?['className'] ?? (isPrimary ? 'Lớp 1A' : '10A1')}.',
              style: TextStyle(
                fontSize: 13,
                fontWeight: isPrimary ? FontWeight.w600 : FontWeight.normal,
                color: isPrimary ? const Color(0xFF1E40AF) : AppColors.textSub,
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Bộ lọc môn học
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
                        ? const Color(0xFF3B82F6)
                        : AppColors.primary,
                    labelStyle: TextStyle(
                      color: isSel
                          ? Colors.white
                          : (isPrimary
                                ? const Color(0xFF1E40AF)
                                : AppColors.textMain),
                      fontWeight: isSel ? FontWeight.bold : FontWeight.normal,
                      fontSize: 13,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: isPrimary
                          ? BorderRadius.circular(10)
                          : AppColors.cardBorderRadius,
                    ),
                    side: BorderSide(
                      color: isSel
                          ? (isPrimary
                                ? const Color(0xFF3B82F6)
                                : AppColors.primary)
                          : (isPrimary
                                ? const Color(0xFF93C5FD)
                                : AppColors.cardBorder),
                      width: isPrimary ? 1.5 : AppColors.cardBorderWidth,
                    ),
                    backgroundColor: isPrimary
                        ? const Color(0xFFF0F7FF)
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
    );
  }

  // ===================== TAB 3: BÀI TẬP (LMS) =====================
}
