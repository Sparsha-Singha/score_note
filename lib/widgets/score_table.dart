import 'package:flutter/material.dart';

class ScoreTable extends StatefulWidget {
  final List<String> players;
  final List<List<int>> rows;
  final void Function(int rowIndex, int playerIndex, int value) onScoreChanged;
  final Key? Function(int rowIndex, int playerIndex)? getCellKey;

  const ScoreTable({
    super.key,
    required this.players,
    required this.rows,
    required this.onScoreChanged,
    this.getCellKey,
  });

  @override
  State<ScoreTable> createState() => _ScoreTableState();
}

class _ScoreTableState extends State<ScoreTable> {
  final ScrollController _verticalScrollController = ScrollController();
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
  void initState() {
    super.initState();
    _scrollToBottom();
  }

  @override
  void didUpdateWidget(ScoreTable oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.rows.length != oldWidget.rows.length) {
      _scrollToBottom();
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_verticalScrollController.hasClients) {
        _verticalScrollController.animateTo(
          _verticalScrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  void dispose() {
    _verticalScrollController.dispose();
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    _controllers.clear();
    super.dispose();
  }

  Widget _buildHeaderRow() {
    return Container(
      height: 68,
      color: Theme.of(context).cardColor,
      child: Row(
        children: widget.players.map((player) {
          return SizedBox(
            width: 120,
            child: Center(
              child: Text(
                player,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 18,
                ),
                textAlign: TextAlign.center,
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildScoreRows() {
    return SingleChildScrollView(
      controller: _verticalScrollController,
      scrollDirection: Axis.vertical,
      child: Column(
        children: widget.rows.asMap().entries.map((entry) {
          final rowIndex = entry.key;
          final row = entry.value;
          return Container(
            height: 64,
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(
                  color: Theme.of(context).dividerColor.withOpacity(0.2),
                  width: 1,
                ),
              ),
            ),
            child: Row(
              children: row.asMap().entries.map((cellEntry) {
                final playerIndex = cellEntry.key;
                final score = cellEntry.value;
                final controller = _controllerFor(rowIndex, playerIndex, score);
                return SizedBox(
                  key: widget.getCellKey?.call(rowIndex, playerIndex),
                  width: 120,
                  child: Center(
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
            ),
          );
        }).toList(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: SizedBox(
        width: widget.players.length * 120.0,
        child: Column(
          children: [
            _buildHeaderRow(),
            Divider(height: 1, thickness: 1.5, color: Theme.of(context).dividerColor),
            Expanded(
              child: _buildScoreRows(),
            ),
          ],
        ),
      ),
    );
  }
}
