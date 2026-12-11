import 'package:flutter/material.dart';
import 'package:ashadeep/core/models/markbook.dart';
import 'package:ashadeep/core/theme/app_colors.dart';

/// Thẻ Đánh giá Rèn luyện & Nhận xét GVCN + Dấu phê duyệt Ban Giám Hiệu
class MarksEndorsementCard extends StatelessWidget {
  final String classTeacher;
  final StudentMarkbook markbook;

  const MarksEndorsementCard({
    super.key,
    required this.classTeacher,
    required this.markbook,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final conduct = markbook.conduct?.trim();
    final conductLabel = (conduct != null && conduct.isNotEmpty)
        ? conduct
        : 'Chưa đối soát';
    final conductText = AppColors.performanceTextOf(context, conductLabel);
    final conductFill = AppColors.performanceFillOf(context, conductLabel);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: AppColors.cardBorderRadius,
        border: Border.all(
          color: AppColors.cardBorder,
          width: AppColors.cardBorderWidth,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.psychology_outlined,
                color: AppColors.primary,
                size: 22,
              ),
              const SizedBox(width: 8),
              Text(
                'Đánh giá rèn luyện & khen thưởng',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0,
                  color: AppColors.textMainOf(context),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Expanded(
                child: Text(
                  'Xếp loại rèn luyện / hạnh kiểm:',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w400,
                    letterSpacing: 0,
                    color: AppColors.textSub,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: conductFill.withValues(alpha: 0.12),
                  borderRadius: AppColors.cardBorderRadius,
                  border: Border.all(
                    color: conductFill.withValues(alpha: 0.40),
                  ),
                ),
                child: Text(
                  conductLabel,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0,
                    color: conductText,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: const BoxDecoration(
              color: AppColors.surfaceAlt,
              borderRadius: AppColors.cardBorderRadius,
            ),
            child: const Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.format_quote, color: AppColors.textSub, size: 20),
                SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Chưa có nhận xét',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w400,
                      letterSpacing: 0,
                      height: 1.4,
                      color: AppColors.textSub,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          // Trạng thái phê duyệt: chỉ hiển thị dữ liệu thật, không khẳng định
          // hồ sơ đã được ký số khi model chưa có thông tin phê duyệt.
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: AppColors.surfaceAlt,
              border: Border.all(color: AppColors.cardBorder),
              borderRadius: AppColors.cardBorderRadius,
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.info_outline,
                  size: 16,
                  color: AppColors.textSub,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Chưa có dữ liệu phê duyệt',
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0,
                      color: AppColors.textSub,
                    ),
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
