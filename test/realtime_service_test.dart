import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:spot365/services/realtime_service.dart';

void main() {
  testWidgets('stopping polling while refresh is in flight does not restart it', (tester) async {
    final service = RealtimeService();
    final gate = Completer<void>();
    var calls = 0;
    service.startPolling(() {
      calls++;
      return gate.future;
    });
    await tester.pump(const Duration(seconds: 3));
    expect(calls, 1);
    service.stop();
    gate.complete();
    await tester.pump();
    await tester.pump(const Duration(seconds: 25));
    expect(calls, 1);
    service.dispose();
  });
}
