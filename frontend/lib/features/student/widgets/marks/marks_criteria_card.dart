import 'package:flutter/material.dart';
import 'package:ashadeep/core/models/markbook.dart';
import 'package:ashadeep/core/theme/app_colors.dart';

/// Trạng thái đối soát rèn luyện: có dữ liệu đạt, có dữ liệu không đạt, hoặc
/// không có dữ liệu để kết luận. Null không được suy diễn thành "Đạt".
enum _ConductStatus { good, notGood, unreviewed }

/// Thẻ hiển thị tiêu chuẩn danh hiệu & phẩm chất năng lực theo cấp học
class MarksCriteriaCard extends StatelessWidget {
  final String level; // 'PRIMARY' | 'SECONDARY' | 'HIGH_SCHOOL'
  final StudentMarkbook markbook;

  const MarksCriteriaCard({
    super.key,
    required this.level,
    required this.markbook,
  });

  static _ConductStatus _conductStatusOf(String? conduct) {
    final value = conduct?.trim().toLowerCase();
    if (value == null || value.isEmpty) return _ConductStatus.unreviewed;
    if (value.contains('tốt')) return _ConductStatus.good;
    return _ConductStatus.notGood;
  }

  @override
  Widget build(BuildContext context) {
    if (level == 'PRIMARY') {
      return _buildPrimaryQualitiesAndCompetenciesCard(context);
    }
    if (level == 'HIGH_SCHOOL') {
      return _buildHighSchoolHonorSimulatorCard(context);
    }
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Text(
        'Chưa có dữ liệu đánh giá',
        style: TextStyle(fontSize: 12, color: AppColors.textSubOf(context)),
      ),
    );
  }

  /// KHU VỰC ĐẶC THÙ CẤP 1: 5 Phẩm chất chủ yếu & Năng lực cốt lõi (Thông tư 27)
  ///
  /// Model hiện tại chưa có dữ liệu đánh giá phẩm chất/năng lực, nên card chỉ
  /// hiển thị empty state. Không dựng sẵn giá trị "Đạt"/"Tốt" cho mọi học sinh.
  Widget _buildPrimaryQualitiesAndCompetenciesCard(BuildContext context) {
    final theme = Theme.of(context);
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
                Icons.favorite_outline,
                color: AppColors.levelElementaryFill,
                size: 22,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Đánh giá phẩm chất & năng lực (TT 27/2020)',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0,
                    color: AppColors.textMainOf(context),
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: AppColors.levelElementaryFill.withValues(alpha: 0.12),
                  borderRadius: AppColors.cardBorderRadius,
                ),
                child: const Text(
                  'Tiểu học',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0,
                    color: AppColors.levelElementaryTextLight,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
            decoration: const BoxDecoration(
              color: AppColors.surfaceAlt,
              borderRadius: AppColors.cardBorderRadius,
            ),
            child: const Text(
              'Chưa có dữ liệu đánh giá',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
                letterSpacing: 0,
                color: AppColors.textSub,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// KHU VỰC ĐẶC THÙ CẤP 3: Dự báo & Điều kiện đạt Danh hiệu HS Giỏi / Xuất sắc (Thông tư 22)
  Widget _buildHighSchoolHonorSimulatorCard(BuildContext context) {
    final theme = Theme.of(context);
    int count8 = 0;
    int count9 = 0;
    double minScore = 10.0;
    bool hasScore = false;

    for (final s in markbook.subjects) {
      final calculatedYearAvg =
          s.yearAvg ??
          (s.semester1?.avg != null && s.semester2?.avg != null
              ? ((s.semester1!.avg! + 2 * s.semester2!.avg!) / 3.0)
              : (s.semester2?.avg ?? s.semester1?.avg));
      if (calculatedYearAvg != null) {
        hasScore = true;
        if (calculatedYearAvg < minScore) minScore = calculatedYearAvg;
        if (calculatedYearAvg >= 8.0) count8++;
        if (calculatedYearAvg >= 9.0) count9++;
      }
    }
    if (!hasScore) minScore = 0.0;

    final conductStatus = _conductStatusOf(markbook.conduct);
    final isConductGood = conductStatus == _ConductStatus.good;
    final isConductReviewed = conductStatus != _ConductStatus.unreviewed;
    final isMinScorePass = hasScore && minScore >= 6.5;
    final canReviewHonor = hasScore && isConductReviewed;
    final isHonorGood = count8 >= 6 && isMinScorePass && isConductGood;
    final isHonorExcellent = count9 >= 6 && isMinScorePass && isConductGood;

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
              Expanded(
                child: Text(
                  'Tiêu chuẩn danh hiệu THPT (TT 22/2021)',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0,
                    color: AppColors.textMainOf(context),
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: AppColors.levelHighSchoolFill.withValues(alpha: 0.12),
                  borderRadius: AppColors.cardBorderRadius,
                ),
                child: const Text(
                  'THPT Cấp 3',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0,
                    color: AppColors.levelHighSchoolTextLight,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          // Bảng ô lưới 2 cột x 5 hàng điều kiện danh hiệu
          Container(
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: theme.colorScheme.surface,
              borderRadius: AppColors.cardBorderRadius,
              border: Border.all(color: AppColors.cardBorder, width: 1.0),
            ),
            child: Column(
              children: [
                // Hàng Header của bảng lưới
                Container(
                  color: AppColors.surfaceAlt,
                  child: IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Expanded(
                          flex: 65,
                          child: Padding(
                            padding: EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 8,
                            ),
                            child: Text(
                              'Tiêu chí xét danh hiệu (TT 22/2021)',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                letterSpacing: 0,
                                color: AppColors.textSub,
                              ),
                            ),
                          ),
                        ),
                        Container(width: 1, color: AppColors.cardBorder),
                        const Expanded(
                          flex: 35,
                          child: Padding(
                            padding: EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 8,
                            ),
                            child: Text(
                              'Kết quả đối soát',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                letterSpacing: 0,
                                color: AppColors.textSub,
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const Divider(
                  height: 1,
                  thickness: 1,
                  color: AppColors.cardBorder,
                ),
                // 5 Hàng dữ liệu đối soát
                _buildGridRow(
                  criteria: '1. Kết quả rèn luyện đạt mức TỐT',
                  result: switch (conductStatus) {
                    _ConductStatus.good => 'Đạt',
                    _ConductStatus.notGood => 'Chưa đạt',
                    _ConductStatus.unreviewed => 'Chưa đối soát',
                  },
                  isPass: switch (conductStatus) {
                    _ConductStatus.good => true,
                    _ConductStatus.notGood => false,
                    _ConductStatus.unreviewed => null,
                  },
                ),
                const Divider(
                  height: 1,
                  thickness: 1,
                  color: AppColors.cardBorder,
                ),
                _buildGridRow(
                  criteria:
                      '2. Các môn nhận xét (Thể dục, QP-AN, HĐTN) đạt mức ĐẠT',
                  result: 'Chưa đối soát',
                  isPass: null,
                ),
                const Divider(
                  height: 1,
                  thickness: 1,
                  color: AppColors.cardBorder,
                ),
                _buildGridRow(
                  criteria:
                      '3. Không có môn học nào dưới 6.5 (Môn thấp nhất: ${minScore.toStringAsFixed(1)})',
                  result: !hasScore
                      ? 'Chưa đối soát'
                      : (isMinScorePass ? 'Đạt' : 'Chưa đạt'),
                  isPass: !hasScore ? null : isMinScorePass,
                ),
                const Divider(
                  height: 1,
                  thickness: 1,
                  color: AppColors.cardBorder,
                ),
                _buildGridRow(
                  criteria:
                      '4. Có ít nhất 06 môn đạt ĐTB ≥ 8.0 (Hiện có: $count8/6 môn)',
                  result: canReviewHonor
                      ? (isHonorGood ? 'Học sinh giỏi' : 'Chưa đạt')
                      : 'Chưa đối soát',
                  isPass: canReviewHonor ? isHonorGood : null,
                  isHighlight: true,
                ),
                const Divider(
                  height: 1,
                  thickness: 1,
                  color: AppColors.cardBorder,
                ),
                _buildGridRow(
                  criteria:
                      '5. Có ít nhất 06 môn đạt ĐTB ≥ 9.0 (Hiện có: $count9/6 môn)',
                  result: canReviewHonor
                      ? (isHonorExcellent
                            ? 'Học sinh xuất sắc'
                            : (count9 < 6
                                  ? 'Cần thêm ${6 - count9} môn ≥ 9.0'
                                  : 'Chưa đạt'))
                      : 'Chưa đối soát',
                  isPass: canReviewHonor ? isHonorExcellent : null,
                  isHighlight: false,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGridRow({
    required String criteria,
    required String result,
    required bool? isPass,
    bool isHighlight = false,
  }) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            flex: 65,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              child: Text(
                criteria,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: isHighlight ? FontWeight.w600 : FontWeight.w500,
                  letterSpacing: 0,
                  color: AppColors.textMain,
                  height: 1.3,
                ),
              ),
            ),
          ),
          Container(width: 1, color: AppColors.cardBorder),
          Expanded(
            flex: 35,
            child: Container(
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
              child: Text(
                result,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0,
                  color: isPass == null
                      ? AppColors.textSub
                      : (isPass
                            ? AppColors.performanceTextLightOf(result)
                            : AppColors.textSub),
                ),
                textAlign: TextAlign.center,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
