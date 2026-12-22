import 'package:shared_preferences/shared_preferences.dart';

/// Quyết định tốc độ splash sau đăng nhập.
///
/// - Lần đăng nhập đầu tiên trên thiết bị: Mượt (1x).
/// - Các lần sau: Nhanh (5/3x).
/// Chỉ dùng cho luồng đăng nhập mới (không dùng cho khôi phục phiên).
class PostLoginSplashPolicy {
  PostLoginSplashPolicy({Future<SharedPreferences>? prefs})
      : _prefs = prefs ?? SharedPreferences.getInstance();

  static const String seenKey = 'post_login_splash_seen_v1';

  final Future<SharedPreferences> _prefs;

  Future<bool> isFirstRun() async {
    final prefs = await _prefs;
    return !(prefs.getBool(seenKey) ?? false);
  }

  Future<void> markSeen() async {
    final prefs = await _prefs;
    await prefs.setBool(seenKey, true);
  }

  /// Trả về hệ số tốc độ: 1.0 = Mượt (~5s), 5/3 = Nhanh (~3s).
  Future<double> resolveSpeed() async {
    final first = await isFirstRun();
    // Đánh dấu đã xem trước khi chạy để lần sau là Nhanh.
    await markSeen();
    return first ? 1.0 : (5 / 3);
  }
}
