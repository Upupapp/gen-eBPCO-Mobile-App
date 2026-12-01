import 'package:firebase_core/firebase_core.dart';

/// The Firebase client configuration for push on Android. The defaults are
/// the generic eBPCO's own Firebase project, `gen-ebpco` ("Generic eBPCO"),
/// Android app `ph.com.lguids.ebpco` (build.gradle.kts), from that app's
/// google-services.json. Its server side is the generic API's
/// FCM_SERVICE_ACCOUNT_JSON_BASE64 (a key for that project's
/// firebase-adminsdk service account, in /opt/gen-ebpco/server.env).
///
/// A build for another Firebase project overrides them:
///
///   --dart-define=EBPCO_FIREBASE_API_KEY=...
///   --dart-define=EBPCO_FIREBASE_APP_ID=1:...:android:...
///   --dart-define=EBPCO_FIREBASE_SENDER_ID=...
///   --dart-define=EBPCO_FIREBASE_PROJECT_ID=...
///   --dart-define=EBPCO_FIREBASE_STORAGE_BUCKET=...   (optional)
///
/// These identify the app to Firebase; they are not secrets (the server's
/// service-account key is, and it never ships here). Any required value set
/// to empty makes [android] null and the app skips push, as it does on iOS.
///
/// Never the single-LGU eBPCO Castilla's `castilla-ebpco` project: until
/// 2026-12-01 this file carried it, so the generic app registered its
/// handsets in Castilla's Firebase.
///
/// iOS is not configured: push on iPhone also needs an APNs key from an Apple
/// Developer account, so the app skips Firebase on iOS until that exists.
class EbpcoFirebaseOptions {
  EbpcoFirebaseOptions._();

  static const _apiKey = String.fromEnvironment('EBPCO_FIREBASE_API_KEY', defaultValue: 'AIzaSyCBUM_7wAcWdQrdxnrZbSHYmxyJWgwchCU');
  static const _appId = String.fromEnvironment('EBPCO_FIREBASE_APP_ID', defaultValue: '1:12923630327:android:986125dac79284f43a19f2');
  static const _senderId = String.fromEnvironment('EBPCO_FIREBASE_SENDER_ID', defaultValue: '12923630327');
  static const _projectId = String.fromEnvironment('EBPCO_FIREBASE_PROJECT_ID', defaultValue: 'gen-ebpco');
  static const _storageBucket = String.fromEnvironment('EBPCO_FIREBASE_STORAGE_BUCKET', defaultValue: 'gen-ebpco.firebasestorage.app');

  /// Null if any of the four required values is empty.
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
