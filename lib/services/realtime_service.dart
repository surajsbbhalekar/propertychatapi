import 'dart:async';

class RealtimeService {
  Timer? _fallback;
  int _failures = 0, _generation = 0;
  bool _running = false;
  DateTime? _last;
  Future<void> Function()? _refresh;
  int Function()? _delay;

  void startPolling(Future<void> Function() refresh, {int Function()? delay}) {
    stop();
    _refresh = refresh;
    _delay = delay;
    _schedule(3);
  }

  void _schedule(int seconds) {
    _fallback?.cancel();
    final generation = _generation;
    _fallback = Timer(Duration(seconds: seconds), () async {
      if (generation != _generation || _refresh == null || _running) return;
      _running = true;
      _last = DateTime.now();
      try {
        await _refresh!();
        if (generation == _generation) _failures = 0;
      } catch (_) {
        if (generation == _generation) _failures++;
      } finally {
        if (generation == _generation) {
          _running = false;
          final backoff = [3, 10, 20, 40, 60][_failures.clamp(0, 4).toInt()];
          _schedule(_failures == 0 ? (_delay?.call() ?? 5) : backoff);
        }
      }
    });
  }

  void wake() {
    if (_refresh == null || _running) return;
    final elapsed = _last == null ? 3 : DateTime.now().difference(_last!).inSeconds;
    _schedule((3 - elapsed).clamp(0, 3).toInt());
  }

  void stop() {
    _generation++;
    _fallback?.cancel();
    _fallback = null;
    _refresh = null;
    _running = false;
    _failures = 0;
  }

  void dispose() => stop();
}
