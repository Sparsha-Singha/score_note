import 'package:flutter/material.dart';

class ScoreTable extends StatefulWidget {
  final List<String> players;
  final List<List<int>> rows;
  final void Function(int rowIndex, int playerIndex, int value) onScoreChanged;

  const ScoreTable({
    super.key,
    required this.players,
    required this.rows,
    required this.onScoreChanged,
  });

  @override
  State<ScoreTable> createState() => _ScoreTableState();
}

class _ScoreTableState extends State<ScoreTable> {
  final Map<String, TextEditingController> _controllers = {};

  String _controllerKey(int rowIndex, int playerIndex) => '$rowIndex-$playerIndex';

  TextEditingController _controllerFor(int rowIndex, int playerIndex, int value) {
    final key = _controllerKey(rowIndex, playerIndex);
    final existing = _controllers[key];
    if (existing != null) {
      if (existing.text != value.toString()) {
        existing.text = value.toString();
      }
      return existing;
    }
    final controller = TextEditingController(text: value.toString());
    _controllers[key] = controller;
    return controller;
  }

  @override
  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    _controllers.clear();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: DataTable(
        headingRowHeight: 68,
        dataRowMinHeight: 64,
        dataRowMaxHeight: 64,
        columns: widget.players
            .map(
              (player) => DataColumn(
                label: Text(
                  player,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 18,
                  ),
                ),
              ),
            )
            .toList(),
        rows: widget.rows.asMap().entries.map((entry) {
          final rowIndex = entry.key;
          final row = entry.value;
          return DataRow(
            cells: row.asMap().entries.map((cellEntry) {
              final playerIndex = cellEntry.key;
              final score = cellEntry.value;
              final controller = _controllerFor(rowIndex, playerIndex, score);
              return DataCell(
                SizedBox(
                  width: 120,
                  child: Focus(
                    onFocusChange: (hasFocus) {
                      if (!hasFocus) {
                        final parsed = int.tryParse(controller.text.trim());
                        if (parsed != null) {
                          widget.onScoreChanged(rowIndex, playerIndex, parsed);
                        }
                      }
                    },
                    child: TextField(
                      controller: controller,
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 18),
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        border: InputBorder.none,
                        isDense: true,
                        contentPadding: EdgeInsets.symmetric(vertical: 14),
                      ),
                      onSubmitted: (value) {
                        final parsed = int.tryParse(value.trim());
                        if (parsed != null) {
                          widget.onScoreChanged(rowIndex, playerIndex, parsed);
                        }
                      },
                    ),
                  ),
                ),
              );
            }).toList(),
          );
        }).toList(),
      ),
    );
  }
}
