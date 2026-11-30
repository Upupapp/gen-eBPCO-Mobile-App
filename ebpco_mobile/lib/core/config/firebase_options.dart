import 'package:firebase_core/firebase_core.dart';

/// The Firebase client configuration for push on Android, given at build time
/// from THIS deployment's own Firebase project:
///
///   --dart-define=EBPCO_FIREBASE_API_KEY=...
///   --dart-define=EBPCO_FIREBASE_APP_ID=1:...:android:...
///   --dart-define=EBPCO_FIREBASE_SENDER_ID=...
///   --dart-define=EBPCO_FIREBASE_PROJECT_ID=...
///   --dart-define=EBPCO_FIREBASE_STORAGE_BUCKET=...   (optional)
///
/// The values come from that project's google-services.json, for an Android
/// app registered as `ph.com.lguids.ebpco` (build.gradle.kts). They identify
/// the app to Firebase; they are not secrets (the server's service-account
/// key is, and it never ships here).
///
/// Unset, [android] is null and the app skips push, as it already does on
/// iOS. Until 2026-12-01 this file carried the single-LGU eBPCO Castilla's
/// `castilla-ebpco` project, so the generic app registered its handsets in
/// Castilla's Firebase.
///
/// iOS is not configured: push on iPhone also needs an APNs key from an Apple
/// Developer account, so the app skips Firebase on iOS until that exists.
class EbpcoFirebaseOptions {
  EbpcoFirebaseOptions._();

  static const _apiKey = String.fromEnvironment('EBPCO_FIREBASE_API_KEY');
  static const _appId = String.fromEnvironment('EBPCO_FIREBASE_APP_ID');
  static const _senderId = String.fromEnvironment('EBPCO_FIREBASE_SENDER_ID');
  static const _projectId = String.fromEnvironment('EBPCO_FIREBASE_PROJECT_ID');
  static const _storageBucket = String.fromEnvironment('EBPCO_FIREBASE_STORAGE_BUCKET');

  /// Null unless all four required values were given at build time.
  static FirebaseOptions? get android {
    if (_apiKey.isEmpty || _appId.isEmpty || _senderId.isEmpty || _projectId.isEmpty) return null;
    return const FirebaseOptions(
      apiKey: _apiKey,
      appId: _appId,
      messagingSenderId: _senderId,
      projectId: _projectId,
      storageBucket: _storageBucket == '' ? null : _storageBucket,
    );
  }
}
