import 'package:flutter/material.dart';
import 'package:ashadeep/core/theme/app_colors.dart';

/// Banner danh hiệu khen thưởng — chỉ render khi model có `honorTitle` thật.
///
/// Dùng tông vàng "honor" đồng bộ với banner ở `MarkbookTableWidget` (Parent),
/// nhưng title dùng `honorTitleText` đậm hơn để đạt WCAG AA trên nền gradient.
class MarksHonorBanner extends StatelessWidget {
  final String honorTitle;

  const MarksHonorBanner({super.key, required this.honorTitle});

  @override
  Widget build(BuildContext context) {
    final title = honorTitle.trim();
    if (title.isEmpty) return const SizedBox.shrink();

    return Container(
      key: const Key('student_marks_honor_banner'),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.honorGradientStart, AppColors.honorGradientEnd],
        ),
        borderRadius: AppColors.cardBorderRadius,
        border: Border.all(color: AppColors.honorBorder),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.workspace_premium,
            color: AppColors.honorTitleText,
            size: 22,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text.rich(
              TextSpan(
                children: [
                  const TextSpan(
                    text: 'Danh hiệu khen thưởng: ',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      letterSpacing: 0,
                      height: 1.3,
                      color: AppColors.honorText,
                    ),
                  ),
                  TextSpan(
                    text: title,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0,
                      height: 1.3,
                      color: AppColors.honorTitleText,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
