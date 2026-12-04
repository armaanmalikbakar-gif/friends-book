import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:friends_book/main.dart';

void main() {
  testWidgets('Friends Book opens with its main navigation', (tester) async {
    await tester.pumpWidget(
      MaterialApp(home: MainShell(onToggleTheme: () {})),
    );
    expect(find.text('Friends Book'), findsOneWidget);
    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Explore'), findsOneWidget);
    expect(find.text('Friends'), findsOneWidget);
    expect(find.text('Alerts'), findsOneWidget);
    expect(find.text('Profile'), findsOneWidget);
  });

  testWidgets('User can open the create post composer', (tester) async {
    await tester.pumpWidget(
      MaterialApp(home: MainShell(onToggleTheme: () {})),
    );
    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();
    expect(find.text('Create a post'), findsOneWidget);
    expect(find.text('Share post'), findsOneWidget);
  });
}
