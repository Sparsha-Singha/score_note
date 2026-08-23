import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:score_note/controllers/game_controller.dart';
import 'package:score_note/screens/score_screen.dart';

void main() {
  testWidgets('Typing score entry opens dialogue, validates input, and advances players', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1024, 1280);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final players = ['Raju', 'Rimu', 'Sajib', 'Karim'];

    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => GameController(),
        child: MaterialApp(
          home: ScoreScreen(players: players),
        ),
      ),
    );

    // 1. Verify Typing button exists near Start button
    final typingButton = find.widgetWithText(FilledButton, 'Typing');
    expect(typingButton, findsWidgets);

    // 2. Click Typing button to start typing round
    await tester.tap(typingButton.first);
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pumpAndSettle();

    // 3. Dialogue box opens with prompt for 1st player (Raju)
    expect(find.text('The score of Raju'), findsOneWidget);

    // 4. Try submitting empty input via Typing button
    await tester.tap(typingButton.first);
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pumpAndSettle();

    // Error shown, dialogue remains open
    expect(find.text('Please enter a score'), findsOneWidget);
    expect(find.text('The score of Raju'), findsOneWidget);

    // 5. Enter valid score 5 for Raju
    final scoreField = find.byType(TextField).first;
    await tester.enterText(scoreField, '5');
    await tester.tap(typingButton.first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pumpAndSettle();

    // 6. Dialogue updates to 2nd player (Rimu)
    expect(find.text('The score of Rimu'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 200));
  });
}
