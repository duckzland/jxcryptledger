import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import 'atlas.dart';
import 'model.dart';

class BubblesPainter extends CustomPainter {
  static const int _maxBubbles = 40;
  static const double _glowPadding = 26.0;
  static const double _offscreenCoord = -1000.0;

  static const int _uWidth = 0;
  static const int _uHeight = 1;
  static const int _uTime = 2;
  static const int _uPointerX = 3;
  static const int _uPointerY = 4;
  static const int _uCount = 17;
  static const int _uBubblesStart = 18;

  static const double _metaIndexStride = 400000.0;
  static const double _metaMotionStride = 350.0;

  final ui.FragmentShader? shader;
  final List<BubblesModel> bubbles;
  final BubblesAtlas symbolAtlas;
  final BubblesAtlas percentAtlas;
  final ui.Image? symbolImage;
  final ui.Image? percentImage;
  final double dpr;
  final ValueNotifier<int?> hoveredNotifier;
  final ValueNotifier<Set<int>> animatingNotifier;
  final ValueNotifier<double> timeNotifier;
  final ValueGetter<Offset?> pointerGetter;
  final List<double> motions;

  final Paint _shaderPaint = Paint();
  final Paint _atlasPaint = Paint()..filterQuality = FilterQuality.medium;
  final Float64List _offsetBuf = Float64List(2);

  final List<RSTransform> _symTransforms = <RSTransform>[];
  final List<Rect> _symRects = <Rect>[];
  final List<RSTransform> _pctTransforms = <RSTransform>[];
  final List<Rect> _pctRects = <Rect>[];

  BubblesPainter({
    required this.shader,
    required this.bubbles,
    required this.symbolAtlas,
    required this.percentAtlas,
    required this.dpr,
    required this.hoveredNotifier,
    required this.animatingNotifier,
    required this.timeNotifier,
    required this.pointerGetter,
    required this.motions,
  }) : symbolImage = symbolAtlas.image,
       percentImage = percentAtlas.image,
       super(repaint: timeNotifier);

  @override
  void paint(Canvas canvas, Size size) {
    if (bubbles.isEmpty || size.isEmpty) return;

    final t = timeNotifier.value;
    final pointer = pointerGetter();

    if (shader != null) {
      _paintBubblesShader(canvas, size, shader!, t, pointer);
    }

    _paintLabelsAtlas(canvas, t, pointer);
  }

  @override
  bool shouldRepaint(covariant BubblesPainter oldDelegate) =>
      shader != oldDelegate.shader ||
      bubbles != oldDelegate.bubbles ||
      symbolImage != oldDelegate.symbolImage ||
      percentImage != oldDelegate.percentImage ||
      dpr != oldDelegate.dpr;

  void _paintBubblesShader(Canvas canvas, Size size, ui.FragmentShader activeShader, double t, Offset? pointer) {
    final count = math.min(bubbles.length, _maxBubbles);
    _shaderPaint.shader = activeShader;

    activeShader
      ..setFloat(_uWidth, size.width)
      ..setFloat(_uHeight, size.height)
      ..setFloat(_uTime, t)
      ..setFloat(_uPointerX, pointer?.dx ?? _offscreenCoord)
      ..setFloat(_uPointerY, pointer?.dy ?? _offscreenCoord)
      ..setFloat(_uCount, count.toDouble());

    var minX = double.infinity;
    var minY = double.infinity;
    var maxX = double.negativeInfinity;
    var maxY = double.negativeInfinity;

    for (int i = 0; i < count; i++) {
      final slot = bubbles[i];
      final base = _uBubblesStart + (i * 4);
      final motion = slot.index < motions.length ? motions[slot.index] : 1.0;
      final motionBucket = (motion * 1000.0).round().clamp(0, 1000);
      final packedMeta = slot.sign * ((slot.index * _metaIndexStride) + (motionBucket * _metaMotionStride) + slot.safeFlip);

      activeShader
        ..setFloat(base, slot.x)
        ..setFloat(base + 1, slot.y)
        ..setFloat(base + 2, slot.effectiveRadius)
        ..setFloat(base + 3, packedMeta);

      final reach = slot.effectiveRadius + _glowPadding;
      minX = math.min(minX, slot.x - reach);
      minY = math.min(minY, slot.y - reach);
      maxX = math.max(maxX, slot.x + reach);
      maxY = math.max(maxY, slot.y + reach);
    }

    final bounds = Rect.fromLTRB(
      minX.clamp(0.0, size.width),
      minY.clamp(0.0, size.height),
      maxX.clamp(0.0, size.width),
      maxY.clamp(0.0, size.height),
    );

    if (!bounds.isEmpty) {
      canvas.drawRect(bounds, _shaderPaint);
    }
  }

  void _paintLabelsAtlas(Canvas canvas, double t, Offset? pointer) {
    final symImage = symbolImage;
    if (symImage == null) return;

    final pctImage = percentImage;
    final hoveredIdx = hoveredNotifier.value;
    final animatingSet = animatingNotifier.value;
    final hasAnimating = animatingSet.isNotEmpty;
    final invDpr = 1.0 / dpr;

    _symTransforms.clear();
    _symRects.clear();
    _pctTransforms.clear();
    _pctRects.clear();

    for (int i = 0; i < bubbles.length; i++) {
      final slot = bubbles[i];
      if (slot.index == hoveredIdx || (hasAnimating && animatingSet.contains(slot.index))) {
        continue;
      }

      final symSrc = symbolAtlas.rectFor(slot.index);
      if (symSrc == null) continue;

      slot.writeOffset(t, pointer, motions, _offsetBuf);
      final cx = slot.x + _offsetBuf[0];
      final cy = slot.y + _offsetBuf[1];

      final pctSrc = pctImage != null ? percentAtlas.rectFor(slot.index) : null;
      final symH = symSrc.height * invDpr;
      final pctH = (pctSrc?.height ?? 0.0) * invDpr;
      final top = cy - ((symH + pctH) * 0.5);

      _symRects.add(symSrc);
      _symTransforms.add(RSTransform(invDpr, 0.0, cx - (symSrc.width * invDpr * 0.5), top));

      if (pctSrc != null) {
        _pctRects.add(pctSrc);
        _pctTransforms.add(RSTransform(invDpr, 0.0, cx - (pctSrc.width * invDpr * 0.5), top + symH));
      }
    }

    if (_symRects.isNotEmpty) {
      canvas.drawAtlas(symImage, _symTransforms, _symRects, null, null, null, _atlasPaint);
    }

    if (pctImage != null && _pctRects.isNotEmpty) {
      canvas.drawAtlas(pctImage, _pctTransforms, _pctRects, null, null, null, _atlasPaint);
    }
  }
}
