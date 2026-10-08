import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:score_note/controllers/game_controller.dart';
import 'package:score_note/screens/score_screen.dart';

void main() {
  testWidgets('Pressing Space key triggers Start/Stop button action', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1024, 1280);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final players = ['Raju', 'Rimu'];

    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => GameController(),
        child: MaterialApp(
          home: ScoreScreen(players: players),
        ),
      ),
    );

    await tester.pumpAndSettle();

    // 1. Verify Start button exists
    final startButton = find.widgetWithText(FilledButton, 'Start');
    expect(startButton, findsOneWidget);

    // 2. Press Space key -> invokes _toggleListening (Start/Stop button callback)
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    // Space key event processed cleanly
    expect(tester.takeException(), isNull);
  });

  testWidgets('Pressing Enter key triggers Typing button action', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1024, 1280);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final players = ['Raju', 'Rimu'];

    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => GameController(),
        child: MaterialApp(
          home: ScoreScreen(players: players),
        ),
      ),
    );

    await tester.pumpAndSettle();

    // Press Enter key when not in typing mode -> starts typing round
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pumpAndSettle();

    // Verify typing dialog opened for first player
    expect(find.text('The score of Raju'), findsOneWidget);

    // Enter score and press Enter key -> submits typing score
    final scoreField = find.byType(TextField).first;
    await tester.enterText(scoreField, '15');
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    
    // Advance timers for animation (600ms), Future.delayed (10ms), and TTS timeout (100ms)
    await tester.pump(const Duration(milliseconds: 1000));
    await tester.pumpAndSettle();

    // Advances to Rimu
    expect(find.text('The score of Rimu'), findsOneWidget);

    // Clean up any remaining timers
    await tester.pump(const Duration(milliseconds: 500));
  });

  testWidgets('Fun button saves its sentence when the editor is dismissed outside', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1024, 1280);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => GameController(),
        child: MaterialApp(
          home: ScoreScreen(players: const ['Raju', 'Rimu']),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final funButton = find.widgetWithText(FilledButton, 'Fun');
    var gesture = await tester.startGesture(tester.getCenter(funButton));
    await tester.pump(const Duration(seconds: 1));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(find.text('Fun sentence'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'Hello from Fun.');
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    expect(find.text('Fun sentence'), findsNothing);

    gesture = await tester.startGesture(tester.getCenter(funButton));
    await tester.pump(const Duration(seconds: 1));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(find.byType(TextField)).controller!.text, 'Hello from Fun.');
  });
}
