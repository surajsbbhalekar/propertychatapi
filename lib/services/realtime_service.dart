import 'dart:async';

class RealtimeService {
  Timer? _fallback;
  int _failures = 0;

  void startPolling(Future<void> Function() refresh) {
    stop();

    void schedule() {
      final index = _failures.clamp(0, 3).toInt();
      final seconds = [3, 5, 10, 20][index];
      _fallback = Timer(Duration(seconds: seconds), () async {
        try {
          await refresh();
          _failures = 0;
        } catch (_) {
          _failures++;
        }
        schedule();
      });
    }

    schedule();
  }

  void stop() {
    _fallback?.cancel();
    _fallback = null;
    _failures = 0;
  }

  void dispose() => stop();
}
