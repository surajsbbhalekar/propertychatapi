import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spot365/screens/property_list_screen.dart';

void main() {
  testWidgets('approved group opens with a single authorized timeline request', (tester) async {
    var calls = 0;
    await tester.pumpWidget(MaterialApp(home: PropertyListScreen(
      group: {'id': 7, 'name': 'Test group', 'members_count': 2},
      token: 'test',
      timelineLoader: (groupId, token, cursor) async {
        calls++;
        expect(groupId, 7);
        expect(token, 'test');
        expect(cursor, isNull);
        return {
          'viewer': {'id': 12, 'is_owner': true, 'membership_status': 'approved'},
          'data': [{
            'type': 'property', 'id': 1, 'created_at': '2026-12-27T00:00:00Z',
            'data': {'id': 1, 'title': 'Fast listing', 'user_id': 12, 'price': '100000', 'property_images': []},
          }],
          'next_cursor': null,
        };
      },
    )));
    await tester.pumpAndSettle();
    expect(calls, 1);
    expect(find.text('Your public group'), findsOneWidget);
    expect(find.text('Fast listing'), findsOneWidget);
    expect(find.text('Add property'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
