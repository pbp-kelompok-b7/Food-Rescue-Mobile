// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:food_rescue_mobile/screens/home_page.dart';

void main() {
  testWidgets('home page builds under the app MaterialApp', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: HomePage()));

    expect(find.text('Food Rescue'), findsOneWidget);
  });
}
