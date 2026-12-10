import 'package:ashadeep/core/theme/app_colors.dart';
import 'package:ashadeep/core/widgets/app_card_error_with_retry.dart';
import 'package:ashadeep/core/widgets/app_empty_card.dart';
import 'package:ashadeep/core/widgets/app_filter_chip_row.dart';
import 'package:ashadeep/core/widgets/responsive_web_frame.dart';
import 'package:ashadeep/core/widgets/student_page_header.dart';
import 'package:flutter/material.dart';

class StudentNoticesTab extends StatelessWidget {
  final Map<String, dynamic>? profile;
  final List<Map<String, dynamic>> notices;
  final int unreadCount;
  final String selectedAudience;
  final bool hasError;
  final Future<void> Function() onRefresh;
  final VoidCallback onRetry;
  final ValueChanged<String> onAudienceChanged;
  final ValueChanged<Map<String, dynamic>> onOpenNoticeDetail;

  const StudentNoticesTab({
    super.key,
    required this.profile,
    required this.notices,
    required this.unreadCount,
    required this.selectedAudience,
    required this.hasError,
    required this.onRefresh,
    required this.onRetry,
    required this.onAudienceChanged,
    required this.onOpenNoticeDetail,
  });

  @override
  Widget build(BuildContext context) {
    final dynamicAudiences = <String>['Tất cả'];
    for (final n in notices) {
      final aud = (n['audience'] ?? '').toString().trim();
      if (aud.isNotEmpty && !dynamicAudiences.contains(aud)) {
        dynamicAudiences.add(aud);
      }
    }
    final audiences = dynamicAudiences.length > 1
        ? dynamicAudiences
        : <String>[
            'Tất cả',
            'Toàn trường',
            (profile?['className'] ?? 'Lớp 10A1').toString(),
          ];

    final filtered = selectedAudience == 'Tất cả'
        ? notices
        : notices
              .where(
                (n) => (n['audience'] ?? '').toString() == selectedAudience,
              )
              .toList();
    final isDesktop = ResponsiveWebFrame.isDesktop(context);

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
                  icon: Icons.campaign_outlined,
                  title: 'Bảng tin & Thông báo nhà trường',
                  description: unreadCount > 0
                      ? 'Em có $unreadCount thông báo mới chưa đọc.'
                      : 'Đã cập nhật đầy đủ mọi thông báo.',
                  tone: StudentPageTone.primary,
                )
              else
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    border: Border.all(
                      color: AppColors.cardBorder,
                      width: AppColors.cardBorderWidth,
                    ),
                    borderRadius: AppColors.cardBorderRadius,
                    color: Colors.white,
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          border: Border.all(
                            color: AppColors.primary.withValues(alpha: 0.3),
                          ),
                        ),
                        child: const Icon(
                          Icons.campaign,
                          color: AppColors.primary,
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Bảng tin & Thông báo nhà trường',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                                color: AppColors.textMain,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              unreadCount > 0
                                  ? 'Em có $unreadCount thông báo mới chưa đọc.'
                                  : 'Đã cập nhật đầy đủ mọi thông báo.',
                              style: TextStyle(
                                fontSize: 12.5,
                                color: unreadCount > 0
                                    ? AppColors.primary
                                    : AppColors.textSub,
                                fontWeight: unreadCount > 0
                                    ? FontWeight.w600
                                    : FontWeight.normal,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 16),

              // Bộ lọc phạm vi thông báo
              if (isDesktop)
                AppFilterChipRow(
                  options: audiences,
                  selected: selectedAudience,
                  onChanged: onAudienceChanged,
                )
              else
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: audiences.map((aud) {
                      final isSel = selectedAudience == aud;
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(aud),
                          selected: isSel,
                          onSelected: (val) {
                            if (val) onAudienceChanged(aud);
                          },
                          selectedColor: AppColors.primary,
                          labelStyle: TextStyle(
                            color: isSel ? Colors.white : AppColors.textMain,
                            fontWeight: isSel
                                ? FontWeight.bold
                                : FontWeight.normal,
                            fontSize: 13,
                          ),
                          shape: const RoundedRectangleBorder(
                            borderRadius: AppColors.cardBorderRadius,
                          ),
                          side: BorderSide(
                            color: isSel
                                ? AppColors.primary
                                : AppColors.cardBorder,
                            width: AppColors.cardBorderWidth,
                          ),
                          backgroundColor: Colors.white,
                        ),
                      );
                    }).toList(),
                  ),
                ),
              const SizedBox(height: 16),

              // Danh sách thông báo
              if (hasError)
                AppCardErrorWithRetry(
                  title: 'Không thể tải thông báo',
                  onRetry: onRetry,
                )
              else if (filtered.isEmpty)
                const AppEmptyCard(
                  title: 'Chưa có thông báo',
                  message: 'Không có thông báo nào trong danh mục này.',
                  icon: Icons.notifications_none_outlined,
                )
              else
                ...filtered.map((n) {
                  final isRead = n['isRead'] == true;
                  return InkWell(
                    onTap: () => onOpenNoticeDetail(n),
                    child: Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        border: Border.all(
                          color: isRead
                              ? AppColors.cardBorder
                              : AppColors.primary.withValues(alpha: 0.5),
                          width: isRead ? AppColors.cardBorderWidth : 1.5,
                        ),
                        borderRadius: AppColors.cardBorderRadius,
                        color: Colors.white,
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: AppColors.cardBorderRadius,
                              border: Border.all(
                                color: isRead
                                    ? AppColors.cardBorder
                                    : AppColors.primary.withValues(alpha: 0.3),
                                width: AppColors.cardBorderWidth,
                              ),
                            ),
                            child: Icon(
                              isRead
                                  ? Icons.notifications_none
                                  : Icons.notifications_active,
                              color: isRead
                                  ? AppColors.textSub
                                  : AppColors.primary,
                              size: 20,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: Colors.white,
                                        border: Border.all(
                                          color: AppColors.border,
                                        ),
                                      ),
                                      child: Text(
                                        n['audience'] ?? 'Chung',
                                        style: const TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w600,
                                          color: AppColors.textSub,
                                        ),
                                      ),
                                    ),
                                    const Spacer(),
                                    Wrap(
                                      spacing: 8,
                                      children: [
                                        Text(
                                          '${n['date']}',
                                          style: const TextStyle(
                                            fontSize: 12,
                                            color: AppColors.textSub,
                                          ),
                                        ),
                                        Text(
                                          '${n['time']}',
                                          style: const TextStyle(
                                            fontSize: 12,
                                            color: AppColors.textSub,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  n['title'] ?? '',
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: isRead
                                        ? FontWeight.w600
                                        : FontWeight.bold,
                                    color: AppColors.textMain,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  n['content'] ?? n['body'] ?? '',
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 13,
                                    color: AppColors.textSub,
                                    height: 1.35,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Row(
                                  children: [
                                    const Icon(
                                      Icons.person_outline,
                                      size: 14,
                                      color: AppColors.textSub,
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      n['sender'] ?? 'Nhà trường',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: AppColors.textSub,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                    const Spacer(),
                                    if (!isRead)
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 6,
                                          vertical: 2,
                                        ),
                                        decoration: const BoxDecoration(
                                          color: AppColors.primary,
                                          borderRadius: BorderRadius.zero,
                                        ),
                                        child: const Text(
                                          'Mới',
                                          style: TextStyle(
                                            fontSize: 10,
                                            fontWeight: FontWeight.bold,
                                            color: Colors.white,
                                            letterSpacing: 0,
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }),
            ],
          ),
        ),
      ),
    );
  }
}
