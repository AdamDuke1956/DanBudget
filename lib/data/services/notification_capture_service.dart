import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../domain/engine/notification_transaction_parser.dart';

class NotificationCaptureService {
  static const _channel = MethodChannel(
    'com.danialduke.danbudget/notification_capture',
  );

  bool get isSupportedPlatform =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  Future<T?> _invoke<T>(String method, [Map<String, Object>? args]) async {
    if (!isSupportedPlatform) return null;
    try {
      return await _channel.invokeMethod<T>(method, args);
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  Future<bool> isPermissionGranted() async =>
      await _invoke<bool>('isListenerPermissionGranted') ?? false;

  Future<bool> isListenerConnected() async =>
      await _invoke<bool>('isListenerConnected') ?? false;

  void setChangeHandler(VoidCallback? onChange) {
    if (!isSupportedPlatform) return;
    _channel.setMethodCallHandler(
      onChange == null
          ? null
          : (call) async {
            if (call.method == 'captureChanged') onChange();
          },
    );
  }

  Future<bool> openListenerSettings() async =>
      await _invoke<bool>('openListenerSettings') ?? false;

  Future<bool> isBatteryOptimizationIgnored() async =>
      await _invoke<bool>('isBatteryOptimizationIgnored') ?? false;

  Future<bool> openBatteryOptimizationSettings() async =>
      await _invoke<bool>('openBatteryOptimizationSettings') ?? false;

  Future<bool> isCaptureEnabled() async =>
      await _invoke<bool>('isCaptureEnabled') ?? false;

  Future<void> setCaptureEnabled(bool enabled) async {
    await _invoke<bool>('setCaptureEnabled', {'enabled': enabled});
  }

  Future<int> getCapturedCount() async =>
      await _invoke<int>('getCapturedCount') ?? 0;

  Future<List<RawCapturedNotification>> drainCapturedNotifications() async {
    final rows = await _invoke<List<Object?>>('drainCapturedNotifications');
    return [
      for (final row in rows ?? const <Object?>[])
        if (row case {
          'id': String id,
          'packageName': String package,
          'title': String title,
          'text': String text,
          'timestampMs': int timestamp,
        })
          RawCapturedNotification(
            id: id,
            packageName: package,
            title: title,
            text: text,
            timestamp: DateTime.fromMillisecondsSinceEpoch(timestamp),
          ),
    ];
  }

  Future<void> acknowledgeCapturedNotifications() async {
    await _invoke<bool>('acknowledgeCapturedNotifications');
  }

  Future<void> injectSampleNotification({
    required String packageName,
    required String title,
    required String text,
    DateTime? timestamp,
  }) async {
    await _invoke<bool>('injectSampleNotification', {
      'packageName': packageName,
      'title': title,
      'text': text,
      'timestampMs': (timestamp ?? DateTime.now()).millisecondsSinceEpoch,
    });
  }
}
