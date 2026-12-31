import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

class AppShaders {
  AppShaders._();

  static final Map<String, ui.FragmentProgram> _programs = {};

  static const List<String> _assets = ['shaders/frosted.frag', 'shaders/pixelated.frag', 'shaders/aurora.frag', 'shaders/bubble.frag'];

  static Future<void> init() async {
    await Future.wait(_assets.map(_load));
  }

  static Future<void> _load(String asset) async {
    if (_programs.containsKey(asset)) return;

    final program = await ui.FragmentProgram.fromAsset(asset);
    _programs[asset] = program;

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    final shader = program.fragmentShader();

    canvas.drawRect(const Rect.fromLTWH(0, 0, 1, 1), Paint()..shader = shader);

    final picture = recorder.endRecording();
    final image = await picture.toImage(1, 1);

    image.dispose();
    picture.dispose();
    shader.dispose();
  }

  static ui.FragmentProgram program(String asset) {
    final program = _programs[asset];
    assert(program != null, 'Shader "$asset" not initialized. Await AppShaders.init() in main().');
    return program!;
  }

  static ui.FragmentShader get(String asset) => program(asset).fragmentShader();
}
