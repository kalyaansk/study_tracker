import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:web/web.dart' as web;

/// Browser Web APIs for dynamic tab title (`42:18 • DSA`), subtle completion chimes,
/// and client-side JSON backup export/import.
abstract final class WebPlatformService {
  static void setDocumentTitle(String title) {
    try {
      web.document.title = title;
    } catch (_) {}
  }

  /// Synthesizes a soft two-note glass bell chime via Web Audio API (no external audio files).
  static void playCompletionChime() {
    try {
      final ctor = web.window.getProperty<JSFunction?>('AudioContext'.toJS) ??
          web.window.getProperty<JSFunction?>('webkitAudioContext'.toJS);
      if (ctor == null) return;
      final ctx = ctor.callAsConstructor<JSObject>();
      final now = (ctx.getProperty<JSNumber>('currentTime'.toJS)).toDartDouble;
      final destination = ctx.getProperty<JSObject>('destination'.toJS);

      void playNote(double freq, double startOffset, double duration) {
        final osc = ctx.callMethod<JSObject>('createOscillator'.toJS);
        final gain = ctx.callMethod<JSObject>('createGain'.toJS);
        osc.setProperty('type'.toJS, 'sine'.toJS);
        final freqParam = osc.getProperty<JSObject>('frequency'.toJS);
        freqParam.callMethod(
          'setValueAtTime'.toJS,
          freq.toJS,
          (now + startOffset).toJS,
        );

        final gainParam = gain.getProperty<JSObject>('gain'.toJS);
        gainParam.callMethod(
          'setValueAtTime'.toJS,
          0.001.toJS,
          (now + startOffset).toJS,
        );
        gainParam.callMethod(
          'exponentialRampToValueAtTime'.toJS,
          0.14.toJS,
          (now + startOffset + 0.04).toJS,
        );
        gainParam.callMethod(
          'exponentialRampToValueAtTime'.toJS,
          0.0001.toJS,
          (now + startOffset + duration).toJS,
        );

        osc.callMethod('connect'.toJS, gain);
        gain.callMethod('connect'.toJS, destination);
        osc.callMethod('start'.toJS, (now + startOffset).toJS);
        osc.callMethod('stop'.toJS, (now + startOffset + duration).toJS);
      }

      // Gentle C5 -> G5 glass chime
      playNote(523.25, 0.0, 0.55);
      playNote(783.99, 0.16, 0.75);
    } catch (_) {
      // Ignore if browser autoplay policy blocks audio before user gesture.
    }
  }

  static void downloadJsonFile(String filename, String jsonContent) {
    try {
      final bytes = utf8.encode(jsonContent);
      final encoded = base64Encode(bytes);
      final anchor = web.document.createElement('a') as web.HTMLAnchorElement;
      anchor.href = 'data:application/json;charset=utf-8;base64,$encoded';
      anchor.download = filename;
      anchor.style.display = 'none';
      web.document.body?.appendChild(anchor);
      anchor.click();
      anchor.remove();
    } catch (_) {}
  }

  /// Opens the native browser file picker for a `.json` backup and returns its text content.
  static Future<String?> pickJsonFileText() {
    final completer = Completer<String?>();
    try {
      final input = web.document.createElement('input') as web.HTMLInputElement;
      input.type = 'file';
      input.accept = '.json,application/json';
      input.style.display = 'none';
      web.document.body?.appendChild(input);

      void finish(String? value) {
        input.remove();
        if (!completer.isCompleted) {
          completer.complete(value);
        }
      }

      input.onchange = (web.Event event) {
        final files = input.files;
        if (files == null || files.length == 0) {
          finish(null);
          return;
        }
        final file = files.item(0);
        if (file == null) {
          finish(null);
          return;
        }
        final reader = web.FileReader();
        reader.onload = (web.Event e) {
          final result = reader.result;
          if (result != null && result.isA<JSString>()) {
            finish((result as JSString).toDart);
          } else {
            finish(null);
          }
        }.toJS;
        reader.onerror = (web.Event e) {
          finish(null);
        }.toJS;
        reader.readAsText(file);
      }.toJS;

      input.oncancel = (web.Event event) {
        finish(null);
      }.toJS;

      input.click();
    } catch (_) {
      if (!completer.isCompleted) {
        completer.complete(null);
      }
    }
    return completer.future;
  }
}
