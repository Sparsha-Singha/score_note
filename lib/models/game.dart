import 'player.dart';
import 'score_row.dart';

class Game {
  final String id;
  final DateTime date;
  final List<Player> players;
  final List<int> playerColors;

  /// Each row contains the cumulative score of all players.
  final List<ScoreRow> rounds;

  Game({
    required this.id,
    required this.date,
    required this.players,
    required this.playerColors,
    required this.rounds,
  });

  /// Returns the latest total score of each player.
  List<int> get currentScores {
    if (rounds.isEmpty) {
      return List.filled(players.length, 0);
    }
    return rounds.last.totals;
  }

  /// Returns the index of the player with the lowest score.
  int get topScorerIndex {
    final scores = currentScores;

    int index = 0;

    for (int i = 1; i < scores.length; i++) {
      if (scores[i] < scores[index]) {
        index = i;
      }
    }

    return index;
  }

  String get topScorerName => players[topScorerIndex].name;
  int get topScore => currentScores[topScorerIndex];
}