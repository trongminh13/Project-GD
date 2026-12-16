import 'package:material_ui/material_ui.dart';
import 'package:ashadeep/core/widgets/responsive_web_frame.dart';

/// Helper hiển thị modal thích ứng giữa Web Desktop (`Dialog` căn giữa)
/// và Mobile (`showModalBottomSheet` trượt từ đáy).
class AdaptivePortalModal {
  AdaptivePortalModal._();

  static Future<T?> show<T>({
    required BuildContext context,
    required Widget Function(BuildContext modalContext, bool isDesktop) builder,
    Key? dialogKey,
    double maxWidth = 640,
    double? maxHeight,
    bool isScrollControlled = true,
    Color? mobileBackgroundColor,
    ShapeBorder? mobileShape,
  }) {
    final isDesktop = ResponsiveWebFrame.isDesktop(context);
    if (isDesktop) {
      return showDialog<T>(
        context: context,
        builder: (ctx) => Dialog(
          key: dialogKey,
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 24,
            vertical: 24,
          ),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: maxWidth,
              maxHeight: maxHeight ?? MediaQuery.of(ctx).size.height * 0.85,
            ),
            child: builder(ctx, true),
          ),
        ),
      );
    }

    return showModalBottomSheet<T>(
      context: context,
      isScrollControlled: isScrollControlled,
      backgroundColor: mobileBackgroundColor ?? Colors.transparent,
      shape: mobileShape,
      builder: (ctx) => builder(ctx, false),
    );
  }
}
