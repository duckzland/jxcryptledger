import 'dart:io';

class CoreEnv {
  static final Map<String, String> _env = {};

  static String get(String key, {String? fallback}) {
    final value = _env[key] ?? Platform.environment[key] ?? fallback;
    if (value == null) {
      throw Exception('Missing environment variable: $key');
    }
    return value;
  }

  static void load({Map<String, String> defaults = const {}, String path = '.env'}) {
    _env.addAll(defaults);

    final file = File(path);
    if (!file.existsSync()) {
      return;
    }

    for (final line in file.readAsLinesSync()) {
      final trimmed = line.trim();
      if (trimmed.isEmpty || trimmed.startsWith('#')) continue;

      final idx = trimmed.indexOf('=');
      if (idx <= 0) continue;

      final key = trimmed.substring(0, idx).trim();
      var value = trimmed.substring(idx + 1).trim();

      if (value.length >= 2 && ((value.startsWith('"') && value.endsWith('"')) || (value.startsWith("'") && value.endsWith("'")))) {
        value = value.substring(1, value.length - 1);
      }

      _env[key] = value;
    }
  }
}
