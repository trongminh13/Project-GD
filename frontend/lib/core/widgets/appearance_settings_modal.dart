import 'package:material_ui/material_ui.dart';
import 'package:ashadeep/core/theme/app_colors.dart';
import 'package:ashadeep/core/theme/theme_manager.dart';
import 'package:ashadeep/core/widgets/adaptive_portal_modal.dart';
import 'package:ashadeep/core/widgets/app_shell.dart';

/// Hộp thoại / giao diện chọn Giao diện & Cá nhân hóa (Dark Mode, Màu chữ, Hình nền học đường)
/// dùng chung cho mọi vai trò: nhúng trực tiếp (inline) trên Web Desktop hoặc mở BottomSheet trên Mobile.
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
      builder: (ctx, isDesktop) => Material(
        color: Theme.of(ctx).brightness == Brightness.dark
            ? Theme.of(ctx).colorScheme.surface
            : AppColors.cardBg,
        borderRadius: isDesktop
            ? BorderRadius.circular(20)
            : const BorderRadius.vertical(top: Radius.circular(16)),
        clipBehavior: Clip.antiAlias,
        child: SafeArea(
          top: false,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: isDesktop
                  ? 580
                  : MediaQuery.of(ctx).size.height * 0.85,
            ),
            child: AppearanceSettingsView(
              themeManager: themeManager,
              embedded: false,
              isDesktopDialog: isDesktop,
              onClose: () => Navigator.of(ctx).pop(),
            ),
          ),
        ),
      ),
    );
  }
}

/// Giao diện chọn Dark Mode, Màu chữ và Hình nền học đường có thể nhúng trực tiếp hoặc đặt trong modal.
class AppearanceSettingsView extends StatefulWidget {
  final ThemeManager themeManager;
  final bool embedded;
  final bool isDesktopDialog;
  final VoidCallback? onClose;

  const AppearanceSettingsView({
    super.key,
    required this.themeManager,
    this.embedded = true,
    this.isDesktopDialog = false,
    this.onClose,
  });

  @override
  State<AppearanceSettingsView> createState() => _AppearanceSettingsViewState();
}

class _AppearanceSettingsViewState extends State<AppearanceSettingsView> {
  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final themeManager = widget.themeManager;
    final currentMode = themeManager.textColorMode;
    final currentBg = themeManager.bgImagePath;
    final bg = isDark ? Theme.of(context).colorScheme.surface : AppColors.cardBg;
    final textMain = isDark
        ? const Color(0xFFF5F5F5)
        : AppColors.textMainOf(context);
    final textSub = isDark
        ? const Color(0xFFB0B7C3)
        : AppColors.textSubOf(context);
    final primary = isDark ? const Color(0xFF7FA6FF) : AppColors.primary;
    final cardBorder = isDark ? Colors.white24 : AppColors.cardBorder;
    final subtleBorder = isDark ? Colors.white12 : AppColors.border;
    final surfaceAlt = isDark ? const Color(0xFF1E2430) : AppColors.surfaceAlt;

    final bodyItems = <Widget>[
      Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Row(
              children: [
                Icon(Icons.palette_outlined, color: primary),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    'Giao diện & Cá nhân hóa',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: textMain,
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (widget.onClose != null)
            IconButton(
              icon: Icon(Icons.close, color: textSub),
              onPressed: widget.onClose,
            ),
        ],
      ),
      const Divider(),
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
          if (mounted) setState(() {});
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
            selected: currentMode == AppTextColorMode.defaultBlack,
            isDark: isDark,
            primary: primary,
            textMain: textMain,
            subtleBorder: subtleBorder,
            surfaceAlt: surfaceAlt,
            onTap: () async {
              await themeManager.setTextColorMode(AppTextColorMode.defaultBlack);
              if (mounted) setState(() {});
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
              await themeManager.setTextColorMode(AppTextColorMode.green);
              if (mounted) setState(() {});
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
              await themeManager.setTextColorMode(AppTextColorMode.emerald);
              if (mounted) setState(() {});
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
              await themeManager.setTextColorMode(AppTextColorMode.pink);
              if (mounted) setState(() {});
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
      LayoutBuilder(
        builder: (ctx, constraints) {
          final cols = widget.embedded
              ? (constraints.maxWidth >= 720 ? 3 : 2)
              : (widget.isDesktopDialog ? 3 : 2);
          return GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: cols,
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
                  await themeManager.setBackgroundImage(item.assetPath);
                  if (mounted) setState(() {});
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
                          color: Colors.black.withValues(alpha: 0.65),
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
          );
        },
      ),
    ];

    if (widget.embedded) {
      return SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Material(
          color: bg,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(
              color: cardBorder,
              width: AppColors.cardBorderWidth,
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: bodyItems,
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: EdgeInsets.all(widget.isDesktopDialog ? 22 : 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          bodyItems[0],
          bodyItems[1],
          Expanded(
            child: ListView(
              children: bodyItems.sublist(2),
            ),
          ),
        ],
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
