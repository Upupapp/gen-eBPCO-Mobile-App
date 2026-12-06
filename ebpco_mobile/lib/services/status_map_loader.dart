import 'dart:async';

import 'package:flutter/foundation.dart' show visibleForTesting;

import '../core/api/api_client.dart';
import '../domain/status_map.dart';

/// Fetches `GET /public/status-map` (public, no sign-in) into
/// [StatusMap.instance]. Started at launch; screens that depend on what the
/// server supports (the sign-up suffix, the site barangay) call [ensure]
/// again, which retries a failed fetch at most once every 30 seconds. A
/// failure of any kind — no signal, a 404 from an older server — leaves the
/// bundled copy in force and never surfaces to the citizen.
class StatusMapLoader {
  StatusMapLoader._();
  static final StatusMapLoader instance = StatusMapLoader._();

  Future<void>? _inFlight;
  DateTime? _lastFailure;

  static const _retryAfter = Duration(seconds: 30);
  static const _timeout = Duration(seconds: 10);

  /// Forgets a failed fetch, so the next [ensure] asks again (tests).
  @visibleForTesting
  void forgetFailure() {
    _lastFailure = null;
    _inFlight = null;
  }

  Future<void> ensure() {
    if (StatusMap.instance.fromServer) return Future.value();
    final failedAt = _lastFailure;
    if (failedAt != null && DateTime.now().difference(failedAt) < _retryAfter) return Future.value();
    return _inFlight ??= _load().whenComplete(() => _inFlight = null);
  }

  Future<void> _load() async {
    try {
      final body = await ApiClient.instance.get<Map<String, dynamic>>('/public/status-map', auth: false).timeout(_timeout);
      final map = StatusMap.fromJson(body, fromServer: true);
      if (map.knows(StatusFamily.applicantStatus, 'Draft')) {
        StatusMap.instance.adopt(map);
        _lastFailure = null;
        return;
      }
      _lastFailure = DateTime.now();
    } catch (_) {
      _lastFailure = DateTime.now();
    }
  }
}
