import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:provider/provider.dart';

import '../controllers/game_controller.dart';
import '../models/game.dart';
import '../models/player.dart';
import '../models/score_row.dart';
import '../services/speech_service.dart';
import '../widgets/score_table.dart';

class ScoreScreen extends StatefulWidget {
  final List<String> players;

  const ScoreScreen({
    super.key,
    required this.players,
  });

  @override
  State<ScoreScreen> createState() => _ScoreScreenState();
}

class _ScoreScreenState extends State<ScoreScreen> with TickerProviderStateMixin {
  late FocusNode _keyboardFocus;
  final List<List<int>> _rows = [];
  final SpeechService _speechService = SpeechService();
  final FlutterTts _tts = FlutterTts();
  final TextEditingController _funSentenceController = TextEditingController();
  late final AnimationController _funBlinkController;
  late final Animation<double> _funBlinkAnimation;

  bool _speechAvailable = false;
  bool _isListening = false;
  bool _roundInProgress = false;
  int _currentPlayerIndex = 0;
  String _lastRecognized = '';
  String _currentPrompt = '';
  List<int?> _currentRoundScores = [];
  String? _speechErrorMessage;
  String _funSentence = '';
  bool _isFunSpeaking = false;

  bool _isTypingMode = false;
  bool _isAnimating = false;
  String? _typingErrorText;
  final TextEditingController _typingController = TextEditingController();
  final FocusNode _typingFocusNode = FocusNode();
  final GlobalKey _typingInputKey = GlobalKey();
  final Map<String, GlobalKey> _cellKeys = {};

  GlobalKey _getCellKey(int rowIndex, int playerIndex) {
    final key = '$rowIndex-$playerIndex';
    return _cellKeys.putIfAbsent(key, () => GlobalKey());
  }

  @override
  void initState() {
    super.initState();
    _initializeSpeech();
    _funBlinkController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
      value: 1,
    );
    _funBlinkAnimation = Tween<double>(begin: 0.25, end: 1).animate(_funBlinkController);
    _keyboardFocus = FocusNode();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _keyboardFocus.requestFocus();
    });
  }

  Future<void> _initializeSpeech() async {
    final available = await _speechService.initialize();
    if (!mounted) return;
    setState(() {
      _speechAvailable = available;
    });
  }

  List<int> get _currentTotals {
    if (_rows.isEmpty) {
      return List.filled(widget.players.length, 0);
    }
    return _rows.last;
  }

  List<List<int>> get _displayRows {
    final displayRows = List<List<int>>.from(_rows);
    if (_roundInProgress) {
      final previous = _currentTotals;
      final tempRow = List<int>.generate(widget.players.length, (index) {
        final currentValue = index < _currentRoundScores.length && _currentRoundScores[index] != null
            ? _currentRoundScores[index]!
            : 0;
        return previous[index] + currentValue;
      });
      displayRows.add(tempRow);
    }
    return displayRows;
  }

  void _updateScoreCell(int rowIndex, int playerIndex, int value) {
    if (rowIndex < _rows.length) {
      final oldValue = _rows[rowIndex][playerIndex];
      final delta = value - oldValue;
      for (var r = rowIndex; r < _rows.length; r++) {
        _rows[r][playerIndex] = _rows[r][playerIndex] + delta;
      }
      setState(() {});
      return;
    }

    final pendingIndex = _rows.length;
    if (_roundInProgress && rowIndex == pendingIndex) {
      if (playerIndex >= 0 && playerIndex < _currentRoundScores.length) {
        _currentRoundScores[playerIndex] = value;
        setState(() {});
      }
    }
  }

  Future<void> _saveAndTerminate() async {
    final currentScores = _rows.map((row) => List<int>.from(row)).toList();
    final players = widget.players
        .map((name) => Player(name: name, color: Colors.blue))
        .toList();

    final game = Game(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      date: DateTime.now(),
      players: players,
      playerColors: [],
      rounds: currentScores.map((totals) => ScoreRow(totals: totals)).toList(),
    );

    Provider.of<GameController>(context, listen: false).addGame(game);
    if (!mounted) return;
    Navigator.of(context).pop();
  }

  Future<void> _toggleListening() async {
    if (_roundInProgress) {
      await _cancelRound();
    } else {
      await _startVoiceRound();
    }
  }

  Future<bool> _ensureSpeechReady() async {
    if (!_speechAvailable) {
      final available = await _speechService.initialize();
      if (!mounted) return false;
      setState(() {
        _speechAvailable = available;
      });
    }

    if (!_speechAvailable) {
      final permission = await _speechService.hasPermission();
      final initialized = await _speechService.initialize();
      if (!mounted) return false;
      setState(() {
        _speechAvailable = initialized;
      });

      if (!initialized) {
        final message = _speechService.lastError ??
            (permission
                ? 'Speech unavailable. Please check microphone settings.'
                : 'Microphone permission denied or speech unavailable.');
        setState(() {
          _speechErrorMessage = message;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(message),
          ),
        );
        return false;
      }
    }

    return true;
  }

  Future<void> _startVoiceRound() async {
    final ready = await _ensureSpeechReady();
    if (!ready || !mounted) return;

    _currentRoundScores = List<int?>.filled(widget.players.length, null);
    _currentPlayerIndex = 0;
    _roundInProgress = true;
    _lastRecognized = '';
    _currentPrompt = '';

    setState(() {
      _roundInProgress = true;
      _isListening = false;
      _lastRecognized = '';
      _currentPrompt = '';
    });

    await _promptCurrentPlayer();
  }

  Future<void> _cancelRound() async {
    await _speechService.stopListening();
    if (!mounted) return;

    setState(() {
      _roundInProgress = false;
      _isListening = false;
      _isTypingMode = false;
      _typingErrorText = null;
      _currentPrompt = '';
      _lastRecognized = '';
      _currentPlayerIndex = 0;
      _currentRoundScores = [];
    });
  }

  @override
  void dispose() {
    _funBlinkController.dispose();
    if (_isFunSpeaking) {
      unawaited(_tts.stop());
    }
    _keyboardFocus.dispose();
    _funSentenceController.dispose();
    _typingController.dispose();
    _typingFocusNode.dispose();
    super.dispose();
  }

  Future<void> _editFunSentence() async {
    if (_isFunSpeaking) {
      setState(() {
        _isFunSpeaking = false;
      });
      _funBlinkController
        ..stop()
        ..value = 1;
      await _tts.stop();
      if (!mounted) return;
    }

    _funSentenceController.text = _funSentence;
    await showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Fun sentence'),
        content: TextField(
          controller: _funSentenceController,
          autofocus: true,
          minLines: 1,
          maxLines: 4,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(
            hintText: 'Enter a sentence',
            border: OutlineInputBorder(),
          ),
          onSubmitted: (_) => Navigator.of(dialogContext).pop(),
        ),
      ),
    );
    if (mounted) {
      setState(() {
        _funSentence = _funSentenceController.text.trim();
      });
    }
  }

  Future<void> _toggleFunSpeaking() async {
    if (_isFunSpeaking) {
      setState(() {
        _isFunSpeaking = false;
      });
      _funBlinkController
        ..stop()
        ..value = 1;
      await _tts.stop();
      return;
    }

    if (_funSentence.trim().isEmpty) return;
    setState(() {
      _isFunSpeaking = true;
    });
    _funBlinkController.repeat(reverse: true);

    try {
      await _tts.awaitSpeakCompletion(true);
    } catch (_) {
      // Continue with the platform's default completion behavior.
    }

    while (_isFunSpeaking && mounted) {
      final sentence = _funSentence.trim();
      if (sentence.isEmpty) break;
      try {
        await _tts.setSpeechRate(0.4);
        await _tts.speak(sentence);
      } catch (_) {
        // Keep the repeat control responsive if speech is unavailable.
      } finally {
        try {
          await _tts.setSpeechRate(0.5);
        } catch (_) {
          // Keep the default rate restoration best-effort.
        }
      }
      if (_isFunSpeaking && mounted) {
        await Future<void>.delayed(const Duration(seconds: 1));
      }
    }
  }

  Future<void> _promptCurrentPlayer() async {
    if (!mounted || !_roundInProgress) return;

    final player = widget.players[_currentPlayerIndex];
    final prompt = 'Tell the score of $player';

    setState(() {
      _currentPrompt = prompt;
      _lastRecognized = '';
    });

    await _speak(prompt);
    if (!mounted || !_roundInProgress) return;

    await _listenForScore();
  }

  Future<void> _listenForScore() async {
    final started = await _speechService.startListening(
      onResult: _handleSpeechResult,
      onStatus: _handleSpeechStatus,
      onError: _handleSpeechError,
      listenFor: const Duration(seconds: 5),
      pauseFor: const Duration(seconds: 2),
    );

    if (!mounted) return;
    if (!started) {
      setState(() {
        _isListening = false;
      });
      return;
    }

    setState(() {
      _isListening = true;
    });
  }

  void _handleSpeechResult(String recognizedWords, bool isFinal) async {
    if (!mounted || !_roundInProgress) return;

    setState(() {
      _lastRecognized = recognizedWords;
    });
    if (!isFinal) return;

    final score = parseScoreFromSpeech(recognizedWords);

    await _speechService.stopListening();
    if (!mounted) return;

    setState(() {
      _isListening = false;
    });

    if (score == null) {
      // If no numeric value detected, re-prompt the same player silently.
      if (!mounted || !_roundInProgress) return;
      await _promptCurrentPlayer();
      return;
    }

    // Update UI immediately with the recognized score.
    setState(() {
      _currentRoundScores[_currentPlayerIndex] = score;
    });

    // Speak confirmation while the UI already shows the number.
    final player = widget.players[_currentPlayerIndex];
    final confirmation = '$player $score';
    await _speak(confirmation);

    if (!mounted) return;

    _currentPlayerIndex++;
    if (_currentPlayerIndex >= widget.players.length) {
      await _finalizeCurrentRound();
    } else {
      await _promptCurrentPlayer();
    }
  }

  void _handleSpeechStatus(String status) async {
    if (!mounted || !_roundInProgress) return;

    if (status == 'notListening') {
      setState(() {
        _isListening = false;
      });

      // If we already filled the current player's score, nothing to do.
      if (_currentRoundScores[_currentPlayerIndex] != null) {
        return;
      }

      // Try to use the last recognized text (often available) before prompting again.
      final last = _lastRecognized.trim();
      if (last.isNotEmpty) {
        final parsed = parseScoreFromSpeech(last);
        if (parsed != null) {
          _currentRoundScores[_currentPlayerIndex] = parsed;

          final player = widget.players[_currentPlayerIndex];
          final confirmation = '$player $parsed';
          await _speak(confirmation);

          if (!mounted) return;

          _currentPlayerIndex++;
          if (_currentPlayerIndex >= widget.players.length) {
            await _finalizeCurrentRound();
          } else {
            await _promptCurrentPlayer();
          }
          return;
        }
      }

      // Could not parse; re-prompt current player silently.
      if (!mounted || !_roundInProgress) return;
      await _promptCurrentPlayer();
    }
  }

  void _handleSpeechError(String error) async {
    if (!mounted || !_roundInProgress) return;
    setState(() {
      _isListening = false;
    });

    // On error, silently re-prompt the same player.
    if (!mounted || !_roundInProgress) return;
    await _promptCurrentPlayer();
  }

  int? parseScoreFromSpeech(String text) {
    if (text.trim().isEmpty) {
      print('Recognized speech: "$text"');
      print('Parsed score: INVALID');
      return null;
    }

    final normalized = text
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9\s]'), ' ')
        .trim();

    if (normalized.isEmpty) {
      print('Recognized speech: "$text"');
      print('Parsed score: INVALID');
      return null;
    }

    const wordNumbers = <String, int>{
      'zero': 0,
      'one': 1,
      'two': 2,
      'three': 3,
      'four': 4,
      'five': 5,
      'six': 6,
      'seven': 7,
      'eight': 8,
      'nine': 9,
      'ten': 10,
      'eleven': 11,
      'twelve': 12,
      'thirteen': 13,
      'fourteen': 14,
      'fifteen': 15,
      'sixteen': 16,
      'seventeen': 17,
      'eighteen': 18,
      'nineteen': 19,
      'twenty': 20,
      'thirty': 30,
      'forty': 40,
      'fifty': 50,
      'sixty': 60,
      'seventy': 70,
      'eighty': 80,
      'ninety': 90,
      'hundred': 100,
      'thousand': 1000,
    };

    final tokens = normalized.split(RegExp(r'\s+'));
    final candidateScores = <int>{};

    for (final token in tokens) {
      if (token.isEmpty) continue;

      if (wordNumbers.containsKey(token)) {
        final val = wordNumbers[token]!;
        final effectiveScore = val > 13 ? val % 10 : val;
        candidateScores.add(effectiveScore);
        continue;
      }

      final digitMatches = RegExp(r'\d+').allMatches(token);
      for (final match in digitMatches) {
        final val = int.tryParse(match.group(0)!);
        if (val != null) {
          final effectiveScore = val > 13 ? val % 10 : val;
          candidateScores.add(effectiveScore);
        }
      }
    }

    int? resultScore;
    if (candidateScores.length == 1) {
      final score = candidateScores.first;
      if (score >= 0 && score <= 13) {
        resultScore = score;
      }
    }

    final parsedDisplay = resultScore != null ? '$resultScore' : 'INVALID';
    print('Recognized speech: "$text"');
    print('Parsed score: $parsedDisplay');

    return resultScore;
  }

  Future<void> _speak(String text) async {
    try {
      await _tts.speak(text).timeout(const Duration(milliseconds: 100), onTimeout: () => null);
    } catch (_) {
      // Ignore TTS failures silently.
    }
  }

  String _formatScoreSummary(List<int> totals) {
    final playerIndices = List<int>.generate(widget.players.length, (index) => index);
    playerIndices.sort((first, second) {
      final scoreOrder = totals[first].compareTo(totals[second]);
      return scoreOrder != 0 ? scoreOrder : first.compareTo(second);
    });
    return playerIndices
        .map((index) => '${widget.players[index]} ${totals[index]}')
        .join(', ');
  }

  Future<void> _finalizeCurrentRound() async {
    final scores = _currentRoundScores.map((value) => value ?? 0).toList();
    _addRoundScores(scores);
    if (!mounted) return;

    setState(() {
      _roundInProgress = false;
      _isListening = false;
      _currentPrompt = '';
      _lastRecognized = '';
      _currentPlayerIndex = 0;
      _currentRoundScores = [];
    });

    final finalTotals = _rows.isNotEmpty ? _rows.last : scores;
    final summary = 'The New Score is ${_formatScoreSummary(finalTotals)}.';
    await _speak(summary);
  }

  void _addRoundScores(List<int> scores) {
    final previous = _currentTotals;
    final totals = List<int>.generate(
      widget.players.length,
      (i) => previous[i] + scores[i],
    );

    setState(() {
      _rows.add(totals);
    });
  }

  void _undo() {
    if (_rows.isEmpty) return;

    final ok = showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text("Undo"),
        content: const Text("Remove the last round?"),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text("No"),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text("Yes"),
          ),
        ],
      ),
    );

    ok.then((value) {
      if (value == true) {
        setState(() {
          _rows.removeLast();
        });
      }
    });
  }

  void _reset() {
    final ok = showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text("Reset"),
        content: const Text("Remove all rounds?"),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text("No"),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text("Yes"),
          ),
        ],
      ),
    );

    ok.then((value) {
      if (value == true) {
        setState(() {
          _rows.clear();
        });
      }
    });
  }

  void _confirmTerminate() {
    final ok = showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text("Terminate"),
        content: const Text("Save this game and exit?"),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text("No"),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text("Yes"),
          ),
        ],
      ),
    );

    ok.then((value) {
      if (value == true) {
        _saveAndTerminate();
      }
    });
  }

  Future<void> _handleTypingButtonPressed() async {
    if (_isAnimating) return;
    if (_isListening) {
      await _speechService.stopListening();
      setState(() {
        _isListening = false;
      });
    }
    if (!_isTypingMode) {
      _startTypingRound();
    } else {
      _submitTypingScore();
    }
  }

  void _startTypingRound() async {
    _currentRoundScores = List<int?>.filled(widget.players.length, null);
    _currentPlayerIndex = 0;
    _roundInProgress = true;
    _isTypingMode = true;
    _typingErrorText = null;
    _typingController.clear();
    _lastRecognized = '';
    _currentPrompt = '';
    setState(() {});
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _typingFocusNode.requestFocus();
      }
    });
    await Future.delayed(const Duration(milliseconds: 10));
    if (!mounted) return;
    await _speak('Tell the score ${widget.players[0]}');
  }

  Future<void> _submitTypingScore() async {
    if (_isAnimating || !_isTypingMode) return;
    final rawText = _typingController.text.trim();
    if (rawText.isEmpty) {
      setState(() {
        _typingErrorText = 'Please enter a score';
      });
      return;
    }

    final score = int.tryParse(rawText);
    if (score == null) {
      setState(() {
        _typingErrorText = 'Please enter a valid number';
      });
      return;
    }

    _isAnimating = true;
    setState(() {
      _typingErrorText = null;
    });

    // Speak ONLY the entered score for confirmation
    await _speak('$score');

    // Determine animation start & end screen positions
    Offset? startOffset;
    final inputRenderBox = _typingInputKey.currentContext?.findRenderObject() as RenderBox?;
    if (inputRenderBox != null) {
      final pos = inputRenderBox.localToGlobal(Offset.zero);
      startOffset = Offset(pos.dx + inputRenderBox.size.width / 2, pos.dy + inputRenderBox.size.height / 2);
    }

    Offset? endOffset;
    final pendingRowIndex = _displayRows.length - 1;
    final cellKey = _getCellKey(pendingRowIndex, _currentPlayerIndex);
    final cellRenderBox = cellKey.currentContext?.findRenderObject() as RenderBox?;
    if (cellRenderBox != null) {
      final pos = cellRenderBox.localToGlobal(Offset.zero);
      endOffset = Offset(pos.dx + cellRenderBox.size.width / 2, pos.dy + cellRenderBox.size.height / 2);
    }

    await _animateScore(score, startOffset, endOffset);

    if (!mounted) return;

    _currentRoundScores[_currentPlayerIndex] = score;
    _typingController.clear();

    _currentPlayerIndex++;
    _isAnimating = false;

    if (_currentPlayerIndex < widget.players.length) {
      setState(() {});
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _typingFocusNode.requestFocus();
        }
      });
      await Future.delayed(const Duration(milliseconds: 10));
      if (!mounted) return;
      await _speak(widget.players[_currentPlayerIndex]);
    } else {
      final scores = _currentRoundScores.map((v) => v ?? 0).toList();
      setState(() {
        _isTypingMode = false;
        _roundInProgress = false;
        _currentRoundScores = [];
        _currentPlayerIndex = 0;
      });

      _addRoundScores(scores);
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted) return;

      await Future<void>.delayed(const Duration(seconds: 1));
      if (!mounted) return;

      await _announceTotalScores();
    }
  }

  Future<void> _animateScore(int score, Offset? start, Offset? end) async {
    if (start == null || end == null || !mounted) {
      await Future.delayed(const Duration(milliseconds: 300));
      return;
    }

    final overlay = Overlay.of(context);
    late OverlayEntry entry;
    final controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    final animation = CurvedAnimation(parent: controller, curve: Curves.easeInOut);

    entry = OverlayEntry(
      builder: (context) {
        return AnimatedBuilder(
          animation: animation,
          builder: (context, child) {
            final currentOffset = Offset.lerp(start, end, animation.value)!;
            return Positioned(
              left: currentOffset.dx - 20,
              top: currentOffset.dy - 16,
              child: Material(
                color: Colors.transparent,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(
                    color: Theme.of(context).primaryColor,
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: const [
                      BoxShadow(
                        color: Colors.black26,
                        blurRadius: 8,
                        offset: Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Text(
                    '$score',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );

    overlay.insert(entry);
    await controller.forward();
    entry.remove();
    controller.dispose();
  }

  Future<void> _announceTotalScores() async {
    if (!mounted) return;
    final totals = _currentTotals;
    final summary = 'The New Score is ${_formatScoreSummary(totals)}.';
    await _speak(summary);
  }

  Widget _buildTypingDialog() {
    final currentPlayerName = widget.players[_currentPlayerIndex];
    final promptText = 'The score of $currentPlayerName';

    return Align(
      alignment: Alignment.topRight,
      child: Container(
        width: 250,
        margin: const EdgeInsets.only(bottom: 8),
        child: Card(
          elevation: 6,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(
              color: Theme.of(context).primaryColor.withOpacity(0.5),
              width: 1.5,
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  promptText,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  key: _typingInputKey,
                  controller: _typingController,
                  focusNode: _typingFocusNode,
                  autofocus: true,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: 'Score',
                    errorText: _typingErrorText,
                    border: const OutlineInputBorder(),
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                  ),
                  onSubmitted: (_) {
                    if (!_isAnimating) {
                      _submitTypingScore();
                    }
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String get _leader {
    if (_rows.isEmpty) return "No score yet";

    final totals = _rows.last;

    int minIndex = 0;

    for (int i = 1; i < totals.length; i++) {
      if (totals[i] < totals[minIndex]) {
        minIndex = i;
      }
    }

    return "${widget.players[minIndex]} (${totals[minIndex]})";
  }

  @override
  Widget build(BuildContext context) {
    return Focus(
      focusNode: _keyboardFocus,
      autofocus: true,
      onKeyEvent: (FocusNode node, KeyEvent event) {
        if (event is KeyDownEvent) {
          if (event.logicalKey == LogicalKeyboardKey.space) {
            _toggleListening();
            return KeyEventResult.handled;
          } else if (event.logicalKey == LogicalKeyboardKey.enter ||
              event.logicalKey == LogicalKeyboardKey.numpadEnter) {
            _handleTypingButtonPressed();
            return KeyEventResult.handled;
          }
        }
        return KeyEventResult.ignored;
      },
      child: Scaffold(
        appBar: AppBar(
        title: const Text("Score"),
      ),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            Card(
              child: ListTile(
                leading: const Icon(
                  Icons.emoji_events,
                  color: Colors.amber,
                  size: 36,
                ),
                title: Text.rich(
                  TextSpan(
                    text: 'Leading Player - ',
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.normal),
                    children: [
                      TextSpan(
                        text: _leader,
                        style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),

            const SizedBox(height: 24),

            if (_isTypingMode) _buildTypingDialog(),

            Expanded(
              child: ScoreTable(
                players: widget.players,
                rows: _displayRows,
                onScoreChanged: _updateScoreCell,
                getCellKey: _getCellKey,
              ),
            ),

            const SizedBox(height: 20),

            Text(
              _roundInProgress
                  ? _currentPrompt
                  : 'Tap Start to begin voice score entry.',
              style: const TextStyle(fontSize: 18, color: Colors.grey),
            ),
            if (_lastRecognized.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(
                'Recognized: $_lastRecognized',
                style: const TextStyle(fontSize: 16),
              ),
            ],
            if (_roundInProgress && !_isTypingMode) ...[
              const SizedBox(height: 10),
              Text(
                'Entering score for: ${widget.players[_currentPlayerIndex]}',
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
              ),
            ],

            const SizedBox(height: 12),

            Wrap(
              spacing: 14,
              runSpacing: 10,
              children: [
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 20),
                    textStyle: const TextStyle(fontSize: 16),
                  ),
                  onPressed: _toggleListening,
                  icon: Icon(_isListening ? Icons.stop : Icons.mic, size: 20),
                  label: Text(_isListening ? 'Stop' : 'Start'),
                ),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 20),
                    textStyle: const TextStyle(fontSize: 16),
                  ),
                  onPressed: _handleTypingButtonPressed,
                  icon: const Icon(Icons.keyboard, size: 20),
                  label: const Text("Typing"),
                ),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 20),
                    textStyle: const TextStyle(fontSize: 16),
                  ),
                  onPressed: _undo,
                  icon: const Icon(Icons.undo, size: 20),
                  label: const Text("Undo"),
                ),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 20),
                    textStyle: const TextStyle(fontSize: 16),
                  ),
                  onPressed: _reset,
                  icon: const Icon(Icons.refresh, size: 20),
                  label: const Text("Reset"),
                ),
                RawGestureDetector(
                  gestures: <Type, GestureRecognizerFactory>{
                    LongPressGestureRecognizer:
                        GestureRecognizerFactoryWithHandlers<LongPressGestureRecognizer>(
                      () => LongPressGestureRecognizer(duration: const Duration(seconds: 1)),
                      (instance) => instance.onLongPress = _editFunSentence,
                    ),
                  },
                  child: AnimatedBuilder(
                    animation: _funBlinkController,
                    builder: (context, child) => Opacity(
                      opacity: _isFunSpeaking ? _funBlinkAnimation.value : 1,
                      child: child,
                    ),
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 20),
                        textStyle: const TextStyle(fontSize: 16),
                      ),
                      onPressed: _toggleFunSpeaking,
                      icon: Icon(_isFunSpeaking ? Icons.volume_off : Icons.record_voice_over, size: 20),
                      label: const Text('Fun'),
                    ),
                  ),
                ),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 20),
                    textStyle: const TextStyle(fontSize: 16),
                  ),
                  onPressed: _confirmTerminate,
                  icon: const Icon(Icons.stop_circle, size: 20),
                  label: const Text("Terminate"),
                ),
              ],
            ),
          ],
        ),
        ),
      ),
    );
  }
}