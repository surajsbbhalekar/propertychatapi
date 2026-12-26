import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spot365/screens/qa_login_panel.dart';
import 'package:spot365/services/api_urls.dart';

void main() {
  test('QA login requires explicit opt-in and the exact local debug API', () {
    expect(ApiUrls.qaLoginEnabled,
      const bool.fromEnvironment('SPOT365_QA_LOGIN') &&
          ApiUrls.isLocalDebugHttp(Uri.parse(ApiUrls.baseUrl)));
  });

  testWidgets('QA selector sends only the selected account and entered password',
      (tester) async {
    final calls = <List<String>>[];
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: QaLoginPanel(onLogin: (mobile, password) async {
        calls.add([mobile, password]);
        return false;
      })),
    ));
    await tester.tap(find.text('Sign in to test'));
    expect(calls, isEmpty);

    await tester.enterText(find.byType(TextField), 'disposable-local-password');
    await tester.tap(find.text('Sign in to test'));
    await tester.pumpAndSettle();
    expect(calls.single, ['0000000001', 'disposable-local-password']);
    expect(find.text('QA sign-in failed. Check the generated password and API connection.'), findsOneWidget);

    await tester.tap(find.text('QA User 2'));
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(find.byType(TextField)).controller?.text, isEmpty);
    await tester.enterText(find.byType(TextField), 'another-test-password');
    await tester.tap(find.text('Sign in to test'));
    await tester.pumpAndSettle();
    expect(calls.last, ['0000000002', 'another-test-password']);
  });
}
