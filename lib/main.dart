import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'controllers/game_controller.dart';
import 'screens/dashboard_screen.dart';

void main() {
  runApp(const ScoreNoteApp());
}

class ScoreNoteApp extends StatelessWidget {
  const ScoreNoteApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => GameController(),
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'Score Note',
        theme: ThemeData(
          useMaterial3: true,
          colorSchemeSeed: Colors.blue,
        ),
        home: const DashboardScreen(),
      ),
    );
  }
}