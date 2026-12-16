import 'package:ashadeep/core/theme/theme_manager.dart';
import 'package:ashadeep/core/widgets/appearance_settings_modal.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

void showStudentThemeCustomizationSheet(BuildContext context) {
  ThemeManager? themeManager;
  try {
    themeManager = Provider.of<ThemeManager>(context, listen: false);
  } catch (_) {
    themeManager = null;
  }
  if (themeManager == null) return;

  AppearanceSettingsModal.show(
    context,
    themeManager,
    dialogKey: const Key('student_web_appearance_dialog'),
  );
}
