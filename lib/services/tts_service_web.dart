import 'dart:html' as html;

import 'tts_service_stub.dart';

class TtsService implements TtsService {
  @override
  Future<void> speak(String text) async {
    // Normalize messages: when callers ask for "total score" or "last score",
    // speak "last updated row" instead as requested.
    var spoken = text
        .replaceAll(RegExp(r'(?i)total score'), 'last updated row')
        .replaceAll(RegExp(r'(?i)last score'), 'last updated row');

    final utterance = html.SpeechSynthesisUtterance(spoken);
    html.window.speechSynthesis.speak(utterance);
    await Future.delayed(const Duration(milliseconds: 1000));
  }
}
