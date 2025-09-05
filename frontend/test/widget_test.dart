// This is a basic Flutter widget test for the Request Workflow app.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:frontend/main.dart';

void main() {
  testWidgets('App loads correctly', (WidgetTester tester) async {
    // Build our app and trigger a frame.
    await tester.pumpWidget(const MyApp());

    // Verify that our app starts with a loading screen or login screen
    expect(find.byType(CircularProgressIndicator), findsWidgets);
  });
}
