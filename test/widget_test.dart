import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hersafespace/src/screens/home_screen.dart';

void main() {
  testWidgets('HomeScreen has a title and a message', (WidgetTester tester) async {
    await tester.pumpWidget(MaterialApp(home: HomeScreen()));

    final titleFinder = find.text('Home');
    final messageFinder = find.text('Welcome to Her Safe Space!');

    expect(titleFinder, findsOneWidget);
    expect(messageFinder, findsOneWidget);
  });
}