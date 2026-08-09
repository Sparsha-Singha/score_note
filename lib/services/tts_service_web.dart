import 'dart:html' as html;

import 'tts_service_stub.dart';

class TtsService implements TtsService {
  @override
  Future<void> speak(String text) async {
    final utterance = html.SpeechSynthesisUtterance(text);
    html.window.speechSynthesis.speak(utterance);
    await Future.delayed(const Duration(milliseconds: 500));
  }
}
