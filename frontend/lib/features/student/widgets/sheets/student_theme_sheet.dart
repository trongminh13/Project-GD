import 'package:ashadeep/core/theme/app_colors.dart';
import 'package:ashadeep/core/theme/theme_manager.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

void showStudentThemeCustomizationSheet(BuildContext context) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => StatefulBuilder(
      builder: (context, setSheetState) {
        ThemeManager? themeManager;
        try {
          themeManager = Provider.of<ThemeManager>(context);
        } catch (_) {
          themeManager = null;
        }

        final currentMode =
            themeManager?.textColorMode ?? AppTextColorMode.defaultBlack;
        final currentBg = themeManager?.bgImagePath ?? 'images/school.jpg';

        return Material(
          color: Colors.white,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
          clipBehavior: Clip.antiAlias,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(context).size.height * 0.85,
            ),
            child: Padding(
              padding: EdgeInsets.only(
                top: 16,
                left: 16,
                right: 16,
                bottom: MediaQuery.of(context).viewInsets.bottom + 20,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 36,
                      height: 4,
                      margin: const EdgeInsets.only(bottom: 12),
                      decoration: BoxDecoration(
                        color: AppColors.border,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Row(
                        children: [
                          Icon(
                            Icons.palette_outlined,
                            color: AppColors.primary,
                            size: 22,
                          ),
                          SizedBox(width: 8),
                          Text(
                            'Giao diện & Cá nhân hóa',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: AppColors.textMain,
                            ),
                          ),
                        ],
                      ),
                      IconButton(
                        icon: const Icon(
                          Icons.close,
                          color: AppColors.textSub,
                          size: 22,
                        ),
                        onPressed: () => Navigator.of(ctx).pop(),
                        tooltip: 'Đóng',
                      ),
                    ],
                  ),
                  const Divider(
                    height: 16,
                    thickness: 1,
                    color: AppColors.border,
                  ),
                  Expanded(
                    child: ListView(
                      children: [
                        // Mục 1: Chọn màu chữ giao diện
                        const Text(
                          'MÀU CHỮ GIAO DIỆN',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 0.8,
                            color: AppColors.textSub,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            _buildTextColorOption(
                              label: 'Mặc định',
                              mode: AppTextColorMode.defaultBlack,
                              color: const Color(0xFF202124),
                              isSelected:
                                  currentMode == AppTextColorMode.defaultBlack,
                              onSelect: () {
                                themeManager?.setTextColorMode(
                                  AppTextColorMode.defaultBlack,
                                );
                                setSheetState(() {});
                              },
                            ),
                            const SizedBox(width: 8),
                            _buildTextColorOption(
                              label: 'Xanh lá',
                              mode: AppTextColorMode.green,
                              color: const Color(0xFF1B5E20),
                              isSelected: currentMode == AppTextColorMode.green,
                              onSelect: () {
                                themeManager?.setTextColorMode(
                                  AppTextColorMode.green,
                                );
                                setSheetState(() {});
                              },
                            ),
                            const SizedBox(width: 8),
                            _buildTextColorOption(
                              label: 'Xanh lục',
                              mode: AppTextColorMode.emerald,
                              color: const Color(0xFF004D40),
                              isSelected:
                                  currentMode == AppTextColorMode.emerald,
                              onSelect: () {
                                themeManager?.setTextColorMode(
                                  AppTextColorMode.emerald,
                                );
                                setSheetState(() {});
                              },
                            ),
                            const SizedBox(width: 8),
                            _buildTextColorOption(
                              label: 'Hồng',
                              mode: AppTextColorMode.pink,
                              color: const Color(0xFFAD1457),
                              isSelected: currentMode == AppTextColorMode.pink,
                              onSelect: () {
                                themeManager?.setTextColorMode(
                                  AppTextColorMode.pink,
                                );
                                setSheetState(() {});
                              },
                            ),
                          ],
                        ),
                        const SizedBox(height: 24),

                        // Mục 2: Chọn hình nền học đường
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'HÌNH NỀN HỌC ĐƯỜNG',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 0.8,
                                color: AppColors.textSub,
                              ),
                            ),
                            Text(
                              '${ThemeManager.availableBackgrounds.length} hình ảnh',
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.textSub,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        GridView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          gridDelegate:
                              const SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: 2,
                                crossAxisSpacing: 10,
                                mainAxisSpacing: 10,
                                childAspectRatio: 1.45,
                              ),
                          itemCount: ThemeManager.availableBackgrounds.length,
                          itemBuilder: (context, index) {
                            final b = ThemeManager.availableBackgrounds[index];
                            final isSelected = currentBg == b.assetPath;

                            return InkWell(
                              onTap: () {
                                themeManager?.setBackgroundImage(b.assetPath);
                                setSheetState(() {});
                              },
                              borderRadius: BorderRadius.zero,
                              child: Container(
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.zero,
                                  border: Border.all(
                                    color: isSelected
                                        ? AppColors.primary
                                        : AppColors.cardBorder,
                                    width: isSelected
                                        ? 2.5
                                        : AppColors.cardBorderWidth,
                                  ),
                                  boxShadow: [
                                    if (isSelected)
                                      BoxShadow(
                                        color: AppColors.primary.withValues(
                                          alpha: 0.25,
                                        ),
                                        blurRadius: 8,
                                        offset: const Offset(0, 2),
                                      ),
                                  ],
                                ),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.zero,
                                  child: Stack(
                                    fit: StackFit.expand,
                                    children: [
                                      Image.asset(
                                        b.assetPath,
                                        fit: BoxFit.cover,
                                        errorBuilder: (_, _, _) => Container(
                                          color: AppColors.surfaceAlt,
                                          child: const Icon(
                                            Icons.image_not_supported,
                                            color: AppColors.textSub,
                                          ),
                                        ),
                                      ),
                                      // Gradient đen mờ ở chân ảnh để đọc tên
                                      Positioned(
                                        left: 0,
                                        right: 0,
                                        bottom: 0,
                                        height: 38,
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 4,
                                          ),
                                          decoration: BoxDecoration(
                                            gradient: LinearGradient(
                                              begin: Alignment.bottomCenter,
                                              end: Alignment.topCenter,
                                              colors: [
                                                Colors.black.withValues(
                                                  alpha: 0.75,
                                                ),
                                                Colors.transparent,
                                              ],
                                            ),
                                          ),
                                          alignment: Alignment.bottomLeft,
                                          child: Text(
                                            b.nameVi,
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 12,
                                              fontWeight: FontWeight.bold,
                                            ),
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      ),
                                      if (isSelected)
                                        Positioned(
                                          top: 6,
                                          right: 6,
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 6,
                                              vertical: 2,
                                            ),
                                            decoration: BoxDecoration(
                                              color: AppColors.primary,
                                              borderRadius:
                                                  AppColors.cardBorderRadius,
                                            ),
                                            child: const Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Icon(
                                                  Icons.check,
                                                  size: 12,
                                                  color: Colors.white,
                                                ),
                                                SizedBox(width: 2),
                                                Text(
                                                  'Đang dùng',
                                                  style: TextStyle(
                                                    color: Colors.white,
                                                    fontSize: 10,
                                                    fontWeight: FontWeight.bold,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    ),
  );
}

Widget _buildTextColorOption({
  required String label,
  required AppTextColorMode mode,
  required Color color,
  required bool isSelected,
  required VoidCallback onSelect,
}) {
  return Expanded(
    child: InkWell(
      onTap: onSelect,
      borderRadius: BorderRadius.zero,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.zero,
          border: Border.all(
            color: isSelected ? AppColors.primary : AppColors.cardBorder,
            width: isSelected ? 2.0 : AppColors.cardBorderWidth,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                color: color,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.black.withValues(alpha: 0.15)),
              ),
              child: isSelected
                  ? const Icon(Icons.check, size: 14, color: Colors.white)
                  : null,
            ),
            const SizedBox(height: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                color: isSelected ? color : AppColors.textMain,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    ),
  );
}
