import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

typedef BubblesAtlasEntry = ({int id, String text, TextStyle style, double maxWidth});

class BubblesAtlas {
  static const double _pad = 4.0;

  final VoidCallback onUpdated;

  final Map<int, Rect> _rects = <int, Rect>{};

  ui.Image? _image;
  int _hash = 0;
  int _gen = 0;
  bool _disposed = false;

  BubblesAtlas({required this.onUpdated});

  ui.Image? get image => _image;

  Rect? rectFor(int id) => _rects[id];

  void reset() {
    _hash = 0;
  }

  void sync(List<BubblesAtlasEntry> entries, double dpr, TextScaler scaler) {
    if (entries.isEmpty) {
      _clear();
      return;
    }

    int nextHash = 17;
    for (final e in entries) {
      nextHash = Object.hash(nextHash, e.id, e.text, e.style, e.maxWidth, dpr);
    }

    if (nextHash == _hash && _image != null) return;
    _hash = nextHash;

    _bake(entries, dpr, scaler, ++_gen);
  }

  void dispose() {
    _disposed = true;
    _gen++;
    _clear();
  }

  void _clear() {
    _hash = 0;
    _rects.clear();
    _image?.dispose();
    _image = null;
  }

  Future<void> _bake(List<BubblesAtlasEntry> entries, double dpr, TextScaler scaler, int gen) async {
    final rows = <(int, TextPainter, double)>[];
    double y = _pad;
    double maxW = 1.0;

    for (final e in entries) {
      final painter = TextPainter(
        text: TextSpan(text: e.text, style: e.style),
        textAlign: TextAlign.center,
        textDirection: TextDirection.ltr,
        textScaler: scaler,
        maxLines: 1,
      )..layout(maxWidth: math.max(e.maxWidth, 1.0));

      rows.add((e.id, painter, y));
      maxW = math.max(maxW, painter.width + _pad * 2);
      y += painter.height + _pad;
    }

    final logicalH = math.max(y, 1.0);
    final pixelW = math.max((maxW * dpr).ceil(), 1);
    final pixelH = math.max((logicalH * dpr).ceil(), 1);
    final sx = pixelW / maxW;
    final sy = pixelH / logicalH;

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)..scale(sx, sy);
    final nextRects = <int, Rect>{};

    for (final (id, painter, rowY) in rows) {
      painter.paint(canvas, Offset(_pad, rowY));
      nextRects[id] = Rect.fromLTWH(_pad * sx, rowY * sy, painter.width * sx, painter.height * sy);
      painter.dispose();
    }

    final picture = recorder.endRecording();
    final nextImage = await picture.toImage(pixelW, pixelH);
    picture.dispose();

    if (_disposed || gen != _gen) {
      nextImage.dispose();
      return;
    }

    _rects
      ..clear()
      ..addAll(nextRects);
    _image?.dispose();
    _image = nextImage;
    onUpdated();
  }
}
