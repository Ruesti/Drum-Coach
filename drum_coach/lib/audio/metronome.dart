import 'dart:async';
import 'package:just_audio/just_audio.dart';

enum Subdivision { quarter, eighth, sixteenth }

class Metronome {
  final _click = AudioPlayer();
  final _accent = AudioPlayer();
  Timer? _timer;

  int bpm = 80;
  int beatsPerBar = 4;
  Subdivision subdivision = Subdivision.sixteenth;

  int _tick = 0;

  Future<void> init() async {
    await _click.setAsset('assets/audio/click.wav');
    await _accent.setAsset('assets/audio/accent.wav');
  }

  int _ticksPerBeat() {
    switch (subdivision) {
      case Subdivision.quarter: return 1;
      case Subdivision.eighth: return 2;
      case Subdivision.sixteenth: return 4;
    }
  }

  Duration _interval() {
    final msPerBeat = 60000 / bpm;
    final ticksPerBeat = _ticksPerBeat();
    return Duration(milliseconds: (msPerBeat / ticksPerBeat).round());
  }

  void start() {
    stop();
    _tick = 0;
    _timer = Timer.periodic(_interval(), (_) async {
      final ticksPerBeat = _ticksPerBeat();
      final beatIndex = (_tick ~/ ticksPerBeat) % beatsPerBar;
      final isDownbeat = (beatIndex == 0) && ((_tick % ticksPerBeat) == 0);

      if (isDownbeat) {
        _accent.seek(Duration.zero);
        _accent.play();
      } else {
        _click.seek(Duration.zero);
        _click.play();
      }

      _tick++;
    });
  }

  void stop() {
    _timer?.cancel();
    _timer = null;
  }

  void dispose() {
    stop();
    _click.dispose();
    _accent.dispose();
  }
}
