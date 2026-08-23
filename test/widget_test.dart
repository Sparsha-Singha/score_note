import 'package:flutter_test/flutter_test.dart';
import 'package:score_note/main.dart';

void main() {
  testWidgets('App loads dashboard screen', (WidgetTester tester) async {
    await tester.pumpWidget(const ScoreNoteApp());
    expect(find.text('Score Note'), findsOneWidget);
    expect(find.text('New Score'), findsOneWidget);
  });
}
