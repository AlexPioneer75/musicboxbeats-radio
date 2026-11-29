import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:media_kit/media_kit.dart';

import '../models.dart';

/// Плеер радио. Для живого эфира «пауза» = стоп,
/// а повторное включение заново подключается к эфиру (без отставания).
class PlayerService extends ChangeNotifier {
  final Player _player = Player();
  final List<StreamSubscription<dynamic>> _subs = [];

  Station? current;
  bool playing = false;
  bool buffering = false;
  bool hasError = false;
  double volume = 80; // 0..100
  bool _usingBackup = false;

  PlayerService() {
    _subs.add(_player.stream.playing.listen((v) {
      playing = v;
      if (v) hasError = false;
      notifyListeners();
    }));
    _subs.add(_player.stream.buffering.listen((v) {
      buffering = v;
      notifyListeners();
    }));
    _subs.add(_player.stream.error.listen((_) => _onError()));
    _player.setVolume(volume);
  }

  bool isCurrent(Station s) => current?.id == s.id;
  bool isPlayingStation(Station s) => isCurrent(s) && playing;

  Future<void> play(Station s) async {
    current = s;
    hasError = false;
    _usingBackup = false;
    notifyListeners();
    await _player.open(Media(s.stream));
  }

  /// Основная ссылка не сработала — пробуем запасную, иначе показываем ошибку.
  Future<void> _onError() async {
    final s = current;
    if (s == null) return;
    if (!_usingBackup && s.backup != null) {
      _usingBackup = true;
      await _player.open(Media(s.backup!));
      return;
    }
    hasError = true;
    playing = false;
    notifyListeners();
  }

  Future<void> stop() async {
    await _player.stop();
    playing = false;
    notifyListeners();
  }

  /// Кнопка play/stop для текущей станции.
  Future<void> toggle() async {
    final s = current;
    if (s == null) return;
    if (playing || buffering) {
      await stop();
    } else {
      await play(s);
    }
  }

  /// Нажатие на станцию: если она уже играет — остановить, иначе включить.
  Future<void> tapStation(Station s) async {
    if (isCurrent(s) && (playing || buffering)) {
      await stop();
    } else {
      await play(s);
    }
  }

  Future<void> setVolume(double v) async {
    volume = v;
    notifyListeners();
    await _player.setVolume(v);
  }

  @override
  void dispose() {
    for (final s in _subs) {
      s.cancel();
    }
    _player.dispose();
    super.dispose();
  }
}
