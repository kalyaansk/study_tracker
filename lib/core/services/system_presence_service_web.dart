import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:flutter/foundation.dart';
import 'package:web/web.dart' as web;

enum IdlePermissionStatus {
  granted,
  prompt,
  denied,
  unsupported,
  error,
}

/// Web interop service for detecting OS screen lock (`IdleDetector.screenState == 'locked'`)
/// and laptop sleep / tab freeze (`document` `freeze` event) without ever pausing on
/// `document.visibilitychange` (so studying in background windows stays uninterrupted).
class SystemPresenceService {
  web.AbortController? _abortController;
  JSFunction? _freezeListener;
  bool _isActive = false;

  static bool get isIdleDetectorSupported {
    try {
      return web.window.has('IdleDetector');
    } catch (_) {
      return false;
    }
  }

  /// Queries `navigator.permissions.query({ name: 'idle-detection' })` without
  /// requiring a user gesture or throwing `NotAllowedError`.
  static Future<IdlePermissionStatus> queryIdleDetectionPermission() async {
    if (!isIdleDetectorSupported) {
      return IdlePermissionStatus.unsupported;
    }
    try {
      final permissions =
          web.window.navigator.getProperty<JSObject?>('permissions'.toJS);
      if (permissions == null) return IdlePermissionStatus.prompt;

      final descriptor = JSObject();
      descriptor.setProperty('name'.toJS, 'idle-detection'.toJS);

      final promise = permissions.callMethod<JSPromise<JSObject>>(
        'query'.toJS,
        descriptor,
      );
      final statusObj = await promise.toDart;
      final state =
          statusObj.getProperty<JSString?>('state'.toJS)?.toDart;
      return switch (state) {
        'granted' => IdlePermissionStatus.granted,
        'denied' => IdlePermissionStatus.denied,
        'prompt' => IdlePermissionStatus.prompt,
        _ => IdlePermissionStatus.prompt,
      };
    } catch (e) {
      _warn('navigator.permissions.query(idle-detection) failed: $e');
      return IdlePermissionStatus.prompt;
    }
  }

  /// Calls `IdleDetector.requestPermission()` synchronously when called from a
  /// user tap handler (ONLY call when permission state is `'prompt'`, never when
  /// already `'granted'`). Re-queries `navigator.permissions` on error so an
  /// already-granted permission is never misreported as denied.
  static Future<IdlePermissionStatus> requestIdleDetectionPermission() async {
    if (!isIdleDetectorSupported) {
      return IdlePermissionStatus.unsupported;
    }
    try {
      final ctor = web.window.getProperty<JSObject?>('IdleDetector'.toJS);
      if (ctor == null) return IdlePermissionStatus.unsupported;
      final promise = ctor.callMethod<JSPromise<JSString>>(
        'requestPermission'.toJS,
      );
      final result = (await promise.toDart).toDart;
      return result == 'granted'
          ? IdlePermissionStatus.granted
          : IdlePermissionStatus.denied;
    } catch (e) {
      _warn('IdleDetector.requestPermission() error: $e');
      // Re-query real permission state so NotAllowedError never masks 'granted'.
      final queried = await queryIdleDetectionPermission();
      if (queried == IdlePermissionStatus.granted) {
        return IdlePermissionStatus.granted;
      }
      if (queried == IdlePermissionStatus.denied) {
        return IdlePermissionStatus.denied;
      }
      return IdlePermissionStatus.prompt;
    }
  }

  /// Starts monitoring OS screen lock (via IdleDetector, `screenState == 'locked'` ONLY)
  /// and browser `freeze` events (lid close / OS sleep). Uses `AbortController` for cleanup.
  Future<IdlePermissionStatus> start({
    required VoidCallback onLockDetected,
  }) async {
    dispose();
    _isActive = true;

    final abortController = web.AbortController();
    _abortController = abortController;

    // 1. Always attach Page Lifecycle `freeze` listener (immediate lid-close / sleep signal).
    // Intentionally never listens to `visibilitychange`.
    final freezeHandler = ((web.Event _) {
      if (_isActive) {
        onLockDetected();
      }
    }).toJS;
    _freezeListener = freezeHandler;
    try {
      web.document.addEventListener('freeze', freezeHandler);
    } catch (e) {
      _warn('Failed to attach document freeze listener: $e');
    }

    // 2. Query real permission state FIRST — never call requestPermission() here.
    final permState = await queryIdleDetectionPermission();
    if (!_isActive) return permState;

    if (permState != IdlePermissionStatus.granted) {
      return permState;
    }

    // 3. Permission is granted -> start IdleDetector immediately, triggering ONLY on screen lock.
    try {
      final ctor = web.window.getProperty<JSFunction?>('IdleDetector'.toJS);
      if (ctor == null) return IdlePermissionStatus.unsupported;

      final detector = ctor.callAsConstructor<JSObject>();
      final changeHandler = ((web.Event _) {
        if (!_isActive) return;
        try {
          final screenState =
              detector.getProperty<JSString?>('screenState'.toJS)?.toDart;
          // Trigger ONLY when OS screen is locked; ignore userState == 'idle'
          // so reading a textbook or watching a lecture never pauses the timer.
          if (screenState == 'locked') {
            onLockDetected();
          }
        } catch (e) {
          _warn('IdleDetector onchange read error: $e');
        }
      }).toJS;

      detector.callMethod('addEventListener'.toJS, 'change'.toJS, changeHandler);

      final options = JSObject();
      options.setProperty('threshold'.toJS, 60000.toJS);
      options.setProperty('signal'.toJS, abortController.signal);

      final startPromise = detector.callMethod<JSPromise<JSAny?>>(
        'start'.toJS,
        options,
      );
      await startPromise.toDart;
      return IdlePermissionStatus.granted;
    } catch (e) {
      _warn('IdleDetector.start() failed: $e');
      return IdlePermissionStatus.error;
    }
  }

  void dispose() {
    _isActive = false;
    try {
      _abortController?.abort();
    } catch (_) {}
    _abortController = null;

    if (_freezeListener != null) {
      try {
        web.document.removeEventListener('freeze', _freezeListener);
      } catch (_) {}
      _freezeListener = null;
    }
  }

  static void _warn(String message) {
    try {
      web.console.warn('[StudyTracker] $message'.toJS);
    } catch (_) {}
  }
}
