import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ashadeep/core/intro/post_login_splash_policy.dart';

void main() {
  group('PostLoginSplashPolicy', () {
    test('lần đầu trả về Mượt (1.0) và đánh dấu đã xem', () async {
      SharedPreferences.setMockInitialValues({});
      final policy = PostLoginSplashPolicy();
      final speed = await policy.resolveSpeed();
      expect(speed, 1.0);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool(PostLoginSplashPolicy.seenKey), true);
    });

    test('các lần sau trả về Nhanh (5/3)', () async {
      SharedPreferences.setMockInitialValues({
        PostLoginSplashPolicy.seenKey: true,
      });
      final policy = PostLoginSplashPolicy();
      final speed = await policy.resolveSpeed();
      expect(speed, closeTo(5 / 3, 0.0001));
    });
  });
}
