import 'package:ashadeep/core/config/feature_flags.dart';
import 'package:ashadeep/core/network/api_client.dart';
import 'package:ashadeep/utils/constants.dart';
import 'package:flutter/foundation.dart';

class TextbookService {
  static final TextbookService _instance = TextbookService._internal();
  factory TextbookService() => _instance;
  TextbookService._internal()
      : _apiClient = ApiClient.instance,
        forceDemoMode = null;

  @visibleForTesting
  TextbookService.forTesting({ApiClient? apiClient, this.forceDemoMode})
      : _apiClient = apiClient ?? ApiClient.instance;

  final ApiClient _apiClient;
  final bool? forceDemoMode;

  bool get _isDemoMode =>
      forceDemoMode ?? (ApiConstants.isDemoMode || FeatureFlags.useDemoFallback);

  Future<List<Map<String, dynamic>>> getStudentTextbooks({
    int? gradeLevel,
    String? educationLevel,
  }) async {
    if (_isDemoMode) {
      return [];
    }
    try {
      final query = <String, dynamic>{};
      if (gradeLevel != null) query['gradeLevel'] = gradeLevel.toString();
      if (educationLevel != null && educationLevel.isNotEmpty) {
        query['educationLevel'] = educationLevel;
      }
      final data = await _apiClient.get(
        '/student/textbooks',
        queryParams: query.isEmpty ? null : query,
      );
      if (data is List) {
        return data
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
      }
    } catch (_) {
      // Fallback safely to local textbook data when offline or endpoint unavailable.
    }
    return [];
  }

  Future<bool> updateReadingProgress(int textbookId, int currentPage) async {
    if (_isDemoMode || textbookId <= 0 || currentPage < 1) {
      return false;
    }
    try {
      await _apiClient.put(
        '/student/textbooks/$textbookId/progress',
        body: {'currentPage': currentPage},
      );
      return true;
    } catch (_) {
      // Non-blocking progress sync; reader remains responsive offline.
      return false;
    }
  }

  Future<List<Map<String, dynamic>>> getBookNotes(int textbookId) async {
    if (_isDemoMode || textbookId <= 0) {
      return [];
    }
    try {
      final data = await _apiClient.get('/student/textbooks/$textbookId/notes');
      if (data is List) {
        return data
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
      }
    } catch (_) {}
    return [];
  }

  Future<Map<String, dynamic>?> addBookNote({
    required int textbookId,
    required int pageNumber,
    String noteType = 'BOOKMARK',
    String? content,
  }) async {
    if (_isDemoMode || textbookId <= 0 || pageNumber < 1) {
      return null;
    }
    try {
      final data = await _apiClient.post(
        '/student/textbooks/$textbookId/notes',
        body: {
          'pageNumber': pageNumber,
          'noteType': noteType,
          if (content != null && content.trim().isNotEmpty) 'content': content.trim(),
        },
      );
      if (data is Map) {
        return Map<String, dynamic>.from(data);
      }
    } catch (_) {}
    return null;
  }

  Future<bool> deleteBookNote(int noteId) async {
    if (_isDemoMode || noteId <= 0) {
      return false;
    }
    try {
      await _apiClient.delete('/student/textbooks/notes/$noteId');
      return true;
    } catch (_) {
      return false;
    }
  }
}
