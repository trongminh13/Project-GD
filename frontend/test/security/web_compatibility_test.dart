import 'dart:io';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:ashadeep/core/config/feature_flags.dart';
import 'package:ashadeep/core/theme/theme_manager.dart';
import 'package:ashadeep/features/admin/screens/bulk_import_screen.dart';
import 'package:ashadeep/features/parent/screens/parent_fees_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Flutter Web Compatibility Fixes', () {
    test('ApiClient does not import dart:io directly', () {
      final content = File(
        'lib/core/network/api_client.dart',
      ).readAsStringSync();
      expect(content.contains("import 'dart:io';"), isFalse);
      expect(content.contains('import "dart:io";'), isFalse);
    });

    test('BulkImportScreen uses bytes upload for Web compatibility', () {
      final content = File(
        'lib/features/admin/screens/bulk_import_screen.dart',
      ).readAsStringSync();
      expect(content.contains('withData: true'), isTrue);
      expect(content.contains('MultipartFile.fromBytes'), isTrue);
    });

    testWidgets('ParentFeesScreen mounts and disposes cleanly', (tester) async {
      FeatureFlags.useDemoFallback = true;
      await tester.pumpWidget(
        ChangeNotifierProvider(
          create: (_) => ThemeManager(),
          child: const MaterialApp(home: ParentFeesScreen(studentId: '1')),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 900));

      expect(find.byType(ParentFeesScreen), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    });

    testWidgets('BulkImportScreen mounts cleanly', (tester) async {
      await tester.pumpWidget(const MaterialApp(home: BulkImportScreen()));
      await tester.pumpAndSettle();

      expect(find.text('Nhập dữ liệu Excel hàng loạt'), findsOneWidget);
    });
  });
}
