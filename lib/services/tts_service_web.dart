// ignore_for_file: avoid_web_libraries_in_flutter, deprecated_member_use
import 'dart:html' as html;

class TtsService {
  Future<void> speak(String text) async {
    var spoken = text
        .replaceAll(RegExp(r'total score', caseSensitive: false), 'last updated row')
        .replaceAll(RegExp(r'last score', caseSensitive: false), 'last updated row');

    final utterance = html.SpeechSynthesisUtterance(spoken);
    html.window.speechSynthesis?.speak(utterance);
    await Future.delayed(const Duration(milliseconds: 1000));
  }
}
