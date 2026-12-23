import 'package:material_ui/material_ui.dart';
import 'package:ashadeep/utils/constants.dart';

class AppShellHeaderSearchField extends StatelessWidget {
  final TextEditingController? searchController;
  final String? searchHint;
  final ValueChanged<String>? onSearchChanged;
  final ValueChanged<String>? onSearchSubmitted;
  final VoidCallback? onClearSearch;

  const AppShellHeaderSearchField({
    super.key,
    required this.searchController,
    required this.searchHint,
    required this.onSearchChanged,
    required this.onSearchSubmitted,
    required this.onClearSearch,
  });

  @override
  Widget build(BuildContext context) => _buildHeaderSearchField(
    context,
    Theme.of(context),
    AppColors.primaryOf(context),
  );

  Widget _buildHeaderSearchField(
    BuildContext context,
    ThemeData theme,
    Color primary,
  ) {
    final isDark = theme.brightness == Brightness.dark;
    final borderColor = isDark ? theme.dividerColor : const Color(0xFF9C948B);

    Widget buildField(bool hasText) {
      return Semantics(
        textField: true,
        label: 'Tìm kiếm',
        child: SizedBox(
          key: const Key('app_shell_header_search'),
          height: 46,
          child: TextField(
            controller: searchController,
            onChanged: onSearchChanged,
            onSubmitted: onSearchSubmitted,
            textInputAction: TextInputAction.search,
            style: TextStyle(
              fontSize: 15.5,
              color: AppColors.textPrimaryOf(context),
            ),
            decoration: InputDecoration(
              hintText: searchHint ?? 'Tìm kiếm...',
              hintStyle: TextStyle(
                fontSize: 15.5,
                color: AppColors.textSecondaryOf(context),
              ),
              prefixIconConstraints: const BoxConstraints(
                minWidth: 38,
                maxHeight: 42,
              ),
              prefixIcon: Padding(
                padding: const EdgeInsets.only(left: 12, right: 6),
                child: Icon(
                  Icons.search,
                  size: 21,
                  color: AppColors.textSecondaryOf(context),
                ),
              ),
              suffixIcon: hasText
                  ? IconButton(
                      tooltip: 'Xóa tìm kiếm',
                      padding: EdgeInsets.zero,
                      icon: Icon(
                        Icons.close,
                        size: 16,
                        color: AppColors.textSecondaryOf(context),
                      ),
                      onPressed: () {
                        searchController?.clear();
                        onSearchChanged?.call('');
                        onClearSearch?.call();
                      },
                    )
                  : null,
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 10,
                vertical: 10,
              ),
              filled: true,
              fillColor: isDark
                  ? Colors.white.withValues(alpha: 0.08)
                  : Colors.white.withValues(alpha: 0.78),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(21),
                borderSide: BorderSide(color: borderColor, width: 1),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(21),
                borderSide: BorderSide(color: borderColor, width: 1),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(21),
                borderSide: BorderSide(color: primary, width: 1.4),
              ),
            ),
          ),
        ),
      );
    }

    if (searchController == null) {
      return buildField(false);
    }
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: searchController!,
      builder: (context, value, _) => buildField(value.text.isNotEmpty),
    );
  }
}
