import 'package:speech_to_text/speech_to_text.dart';

class SpeechService {
  final SpeechToText _speech = SpeechToText();
  String? lastError;

  Future<bool> hasPermission() async {
    try {
      return await _speech.hasPermission;
    } catch (error) {
      lastError = error.toString();
      return false;
    }
  }

  Future<bool> initialize() async {
    try {
      final available = await _speech.initialize(
        onStatus: (_) {},
        onError: (error) {
          lastError = error.errorMsg;
        },
      );
      if (!available && _speech.hasError) {
        lastError = _speech.lastError?.errorMsg;
      }
      return available;
    } catch (error) {
      lastError = error.toString();
      return false;
    }
  }

  Future<bool> startListening({
    required void Function(String recognizedWords, bool isFinal) onResult,
    required void Function(String status) onStatus,
    required void Function(String error) onError,
    Duration listenFor = const Duration(minutes: 5),
    Duration pauseFor = const Duration(seconds: 10),
  }) async {
    final permission = await hasPermission();
    if (!permission) {
      final initialized = await initialize();
      if (!initialized) {
        onError(lastError ?? 'Speech unavailable or permission denied.');
        return false;
      }
    }

    _speech.statusListener = onStatus;
    _speech.errorListener = (error) {
      lastError = error.errorMsg;
      onError(error.errorMsg);
    };

    try {
      await _speech.listen(
        onResult: (result) {
          onResult(result.recognizedWords, result.finalResult);
        },
        listenMode: ListenMode.dictation,
        partialResults: true,
        cancelOnError: true,
        listenFor: listenFor,
        pauseFor: pauseFor,
      );

      return true;
    } catch (error) {
      lastError = error.toString();
      onError(lastError!);
      return false;
    }
  }

  Future<void> stopListening() async {
    if (_speech.isListening) {
      await _speech.stop();
    }
  }
}
