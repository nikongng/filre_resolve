import 'dart:io';

class EnvConfig {
  static final Map<String, String> values = {};

  static String get geminiApiKey => values['GEMINI_API_KEY'] ?? '';

  static void loadFromFile(String path) {
    final file = File(path);
    if (!file.existsSync()) return;

    final lines = file.readAsLinesSync();
    for (var line in lines) {
      line = line.trim();
      if (line.isEmpty || line.startsWith('#')) continue;
      final index = line.indexOf('=');
      if (index <= 0) continue;
      final key = line.substring(0, index).trim();
      final value = line.substring(index + 1).trim();
      if (key.isNotEmpty) {
        values[key] = value;
      }
    }
  }
}
