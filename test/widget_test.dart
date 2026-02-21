// Basic Flutter widget test for SAYN app

import 'package:flutter_test/flutter_test.dart';

import 'package:saync/main.dart';

void main() {
  testWidgets('App builds successfully', (WidgetTester tester) async {
    // Build our app and trigger a frame.
    await tester.pumpWidget(const SayncApp());

    // Verify that the login screen is shown
    expect(find.text('SAYN'), findsOneWidget);
  });
}
