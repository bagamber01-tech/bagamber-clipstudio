import 'dart:io';

import 'package:flutter/services.dart';

/// Updates Android ForegroundService notification during bulk downloads/renders.
class BackgroundNotifier {
  BackgroundNotifier({MethodChannel? channel})
      : _channel = channel ??
            const MethodChannel('com.bagamber.clipstudio/engine');

  final MethodChannel _channel;

  Future<void> update({
    required int activeCount,
    required String title,
    required String text,
    int percent = -1,
  }) async {
    if (!Platform.isAndroid) return;
    try {
      await _channel.invokeMethod<bool>(
        'updateForegroundService',
        <String, Object?>{
          'active': activeCount,
          'title': title,
          'text': text,
          'pct': percent,
        },
      );
    } catch (_) {
      // Never fail downloads if notifications are revoked by user.
    }
  }
}
