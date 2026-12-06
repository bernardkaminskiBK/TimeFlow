import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Controls whether the operating system may turn the display off.
class ScreenAwakeController {
  ScreenAwakeController({MethodChannel? channel})
    : _channel = channel ?? const MethodChannel('timeflow/screen_awake');

  final MethodChannel _channel;
  bool? _enabled;

  Future<void> setEnabled(bool enabled) async {
    if (_enabled == enabled) return;
    _enabled = enabled;

    try {
      await _channel.invokeMethod<void>('setEnabled', enabled);
    } on MissingPluginException {
      // Keeping the screen awake is an enhancement. Unsupported platforms
      // should continue to run normally.
    } on PlatformException catch (error) {
      debugPrint('Could not update screen-awake state: $error');
    }
  }
}
