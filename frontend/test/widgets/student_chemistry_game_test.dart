import 'package:ashadeep/features/student/screens/student_chemistry_game_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../helpers/fake_webview_platform.dart';

void main() {
  testWidgets('native chemistry screen opens the bundled 3D game asset', (
    tester,
  ) async {
    installFakeWebViewPlatform();
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(430, 900);
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      const MaterialApp(home: StudentChemistryGameScreen()),
    );
    await tester.pump();

    expect(find.text('Phòng thí nghiệm 3D'), findsOneWidget);
    expect(find.byType(WebViewWidget), findsOneWidget);
    expect(lastLoadedWebViewAsset, 'assets/games/chemistry-lab/index.html');
    expect(tester.takeException(), isNull);
  });
}
