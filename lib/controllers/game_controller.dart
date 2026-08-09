import 'package:flutter/material.dart';

import '../models/game.dart';
import '../models/player.dart';
import '../models/score_row.dart';

class GameController extends ChangeNotifier {
  Game? _currentGame;
  final List<Game> recentGames = [];

  Game? get currentGame => _currentGame;

  bool get hasGame => _currentGame != null;

  void createGame({
    required List<Player> players,
  }) {
    _currentGame = Game(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      date: DateTime.now(),
      players: players,
      playerColors: [],
      rounds: [],
    );

    notifyListeners();
  }

  void addGame(Game game) {
    recentGames.insert(0, game);
    notifyListeners();
  }

  void addRound(List<int> roundScores) {
    if (_currentGame == null) return;

    if (roundScores.length != _currentGame!.players.length) {
      return;
    }

    List<int> totals;

    if (_currentGame!.rounds.isEmpty) {
      totals = List<int>.from(roundScores);
    } else {
      final previous = _currentGame!.rounds.last.totals;

      totals = List.generate(
        roundScores.length,
        (index) => previous[index] + roundScores[index],
      );
    }

    _currentGame!.rounds.add(
      ScoreRow(
        totals: totals,
      ),
    );

    notifyListeners();
  }

  void undoLastRound() {
    if (_currentGame == null) return;

    if (_currentGame!.rounds.isEmpty) return;

    _currentGame!.rounds.removeLast();

    notifyListeners();
  }

  void resetGame() {
    if (_currentGame == null) return;

    _currentGame!.rounds.clear();

    notifyListeners();
  }
}