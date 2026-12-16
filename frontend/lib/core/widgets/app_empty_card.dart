import 'package:material_ui/material_ui.dart';
import 'package:ashadeep/core/theme/app_colors.dart';

class AppEmptyCard extends StatelessWidget {
  final String title;
  final String message;
  final IconData? icon;

  const AppEmptyCard({
    super.key,
    required this.title,
    required this.message,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final bgColor = isDark
        ? theme.colorScheme.surfaceContainerLow
        : AppColors.cardBg;
    final borderColor = isDark ? theme.dividerColor : AppColors.cardBorder;
    final titleColor = isDark
        ? theme.colorScheme.onSurface
        : AppColors.textMain;
    final msgColor = isDark
        ? theme.colorScheme.onSurfaceVariant
        : AppColors.textSub;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      decoration: BoxDecoration(
        color: bgColor,
        border: Border.all(
          color: borderColor,
          width: AppColors.cardBorderWidth,
        ),
        borderRadius: AppColors.cardBorderRadius,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (icon != null) ...[
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Icon(icon, color: msgColor, size: 18),
                ),
                const SizedBox(width: 8),
              ],
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: titleColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            message,
            style: TextStyle(
              fontSize: 13,
              color: msgColor,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }
}
