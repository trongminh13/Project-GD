import 'package:material_ui/material_ui.dart';
import 'package:ashadeep/core/theme/app_colors.dart';
import 'package:ashadeep/core/theme/theme_manager.dart';
import 'package:ashadeep/core/widgets/adaptive_portal_modal.dart';
import 'package:ashadeep/core/widgets/app_shell.dart';

/// Hộp thoại chọn Giao diện & Cá nhân hóa (Dark Mode, Màu chữ, Hình nền học đường)
/// dùng chung cho mọi vai trò, tự động mở Dialog căn giữa trên Web hoặc BottomSheet trên Mobile.
class AppearanceSettingsModal {
  AppearanceSettingsModal._();

  static Future<void> show(
    BuildContext context,
    ThemeManager themeManager, {
    Key? dialogKey,
  }) {
    return AdaptivePortalModal.show<void>(
      context: context,
      dialogKey: dialogKey,
      maxWidth: 640,
      maxHeight: 580,
      builder: (ctx, isDesktop) => StatefulBuilder(
        builder: (ctx, setSheetState) => _buildSurface(
          ctx,
          setSheetState,
          themeManager,
          isDesktopDialog: isDesktop,
        ),
      ),
    );
  }

  static Widget _buildSurface(
    BuildContext ctx,
    StateSetter setSheetState,
    ThemeManager themeManager, {
    required bool isDesktopDialog,
  }) {
    final isDark = Theme.of(ctx).brightness == Brightness.dark;
    final currentMode = themeManager.textColorMode;
    final currentBg = themeManager.bgImagePath;
    final bg = isDark ? Theme.of(ctx).colorScheme.surface : AppColors.cardBg;
    final textMain = isDark
        ? const Color(0xFFF5F5F5)
        : AppColors.textMainOf(ctx);
    final textSub = isDark
        ? const Color(0xFFB0B7C3)
        : AppColors.textSubOf(ctx);
    final primary = isDark ? const Color(0xFF7FA6FF) : AppColors.primary;
    final cardBorder = isDark ? Colors.white24 : AppColors.cardBorder;
    final subtleBorder = isDark ? Colors.white12 : AppColors.border;
    final surfaceAlt = isDark ? const Color(0xFF1E2430) : AppColors.surfaceAlt;

    return Material(
      color: bg,
      borderRadius: isDesktopDialog
          ? BorderRadius.circular(20)
          : const BorderRadius.vertical(top: Radius.circular(16)),
      clipBehavior: Clip.antiAlias,
      child: SafeArea(
        top: false,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: isDesktopDialog
                ? 580
                : MediaQuery.of(ctx).size.height * 0.85,
          ),
          child: Padding(
            padding: EdgeInsets.all(isDesktopDialog ? 22 : 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.palette_outlined, color: primary),
                        const SizedBox(width: 8),
                        Text(
                          'Giao diện & Cá nhân hóa',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: textMain,
                          ),
                        ),
                      ],
                    ),
                    IconButton(
                      icon: Icon(Icons.close, color: textSub),
                      onPressed: () => Navigator.of(ctx).pop(),
                    ),
                  ],
                ),
                const Divider(),
                Expanded(
                  child: ListView(
                    children: [
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          'Chế độ Tối (Dark Mode)',
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            color: textMain,
                          ),
                        ),
                        value: themeManager.isDark,
                        onChanged: (_) async {
                          await themeManager.toggleTheme();
                          setSheetState(() {});
                        },
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'MÀU CHỮ GIAO DIỆN',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: textSub,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          _colorChip(
                            label: 'Mặc định',
                            color: const Color(0xFF202124),
                            selected:
                                currentMode == AppTextColorMode.defaultBlack,
                            isDark: isDark,
                            primary: primary,
                            textMain: textMain,
                            subtleBorder: subtleBorder,
                            surfaceAlt: surfaceAlt,
                            onTap: () async {
                              await themeManager.setTextColorMode(
                                AppTextColorMode.defaultBlack,
                              );
                              setSheetState(() {});
                            },
                          ),
                          _colorChip(
                            label: 'Xanh lá',
                            color: const Color(0xFF1B5E20),
                            selected: currentMode == AppTextColorMode.green,
                            isDark: isDark,
                            primary: primary,
                            textMain: textMain,
                            subtleBorder: subtleBorder,
                            surfaceAlt: surfaceAlt,
                            onTap: () async {
                              await themeManager.setTextColorMode(
                                AppTextColorMode.green,
                              );
                              setSheetState(() {});
                            },
                          ),
                          _colorChip(
                            label: 'Xanh lục',
                            color: const Color(0xFF004D40),
                            selected: currentMode == AppTextColorMode.emerald,
                            isDark: isDark,
                            primary: primary,
                            textMain: textMain,
                            subtleBorder: subtleBorder,
                            surfaceAlt: surfaceAlt,
                            onTap: () async {
                              await themeManager.setTextColorMode(
                                AppTextColorMode.emerald,
                              );
                              setSheetState(() {});
                            },
                          ),
                          _colorChip(
                            label: 'Hồng',
                            color: const Color(0xFFAD1457),
                            selected: currentMode == AppTextColorMode.pink,
                            isDark: isDark,
                            primary: primary,
                            textMain: textMain,
                            subtleBorder: subtleBorder,
                            surfaceAlt: surfaceAlt,
                            onTap: () async {
                              await themeManager.setTextColorMode(
                                AppTextColorMode.pink,
                              );
                              setSheetState(() {});
                            },
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      Text(
                        'HÌNH NỀN HỌC ĐƯỜNG',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: textSub,
                        ),
                      ),
                      const SizedBox(height: 10),
                      GridView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: isDesktopDialog ? 3 : 2,
                          crossAxisSpacing: 10,
                          mainAxisSpacing: 10,
                          childAspectRatio: 1.5,
                        ),
                        itemCount: ThemeManager.availableBackgrounds.length,
                        itemBuilder: (_, index) {
                          final item = ThemeManager.availableBackgrounds[index];
                          final selected = currentBg == item.assetPath;
                          return InkWell(
                            borderRadius: BorderRadius.circular(10),
                            onTap: () async {
                              await themeManager.setBackgroundImage(
                                item.assetPath,
                              );
                              setSheetState(() {});
                            },
                            child: Container(
                              clipBehavior: Clip.antiAlias,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: selected ? primary : cardBorder,
                                  width: selected ? 2.5 : 1.0,
                                ),
                              ),
                              child: Stack(
                                fit: StackFit.expand,
                                children: [
                                  AppThemedBackdrop(
                                    bgImagePath: item.assetPath,
                                    lightOverlayAlpha: 0.0,
                                    darkOverlayAlpha: 0.0,
                                  ),
                                  Positioned(
                                    left: 0,
                                    right: 0,
                                    bottom: 0,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 4,
                                      ),
                                      color: Colors.black.withValues(
                                        alpha: 0.65,
                                      ),
                                      child: Text(
                                        item.nameVi,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.bold,
                                        ),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ),
                                ],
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
      ),
    );
  }

  static Widget _colorChip({
    required String label,
    required Color color,
    required bool selected,
    required bool isDark,
    required Color primary,
    required Color textMain,
    required Color subtleBorder,
    required Color surfaceAlt,
    required VoidCallback onTap,
  }) {
    final activeAccent =
        (isDark && color == const Color(0xFF202124)) ? primary : color;

    return ChoiceChip(
      label: Text(
        label,
        style: TextStyle(
          color: selected ? activeAccent : textMain,
          fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
        ),
      ),
      avatar: CircleAvatar(backgroundColor: color, radius: 8),
      selected: selected,
      selectedColor: activeAccent.withValues(alpha: 0.14),
      backgroundColor: surfaceAlt,
      checkmarkColor: activeAccent,
      side: BorderSide(
        color: selected ? activeAccent : subtleBorder,
        width: selected ? 1.5 : 1.0,
      ),
      onSelected: (_) => onTap(),
    );
  }
}
