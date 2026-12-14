import 'package:flutter/foundation.dart';

enum IdlePermissionStatus {
  granted,
  prompt,
  denied,
  unsupported,
  error,
}

/// Non-web stub (VM tests & future Android builds) for screen-lock & sleep presence detection.
class SystemPresenceService {
  static bool get isIdleDetectorSupported => false;

  static Future<IdlePermissionStatus> queryIdleDetectionPermission() async {
    return IdlePermissionStatus.unsupported;
  }

  static Future<IdlePermissionStatus> requestIdleDetectionPermission() async {
    return IdlePermissionStatus.unsupported;
  }

  Future<IdlePermissionStatus> start({
    required VoidCallback onLockDetected,
  }) async {
    return IdlePermissionStatus.unsupported;
  }

  void dispose() {}
}
