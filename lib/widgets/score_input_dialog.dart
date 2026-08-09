import 'package:flutter/material.dart';

class ScoreInputDialog extends StatefulWidget {
  final List<String> players;

  const ScoreInputDialog({
    super.key,
    required this.players,
  });

  @override
  State<ScoreInputDialog> createState() => _ScoreInputDialogState();
}

class _ScoreInputDialogState extends State<ScoreInputDialog> {
  final List<TextEditingController> _controllers = [];

  @override
  void initState() {
    super.initState();

    for (int i = 0; i < widget.players.length; i++) {
      _controllers.add(TextEditingController());
    }
  }

  @override
  void dispose() {
    for (final controller in _controllers) {
      controller.dispose();
    }
    super.dispose();
  }

  void _save() {
    List<int> scores = [];

    for (final controller in _controllers) {
      final text = controller.text.trim();

      if (text.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Please enter all scores."),
          ),
        );
        return;
      }

      final value = int.tryParse(text);

      if (value == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Scores must be numbers."),
          ),
        );
        return;
      }

      scores.add(value);
    }

    Navigator.pop(context, scores);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text("Enter Scores"),
      content: SizedBox(
        width: 400,
        child: SingleChildScrollView(
          child: Column(
            children: List.generate(widget.players.length, (index) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: TextField(
                  controller: _controllers[index],
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: widget.players[index],
                    border: const OutlineInputBorder(),
                  ),
                ),
              );
            }),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text("Cancel"),
        ),
        FilledButton(
          onPressed: _save,
          child: const Text("Save Round"),
        ),
      ],
    );
  }
}