import 'package:ashadeep/core/theme/app_colors.dart';
import 'package:material_ui/material_ui.dart';

/// Filter row dùng chung cho mọi bộ lọc ngang của Student.
///
/// Selected luôn dùng `AppColors.primary` (theme-aware), radius 16 theo
/// `AppColors.cardBorderRadius`; feature không tự đặt màu/radius riêng.
class AppFilterChipRow extends StatelessWidget {
  final List<String> options;
  final String selected;
  final ValueChanged<String> onChanged;

  const AppFilterChipRow({
    super.key,
    required this.options,
    required this.selected,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final accent = AppColors.primaryOf(context);
    final selectedForeground = isDark
        ? theme.colorScheme.onSurface
        : theme.colorScheme.onPrimary;

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: options.map((option) {
          final isSelected = option == selected;
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              label: Text(option),
              selected: isSelected,
              showCheckmark: false,
              onSelected: (value) {
                if (value && !isSelected) onChanged(option);
              },
              selectedColor: accent,
              backgroundColor: theme.colorScheme.surface,
              labelStyle: TextStyle(
                fontSize: 13,
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
                letterSpacing: 0,
                color: isSelected
                    ? selectedForeground
                    : theme.colorScheme.onSurface,
              ),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              shape: const RoundedRectangleBorder(
                borderRadius: AppColors.cardBorderRadius,
              ),
              side: BorderSide(
                color: isSelected ? accent : theme.dividerColor,
                width: AppColors.cardBorderWidth,
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}
