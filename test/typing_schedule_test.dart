import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:score_note/controllers/game_controller.dart';
import 'package:score_note/screens/score_screen.dart';

void main() {
  testWidgets('Complete Typing schedule flow from 1st player to final score announcement', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1024, 1280);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final players = ['Raju', 'Dipu', 'Rima'];

    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => GameController(),
        child: MaterialApp(
          home: ScoreScreen(players: players),
        ),
      ),
    );

    await tester.pumpAndSettle();

    // 1. User presses Enter -> dialogue box pops up with 1st player name (Raju)
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pumpAndSettle();

    expect(find.text('The score of Raju'), findsOneWidget);

    // 2. User enters score 5 for Raju and presses Enter
    final scoreField1 = find.byType(TextField).first;
    await tester.enterText(scoreField1, '5');
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);

    // 3 & 4. Reads entered number, performs animation & calculation, updates player to Dipu
    await tester.pump(const Duration(milliseconds: 1000));
    await tester.pumpAndSettle();

    expect(find.text('The score of Dipu'), findsOneWidget);

    // 5. User enters score 4 for Dipu and presses Enter
    final scoreField2 = find.byType(TextField).first;
    await tester.enterText(scoreField2, '4');
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);

    // 6. Performs animation & calculation, updates player to Rima
    await tester.pump(const Duration(milliseconds: 1000));
    await tester.pumpAndSettle();

    expect(find.text('The score of Rima'), findsOneWidget);

    // 7. User enters score 8 for Rima and presses Enter
    final scoreField3 = find.byType(TextField).first;
    await tester.enterText(scoreField3, '8');
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);

    await tester.pump(const Duration(milliseconds: 1000));
    await tester.pumpAndSettle();

    // 8. Dialogue box hides automatically after all players completed
    expect(find.text('The score of Rima'), findsNothing);
    expect(find.text('The score of Raju'), findsNothing);
    expect(find.text('The score of Dipu'), findsNothing);

    // Clean up remaining timers
    await tester.pump(const Duration(milliseconds: 500));
  });
}
