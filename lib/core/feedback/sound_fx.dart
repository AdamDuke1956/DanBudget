import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

enum Sfx {
  tap('assets/sounds/tap.wav', 0.55),
  select('assets/sounds/select.wav', 0.50),
  success('assets/sounds/success.wav', 0.65),
  delete('assets/sounds/delete.wav', 0.60),
  error('assets/sounds/error.wav', 0.60),
  sheet('assets/sounds/sheet.wav', 0.45);

  const Sfx(this.assetPath, this.volume);

  final String assetPath;
  final double volume;

  void _triggerHaptic() {
    switch (this) {
      case Sfx.tap:
      case Sfx.select:
        HapticFeedback.selectionClick();
      case Sfx.success:
      case Sfx.delete:
        HapticFeedback.mediumImpact();
      case Sfx.error:
        HapticFeedback.heavyImpact();
      case Sfx.sheet:
        HapticFeedback.lightImpact();
    }
  }
}

abstract final class SoundFx {
  static const _channel = MethodChannel('com.danialduke.danbudget/sfx');
  static const _throttleMs = 45;

  static bool soundOn = true;
  static bool hapticsOn = true;

  static final Map<Sfx, DateTime> _lastPlayed = {};

  static void init() {
    try {
      _channel
          .invokeMethod<void>('load', {
            'assets': Sfx.values.map((s) => s.assetPath).toList(),
          })
          .catchError((_) {});
    } catch (_) {
      // Ignored on platforms/tests without native sfx channel.
    }
  }

  static void play(Sfx sfx) {
    final now = DateTime.now();
    final prev = _lastPlayed[sfx];
    if (prev != null && now.difference(prev).inMilliseconds < _throttleMs) {
      return;
    }
    _lastPlayed[sfx] = now;

    if (hapticsOn) {
      try {
        sfx._triggerHaptic();
      } catch (_) {}
    }
    if (soundOn) {
      try {
        _channel
            .invokeMethod<void>('play', {
              'asset': sfx.assetPath,
              'volume': sfx.volume,
            })
            .catchError((_) {});
      } catch (_) {
        // Ignored on platforms/tests without native sfx channel.
      }
    }
  }
}

class FeedbackSettings {
  final bool soundOn;
  final bool hapticsOn;

  const FeedbackSettings({this.soundOn = true, this.hapticsOn = true});

  FeedbackSettings copyWith({bool? soundOn, bool? hapticsOn}) {
    return FeedbackSettings(
      soundOn: soundOn ?? this.soundOn,
      hapticsOn: hapticsOn ?? this.hapticsOn,
    );
  }
}

final feedbackSettingsProvider =
    NotifierProvider<FeedbackSettingsNotifier, FeedbackSettings>(() {
      return FeedbackSettingsNotifier();
    });

class FeedbackSettingsNotifier extends Notifier<FeedbackSettings> {
  static const _soundKey = 'danbudget_sound_fx';
  static const _hapticsKey = 'danbudget_haptics';
  final _storage = const FlutterSecureStorage();

  @override
  FeedbackSettings build() {
    _loadPersisted();
    return FeedbackSettings(
      soundOn: SoundFx.soundOn,
      hapticsOn: SoundFx.hapticsOn,
    );
  }

  Future<void> _loadPersisted() async {
    try {
      final soundVal = await _storage.read(key: _soundKey);
      final hapticsVal = await _storage.read(key: _hapticsKey);
      final soundOn = soundVal != 'off';
      final hapticsOn = hapticsVal != 'off';
      SoundFx.soundOn = soundOn;
      SoundFx.hapticsOn = hapticsOn;
      state = FeedbackSettings(soundOn: soundOn, hapticsOn: hapticsOn);
    } catch (_) {
      // Keep default values when storage is unavailable.
    }
  }

  Future<void> setSoundOn(bool enabled) async {
    SoundFx.soundOn = enabled;
    state = state.copyWith(soundOn: enabled);
    try {
      await _storage.write(key: _soundKey, value: enabled ? 'on' : 'off');
    } catch (_) {}
    if (enabled) SoundFx.play(Sfx.select);
  }

  Future<void> setHapticsOn(bool enabled) async {
    SoundFx.hapticsOn = enabled;
    state = state.copyWith(hapticsOn: enabled);
    try {
      await _storage.write(key: _hapticsKey, value: enabled ? 'on' : 'off');
    } catch (_) {}
    if (enabled) SoundFx.play(Sfx.select);
  }
}
