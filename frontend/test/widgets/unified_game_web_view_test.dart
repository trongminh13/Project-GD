import 'dart:convert';

import 'package:ashadeep/features/student/widgets/games/unified_game_web_view.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:webview_flutter_platform_interface/webview_flutter_platform_interface.dart';

class _RecordingWebViewPlatform extends WebViewPlatform {
  final List<String> executedJs = <String>[];
  final Map<String, JavaScriptChannelParams> channels =
      <String, JavaScriptChannelParams>{};

  void emitMessage(String channel, Map<String, dynamic> payload) {
    final params = channels[channel];
    if (params == null) {
      throw StateError('Channel "$channel" was not registered');
    }
    params.onMessageReceived(JavaScriptMessage(message: jsonEncode(payload)));
  }

  @override
  PlatformWebViewController createPlatformWebViewController(
    PlatformWebViewControllerCreationParams params,
  ) => _RecordingController(params, this);

  @override
  PlatformWebViewWidget createPlatformWebViewWidget(
    PlatformWebViewWidgetCreationParams params,
  ) => _StubWebViewWidget(params);

  @override
  PlatformWebViewCookieManager createPlatformCookieManager(
    PlatformWebViewCookieManagerCreationParams params,
  ) => _StubCookieManager(params);

  @override
  PlatformNavigationDelegate createPlatformNavigationDelegate(
    PlatformNavigationDelegateCreationParams params,
  ) => _StubNavigationDelegate(params);
}

class _RecordingController extends PlatformWebViewController {
  _RecordingController(super.params, this.host) : super.implementation();

  final _RecordingWebViewPlatform host;

  @override
  Future<void> setJavaScriptMode(JavaScriptMode javaScriptMode) async {}

  @override
  Future<void> setBackgroundColor(Color color) async {}

  @override
  Future<void> setPlatformNavigationDelegate(
    PlatformNavigationDelegate handler,
  ) async {}

  @override
  Future<void> addJavaScriptChannel(
    JavaScriptChannelParams javaScriptChannelParams,
  ) async {
    host.channels[javaScriptChannelParams.name] = javaScriptChannelParams;
  }

  @override
  Future<void> loadFlutterAsset(String key) async {}

  @override
  Future<void> runJavaScript(String javaScript) async {
    host.executedJs.add(javaScript);
  }
}

class _StubWebViewWidget extends PlatformWebViewWidget {
  _StubWebViewWidget(super.params) : super.implementation();

  @override
  Widget build(BuildContext context) => const SizedBox.expand();
}

class _StubCookieManager extends PlatformWebViewCookieManager {
  _StubCookieManager(super.params) : super.implementation();
}

class _StubNavigationDelegate extends PlatformNavigationDelegate {
  _StubNavigationDelegate(super.params) : super.implementation();

  @override
  Future<void> setOnPageStarted(PageEventCallback onPageStarted) async {}

  @override
  Future<void> setOnPageFinished(PageEventCallback onPageFinished) async {}

  @override
  Future<void> setOnWebResourceError(
    WebResourceErrorCallback onWebResourceError,
  ) async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('queues commands before ready and flushes them in order on ready', (
    tester,
  ) async {
    final platform = _RecordingWebViewPlatform();
    WebViewPlatform.instance = platform;
    final key = GlobalKey<UnifiedGameWebViewState>();

    await tester.pumpWidget(
      MaterialApp(
        home: UnifiedGameWebView(
          key: key,
          assetPath: 'assets/games/tech-lab/index.html',
          commandGlobal: 'RophimGame',
          lockLandscape: false,
        ),
      ),
    );

    key.currentState!.sendCommand({'type': 'setKit', 'kit': 'mechanic'});
    key.currentState!.sendCommand({'type': 'setMuted', 'muted': true});
    expect(platform.executedJs, isEmpty);

    platform.emitMessage('FlutterBridge', {'type': 'ready', 'version': '1.0.0'});
    expect(platform.executedJs.length, 2);
    expect(
      platform.executedJs[0],
      contains('window.RophimGame?.command('),
    );
    expect(platform.executedJs[0], contains('setKit'));
    expect(platform.executedJs[0], contains('mechanic'));
    expect(platform.executedJs[1], contains('setMuted'));
    expect(platform.executedJs[1], contains('true'));
  });

  testWidgets('sends pause and resume when autoResumeOnForeground is true', (
    tester,
  ) async {
    final platform = _RecordingWebViewPlatform();
    WebViewPlatform.instance = platform;
    final key = GlobalKey<UnifiedGameWebViewState>();

    await tester.pumpWidget(
      MaterialApp(
        home: UnifiedGameWebView(
          key: key,
          assetPath: 'assets/games/tech-lab/index.html',
          commandGlobal: 'RophimGame',
          autoResumeOnForeground: true,
          lockLandscape: false,
        ),
      ),
    );

    platform.emitMessage('FlutterBridge', {'type': 'ready', 'version': '1.0.0'});
    key.currentState!.didChangeAppLifecycleState(AppLifecycleState.paused);
    key.currentState!.didChangeAppLifecycleState(AppLifecycleState.resumed);

    expect(platform.executedJs.length, 2);
    expect(platform.executedJs[0], contains('pause'));
    expect(platform.executedJs[1], contains('resume'));
  });

  testWidgets(
    'sends pause only and skips auto-resume when autoResumeOnForeground is false',
    (tester) async {
      final platform = _RecordingWebViewPlatform();
      WebViewPlatform.instance = platform;
      final key = GlobalKey<UnifiedGameWebViewState>();

      await tester.pumpWidget(
        MaterialApp(
          home: UnifiedGameWebView(
            key: key,
            assetPath: 'assets/games/music-rhythm/index.html',
            commandGlobal: 'MusicRhythmGame',
            autoResumeOnForeground: false,
            lockLandscape: false,
          ),
        ),
      );

      platform.emitMessage('FlutterBridge', {'type': 'ready', 'version': '1.0.0'});
      key.currentState!.didChangeAppLifecycleState(AppLifecycleState.paused);
      key.currentState!.didChangeAppLifecycleState(AppLifecycleState.resumed);

      expect(platform.executedJs.length, 1);
      expect(platform.executedJs[0], contains('window.MusicRhythmGame?.command('));
      expect(platform.executedJs[0], contains('pause'));
    },
  );

  testWidgets('locks landscape + immersiveSticky on mount and restores on dispose', (
    tester,
  ) async {
    final platform = _RecordingWebViewPlatform();
    WebViewPlatform.instance = platform;
    final calls = <MethodCall>[];

    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (MethodCall call) async {
        calls.add(call);
        return null;
      },
    );
    addTearDown(() {
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      );
    });

    await tester.pumpWidget(
      const MaterialApp(
        home: UnifiedGameWebView(
          assetPath: 'assets/games/tech-lab/index.html',
          lockLandscape: true,
        ),
      ),
    );

    final mountOrient = calls.firstWhere(
      (c) => c.method == 'SystemChrome.setPreferredOrientations',
    );
    expect(
      mountOrient.arguments,
      ['DeviceOrientation.landscapeLeft', 'DeviceOrientation.landscapeRight'],
    );
    final mountUi = calls.firstWhere(
      (c) => c.method == 'SystemChrome.setEnabledSystemUIMode',
    );
    expect(mountUi.arguments, 'SystemUiMode.immersiveSticky');

    calls.clear();
    await tester.pumpWidget(const MaterialApp(home: SizedBox()));

    final disposeOrient = calls.firstWhere(
      (c) => c.method == 'SystemChrome.setPreferredOrientations',
    );
    expect((disposeOrient.arguments as List).length, 4);
    final disposeUi = calls.firstWhere(
      (c) => c.method == 'SystemChrome.setEnabledSystemUIMode',
    );
    expect(disposeUi.arguments, 'SystemUiMode.edgeToEdge');
  });
}
