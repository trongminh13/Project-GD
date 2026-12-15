import 'package:ashadeep/core/config/feature_flags.dart';
import 'package:ashadeep/core/network/api_client.dart';
import 'package:ashadeep/utils/constants.dart';
import 'package:flutter/foundation.dart';

class SupportLeadService {
  static final SupportLeadService _instance = SupportLeadService._internal();
  factory SupportLeadService() => _instance;
  SupportLeadService._internal()
      : _apiClient = ApiClient.instance,
        _forceDemoMode = null;

  @visibleForTesting
  SupportLeadService.forTesting({ApiClient? apiClient, bool? forceDemoMode})
      : _apiClient = apiClient ?? ApiClient.instance,
        _forceDemoMode = forceDemoMode;

  final ApiClient _apiClient;
  final bool? _forceDemoMode;

  bool get _isDemoMode =>
      _forceDemoMode ?? (ApiConstants.isDemoMode || FeatureFlags.useDemoFallback);

  Future<List<Map<String, dynamic>>> getActivePlans() async {
    if (_isDemoMode) {
      return [];
    }
    try {
      final data = await _apiClient.get('/public/plans');
      if (data is List) {
        return data
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
      }
    } catch (_) {}
    return [];
  }

  Future<bool> submitConsultation({
    required String fullName,
    required String phone,
    String? email,
    String? educationLevel,
    String? note,
    String? planCode,
    String source = 'PORTAL_DOCK',
  }) async {
    if (_isDemoMode) {
      return true;
    }
    try {
      await _apiClient.post(
        '/public/consultations',
        body: {
          'fullName': fullName.trim(),
          'phone': phone.trim(),
          if (email != null && email.trim().isNotEmpty) 'email': email.trim(),
          if (educationLevel != null && educationLevel.trim().isNotEmpty)
            'educationLevel': educationLevel.trim(),
          if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
          if (planCode != null && planCode.trim().isNotEmpty) 'planCode': planCode.trim(),
          'source': source,
        },
      );
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> subscribeNewsletter({
    required String email,
    String source = 'LANDING_FOOTER',
  }) async {
    if (_isDemoMode) {
      return true;
    }
    try {
      await _apiClient.post(
        '/public/newsletter',
        body: {
          'email': email.trim(),
          'source': source,
        },
      );
      return true;
    } catch (_) {
      return false;
    }
  }
}
