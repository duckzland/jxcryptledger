import 'dart:ui' as ui;

class AppShaders {
  AppShaders._();

  static final Map<String, ui.FragmentProgram> _programs = {};
  static final Map<String, Future<ui.FragmentProgram>> _pending = {};

  static ui.FragmentProgram? get(String asset, {void Function(ui.FragmentProgram program)? onLoaded}) {
    final cached = _programs[asset];
    if (cached != null) return cached;

    final future = load(asset);
    if (onLoaded != null) {
      future.then(onLoaded);
    }
    return null;
  }

  static Future<ui.FragmentProgram> load(String asset) {
    final cached = _programs[asset];
    if (cached != null) return Future.value(cached);

    return _pending[asset] ??= ui.FragmentProgram.fromAsset(asset).then((program) {
      _programs[asset] = program;
      _pending.remove(asset);
      return program;
    });
  }

  static Future<void> init() =>
      Future.wait([load('shaders/frosted.frag'), load('shaders/pixelated.frag'), load('shaders/aurora.frag'), load('shaders/bubble.frag')]);
}
