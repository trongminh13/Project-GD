import 'package:ashadeep/core/config/feature_flags.dart';
import 'package:ashadeep/core/network/api_client.dart';
import 'package:ashadeep/utils/constants.dart';
import 'package:flutter/foundation.dart';

class GameProgressService {
  static final GameProgressService _instance = GameProgressService._internal();
  factory GameProgressService() => _instance;
  GameProgressService._internal()
      : _apiClient = ApiClient.instance,
        _forceDemoMode = null;

  @visibleForTesting
  GameProgressService.forTesting({ApiClient? apiClient, bool? forceDemoMode})
      : _apiClient = apiClient ?? ApiClient.instance,
        _forceDemoMode = forceDemoMode;

  final ApiClient _apiClient;
  final bool? _forceDemoMode;

  bool get _isDemoMode =>
      _forceDemoMode ?? (ApiConstants.isDemoMode || FeatureFlags.useDemoFallback);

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
}
