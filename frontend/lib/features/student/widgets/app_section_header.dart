import 'package:material_ui/material_ui.dart';
import 'package:ashadeep/core/theme/app_colors.dart';

class AppSectionHeader extends StatelessWidget {
  final String title;
  final String? linkLabel;
  final VoidCallback? onLink;

  const AppSectionHeader({
    super.key,
    required this.title,
    this.linkLabel,
    this.onLink,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final bounded = constraints.hasBoundedWidth;
        return Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          mainAxisSize: bounded ? MainAxisSize.max : MainAxisSize.min,
          children: [
            Flexible(
              fit: bounded ? FlexFit.tight : FlexFit.loose,
              child: Text(
                title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textMainOf(context),
                ),
              ),
            ),
            if (linkLabel != null && onLink != null) ...[
              const SizedBox(width: 8),
              Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: onLink,
                  borderRadius: AppColors.cardBorderRadius,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      border: Border.all(color: Colors.black, width: 1.0),
                      borderRadius: AppColors.cardBorderRadius,
                    ),
                    child: Text(
                      linkLabel!,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: Colors.black,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}
