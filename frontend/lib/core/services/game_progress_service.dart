import 'package:ashadeep/core/config/feature_flags.dart';
import 'package:ashadeep/core/network/api_client.dart';
import 'package:ashadeep/utils/constants.dart';
import 'package:flutter/foundation.dart';

class GameProgressService {
  static final GameProgressService _instance = GameProgressService._internal();
  factory GameProgressService() => _instance;
  GameProgressService._internal()
      : _apiClient = ApiClient.instance,
        forceDemoMode = null;

  @visibleForTesting
  GameProgressService.forTesting({ApiClient? apiClient, this.forceDemoMode})
      : _apiClient = apiClient ?? ApiClient.instance;

  final ApiClient _apiClient;
  final bool? forceDemoMode;

  bool get _isDemoMode =>
      forceDemoMode ?? (ApiConstants.isDemoMode || FeatureFlags.useDemoFallback);

  Future<Map<String, dynamic>?> getSummary() async {
    if (_isDemoMode) {
      return null;
    }
    try {
      final data = await _apiClient.get('/student/games/summary');
      if (data is Map) {
        return Map<String, dynamic>.from(data);
      }
    } catch (_) {}
    return null;
  }

  Future<Map<String, dynamic>?> submitScore({
    required String gameCode,
    required int score,
    String? subjectName,
    int? maxScore,
    int? durationSeconds,
  }) async {
    if (_isDemoMode || gameCode.trim().isEmpty || score < 0) {
      return null;
    }
    try {
      final data = await _apiClient.post(
        '/student/games/scores',
        body: {
          'gameCode': gameCode.trim(),
          'score': score,
          if (subjectName != null && subjectName.trim().isNotEmpty)
            'subjectName': subjectName.trim(),
          'maxScore': ?maxScore,
          'durationSeconds': ?durationSeconds,
        },
      );
      if (data is Map) {
        return Map<String, dynamic>.from(data);
      }
    } catch (_) {}
    return null;
  }

  /// Gửi kết quả chi tiết lượt chơi Âm nhạc Gõ nhịp (stub cho endpoint tương lai
  /// `POST /api/games/rhythm/attempts`), đồng thời lưu điểm tổng quát qua endpoint
  /// hiện có `POST /api/student/games/scores` để học sinh nhận ngay điểm & huy hiệu.
  Future<Map<String, dynamic>?> submitRhythmAttempt(
    Map<String, dynamic> attemptPayload,
  ) async {
    final score = (attemptPayload['score'] as num?)?.round() ?? 0;
    final maxScore = (attemptPayload['maxScore'] as num?)?.round() ?? 100;
    final durationSeconds =
        (attemptPayload['durationSeconds'] as num?)?.round() ?? 0;

    final savedScore = await submitScore(
      gameCode: 'music_rhythm',
      subjectName: 'Âm nhạc',
      score: score,
      maxScore: maxScore,
      durationSeconds: durationSeconds,
    );

    // TODO(backend): Bật gọi POST /api/games/rhythm/attempts khi backend bổ sung
    // bảng thống kê accuracy, maxCombo, avgOffsetMs và mảng offsetsMs cho giáo viên.
    if (_isDemoMode) {
      return {
        'stub': true,
        'endpoint': '/api/games/rhythm/attempts',
        'attempt': attemptPayload,
      };
    }
    return savedScore;
  }
}
