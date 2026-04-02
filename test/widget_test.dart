import 'package:flutter_test/flutter_test.dart';

import 'package:callmessage/main.dart';

void main() {
  testWidgets('Logs screen renders expected actions', (WidgetTester tester) async {
    await tester.pumpWidget(const MyApp());

    expect(find.text('Call & Message Logs'), findsOneWidget);
    expect(find.text('Request Permissions'), findsOneWidget);
    expect(find.text('Load Call Logs'), findsOneWidget);
    expect(find.text('Load SMS'), findsOneWidget);
  });
}
