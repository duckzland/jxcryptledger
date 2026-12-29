import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../../../app/shaders.dart';
import '../../../../app/theme.dart';
import '../../../../core/decimal.dart';
import '../../../../widgets/numbers/flow.dart';
import '../../../../widgets/text/flow.dart';
import '../model.dart';

class WatchboardsMarketsWidgetsBubbleSlot {
  final int index;
  final double phase;
  final double speed;

  double x;
  double y;
  double radius;
  double effectiveRadius;
  double diameter;
  double drift;
  double sign;
  double flipTime;
  double safeFlip;

  bool showPercentage;
  bool? lastPositive;

  TextStyle symbolStyle;
  TextStyle percentStyle;

  MarketsModel? tx;
  Rect? atlasRect;

  WatchboardsMarketsWidgetsBubbleSlot({
    required this.index,
    required this.x,
    required this.y,
    required this.radius,
    required this.phase,
    required this.speed,
  }) : effectiveRadius = radius,
       diameter = radius * 2,
       drift = (radius * 0.075).clamp(2.5, 7.0),
       showPercentage = radius > 30.0,
       symbolStyle = TextStyle(color: AppTheme.text, fontSize: (radius * 0.36).clamp(8.0, 50.0), fontWeight: FontWeight.w600, height: 1),
       percentStyle = TextStyle(color: AppTheme.text, fontSize: (radius * 0.28).clamp(8.0, 16.0), fontWeight: FontWeight.w400),
       sign = 1.0,
       flipTime = -10.0,
       safeFlip = 1.0;

  void writeOffset(double t, Offset? pointer, List<double> motions, Float64List out) {
    final motion = index < motions.length ? motions[index] : 1.0;
    if (motion <= 0.001) {
      out[0] = 0.0;
      out[1] = 0.0;
      return;
    }

    final wt = t * speed;
    var dx = math.sin(wt + phase) * drift * motion;
    var dy = math.cos(wt * 0.78 + phase) * drift * motion;

    if (pointer != null) {
      final pdx = (x + dx) - pointer.dx;
      final pdy = (y + dy) - pointer.dy;
      final distSq = pdx * pdx + pdy * pdy;

      if (distSq < 22500.0 && distSq > 0.0001) {
        final dist = math.sqrt(distSq);
        final push = 1.0 - (dist / 150.0);
        final strength = push * push * 10.0 * motion;
        dx += (pdx / dist) * strength;
        dy += (pdy / dist) * strength;
      }
    }

    out[0] = dx;
    out[1] = dy;
  }
}

class WatchboardsMarketsWidgetsBubble extends StatefulWidget {
  final List<WatchboardsMarketsWidgetsBubbleSlot> bubbles;
  final List<double> motions;

  final ValueNotifier<double> timeNotifier;
  final ValueNotifier<int?> hoveredNotifier;
  final ValueGetter<Offset?> pointerGetter;

  final CoreDecimal Function(MarketsModel tx) getPercentageValue;
  final String Function(MarketsModel tx) getPercentageText;

  const WatchboardsMarketsWidgetsBubble({
    super.key,
    required this.bubbles,
    required this.timeNotifier,
    required this.hoveredNotifier,
    required this.pointerGetter,
    required this.motions,
    required this.getPercentageValue,
    required this.getPercentageText,
  });

  @override
  State<WatchboardsMarketsWidgetsBubble> createState() => _WatchboardsMarketsWidgetsBubbleState();
}

class _WatchboardsMarketsWidgetsBubbleState extends State<WatchboardsMarketsWidgetsBubble> {
  final Map<int, int> _lastSignatures = <int, int>{};
  final Map<int, String> _currSymbols = <int, String>{};
  final Map<int, String> _prevSymbols = <int, String>{};
  final Map<int, String> _currTexts = <int, String>{};
  final Map<int, String> _prevTexts = <int, String>{};
  final Map<int, Timer> _settleTimers = <int, Timer>{};

  final ValueNotifier<Set<int>> _animatingNotifier = ValueNotifier<Set<int>>(<int>{});

  TextStyle? _lastBaseTextStyle;
  TextScaler? _lastTextScaler;

  ui.FragmentShader? _shader;
  ui.Image? _atlasImage;

  double _lastDpr = 0.0;

  int _atlasGeneration = 0;
  int _lastBatchHash = 0;

  @override
  void initState() {
    super.initState();

    final prog = AppShaders.get(
      'shaders/bubble.frag',
      onLoaded: (p) {
        if (mounted && _shader == null) {
          final s = p.fragmentShader();
          _setColors(s);
          setState(() => _shader = s);
        }
      },
    );

    if (prog != null) {
      final s = prog.fragmentShader();
      _setColors(s);
      _shader = s;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final baseStyle = DefaultTextStyle.of(context).style;
    final textScaler = MediaQuery.textScalerOf(context);

    if (_lastDpr != dpr || _lastBaseTextStyle != baseStyle || _lastTextScaler != textScaler) {
      _lastDpr = dpr;
      _lastBaseTextStyle = baseStyle;
      _lastTextScaler = textScaler;
      _lastSignatures.clear();
      _lastBatchHash = 0;
      _processAtlas(dpr, baseStyle, textScaler, animateChanges: false);
    }
  }

  @override
  void didUpdateWidget(covariant WatchboardsMarketsWidgetsBubble oldWidget) {
    super.didUpdateWidget(oldWidget);
    final dpr = _lastDpr > 0 ? _lastDpr : MediaQuery.devicePixelRatioOf(context);
    final baseStyle = _lastBaseTextStyle ?? DefaultTextStyle.of(context).style;
    final textScaler = _lastTextScaler ?? MediaQuery.textScalerOf(context);
    _processAtlas(dpr, baseStyle, textScaler, animateChanges: true);
  }

  @override
  void dispose() {
    _atlasGeneration++;
    for (final timer in _settleTimers.values) {
      timer.cancel();
    }
    _settleTimers.clear();
    _atlasImage?.dispose();
    _atlasImage = null;
    _animatingNotifier.dispose();
    _shader?.dispose();
    _shader = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final shader = _shader;
    final dpr = _lastDpr > 0 ? _lastDpr : MediaQuery.devicePixelRatioOf(context);

    return Stack(
      fit: StackFit.expand,
      children: [
        Positioned.fill(
          child: RepaintBoundary(
            child: CustomPaint(
              isComplex: true,
              willChange: true,
              size: Size.infinite,
              painter: _WatchboardsMarketsWidgetsBubblePainter(
                shader: shader,
                bubbles: widget.bubbles,
                atlasImage: _atlasImage,
                dpr: dpr,
                hoveredNotifier: widget.hoveredNotifier,
                animatingNotifier: _animatingNotifier,
                timeNotifier: widget.timeNotifier,
                pointerGetter: widget.pointerGetter,
                motions: widget.motions,
              ),
            ),
          ),
        ),
        ValueListenableBuilder<int?>(
          valueListenable: widget.hoveredNotifier,
          builder: (context, hoveredIdx, _) {
            return ValueListenableBuilder<Set<int>>(
              valueListenable: _animatingNotifier,
              builder: (context, animatingSet, _) {
                if (hoveredIdx == null && animatingSet.isEmpty) {
                  return const SizedBox.shrink();
                }

                final activeSlots = <WatchboardsMarketsWidgetsBubbleSlot>[];
                for (final s in widget.bubbles) {
                  if (s.tx != null && (s.index == hoveredIdx || animatingSet.contains(s.index))) {
                    activeSlots.add(s);
                  }
                }

                if (activeSlots.isEmpty) return const SizedBox.shrink();

                return Flow(
                  delegate: _WatchboardsMarketsWidgetsBubbleFlowDelegate(
                    bubbles: activeSlots,
                    timeNotifier: widget.timeNotifier,
                    pointerGetter: widget.pointerGetter,
                    motions: widget.motions,
                  ),
                  children: activeSlots.map((slot) {
                    final idx = slot.index;
                    final tx = slot.tx!;
                    final upperSymbol = tx.symbol.toUpperCase();
                    final isAnimating = animatingSet.contains(idx);
                    final canSelect = hoveredIdx == idx;
                    final value = widget.getPercentageValue(tx);
                    final text = widget.getPercentageText(tx);

                    return SizedBox(
                      key: ValueKey(idx),
                      width: slot.diameter,
                      height: slot.diameter,
                      child: Padding(
                        padding: EdgeInsets.symmetric(horizontal: slot.diameter * 0.1),
                        child: Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              WidgetsTextFlow(
                                begin: isAnimating ? _prevSymbols[idx] : upperSymbol,
                                end: upperSymbol,
                                duration: const Duration(milliseconds: 350),
                                style: slot.symbolStyle,
                                selectable: canSelect,
                              ),
                              if (slot.showPercentage)
                                WidgetsNumbersFlow(
                                  begin: isAnimating ? _prevTexts[idx] : text,
                                  prefix: value >= CoreDecimal.zero ? '+' : '',
                                  end: text,
                                  suffix: '%',
                                  duration: const Duration(milliseconds: 350),
                                  style: slot.percentStyle,
                                  selectable: canSelect,
                                ),
                            ],
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                );
              },
            );
          },
        ),
      ],
    );
  }

  int _getSignature(WatchboardsMarketsWidgetsBubbleSlot slot, MarketsModel tx, double dpr) {
    final sym = tx.symbol.toUpperCase();
    final symSize = ((slot.symbolStyle.fontSize ?? 0) * 10).round();
    if (!slot.showPercentage) {
      return Object.hash(sym, symSize, dpr);
    }
    final val = widget.getPercentageValue(tx);
    final txt = widget.getPercentageText(tx);
    final isPos = val >= CoreDecimal.zero;
    final pctSize = ((slot.percentStyle.fontSize ?? 0) * 10).round();
    return Object.hash(sym, isPos, txt, symSize, pctSize, dpr);
  }

  Future<void> _rebuildAtlas(double dpr, TextStyle baseStyle, TextScaler textScaler, int gen) async {
    final items = <(WatchboardsMarketsWidgetsBubbleSlot, TextPainter, TextPainter?, double, double)>[];
    const maxAtlasWidth = 1024.0;
    const pad = 4.0;

    double cursorX = pad;
    double cursorY = pad;
    double rowHeight = 0.0;
    double usedWidth = pad;

    final packedPositions = <int, Offset>{};

    for (final slot in widget.bubbles) {
      final tx = slot.tx;
      if (tx == null) {
        slot.atlasRect = null;
        continue;
      }

      final maxWidth = math.max(slot.diameter * 0.8, 1.0);
      final upperSymbol = tx.symbol.toUpperCase();

      final symPainter = TextPainter(
        text: TextSpan(text: upperSymbol, style: baseStyle.merge(slot.symbolStyle)),
        textAlign: TextAlign.center,
        textDirection: TextDirection.ltr,
        textScaler: textScaler,
        maxLines: 1,
      )..layout(maxWidth: maxWidth);

      TextPainter? pctPainter;
      if (slot.showPercentage) {
        final value = widget.getPercentageValue(tx);
        final text = widget.getPercentageText(tx);
        final prefix = value >= CoreDecimal.zero ? '+' : '';
        final tabularStyle = baseStyle
            .merge(slot.percentStyle)
            .copyWith(fontFeatures: [...(slot.percentStyle.fontFeatures ?? []), const FontFeature.tabularFigures()]);
        pctPainter = TextPainter(
          text: TextSpan(text: '$prefix$text%', style: tabularStyle),
          textAlign: TextAlign.center,
          textDirection: TextDirection.ltr,
          textScaler: textScaler,
          maxLines: 1,
        )..layout(maxWidth: maxWidth);
      }

      final w = math.max(math.max(symPainter.width, pctPainter?.width ?? 0.0), 1.0);
      final h = math.max(symPainter.height + (pctPainter?.height ?? 0.0), 1.0);

      if (cursorX + w + pad > maxAtlasWidth && cursorX > pad) {
        cursorX = pad;
        cursorY += rowHeight + pad;
        rowHeight = 0.0;
      }

      packedPositions[slot.index] = Offset(cursorX, cursorY);
      items.add((slot, symPainter, pctPainter, w, h));

      cursorX += w + pad;
      usedWidth = math.max(usedWidth, cursorX);
      rowHeight = math.max(rowHeight, h);
    }

    if (items.isEmpty) return;

    final logicalAtlasW = math.max(usedWidth, 1.0);
    final logicalAtlasH = math.max(cursorY + rowHeight + pad, 1.0);

    final pixelW = math.max((logicalAtlasW * dpr).ceil(), 1);
    final pixelH = math.max((logicalAtlasH * dpr).ceil(), 1);
    final scaleX = pixelW / logicalAtlasW;
    final scaleY = pixelH / logicalAtlasH;

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.scale(scaleX, scaleY);

    final nextRects = <int, Rect>{};

    for (final (slot, symPainter, pctPainter, w, h) in items) {
      final pos = packedPositions[slot.index]!;
      symPainter.paint(canvas, Offset(pos.dx + (w - symPainter.width) * 0.5, pos.dy));
      if (pctPainter != null) {
        pctPainter.paint(canvas, Offset(pos.dx + (w - pctPainter.width) * 0.5, pos.dy + symPainter.height));
      }

      nextRects[slot.index] = Rect.fromLTWH(pos.dx * scaleX, pos.dy * scaleY, w * scaleX, h * scaleY);

      symPainter.dispose();
      pctPainter?.dispose();
    }

    final picture = recorder.endRecording();
    final image = await picture.toImage(pixelW, pixelH);
    picture.dispose();

    if (!mounted || gen != _atlasGeneration) {
      image.dispose();
      return;
    }

    for (final slot in widget.bubbles) {
      slot.atlasRect = nextRects[slot.index];
    }

    final old = _atlasImage;
    _atlasImage = image;
    old?.dispose();

    if (mounted) {
      setState(() {});
    }
  }

  void _processAtlas(double dpr, TextStyle baseStyle, TextScaler textScaler, {required bool animateChanges}) {
    if (widget.bubbles.isEmpty) {
      _atlasImage?.dispose();
      _atlasImage = null;
      _lastBatchHash = 0;
      _lastSignatures.clear();
      return;
    }

    int batchHash = 17;
    int activeCount = 0;

    for (final slot in widget.bubbles) {
      final tx = slot.tx;
      if (tx == null) continue;

      activeCount++;
      final idx = slot.index;
      final sym = tx.symbol.toUpperCase();
      final txt = widget.getPercentageText(tx);
      final sig = _getSignature(slot, tx, dpr);
      final prevSig = _lastSignatures[idx];

      batchHash = Object.hash(batchHash, idx, sig);

      if (prevSig != sig) {
        _prevSymbols[idx] = _currSymbols[idx] ?? sym;
        _currSymbols[idx] = sym;

        _prevTexts[idx] = _currTexts[idx] ?? txt;
        _currTexts[idx] = txt;

        _lastSignatures[idx] = sig;

        if (animateChanges && prevSig != null) {
          _setAnimating(idx);
        }
      }
    }

    if (_lastSignatures.length != activeCount) {
      final activeSet = <int>{
        for (final s in widget.bubbles)
          if (s.tx != null) s.index,
      };

      _lastSignatures.removeWhere((idx, _) => !activeSet.contains(idx));
      _currSymbols.removeWhere((idx, _) => !activeSet.contains(idx));
      _prevSymbols.removeWhere((idx, _) => !activeSet.contains(idx));
      _currTexts.removeWhere((idx, _) => !activeSet.contains(idx));
      _prevTexts.removeWhere((idx, _) => !activeSet.contains(idx));
    }

    if (batchHash == _lastBatchHash && _atlasImage != null) return;
    _lastBatchHash = batchHash;

    _rebuildAtlas(dpr, baseStyle, textScaler, ++_atlasGeneration);
  }

  void _setAnimating(int index) {
    _settleTimers[index]?.cancel();

    if (!_animatingNotifier.value.contains(index)) {
      _animatingNotifier.value = <int>{..._animatingNotifier.value, index};
    }

    _settleTimers[index] = Timer(const Duration(milliseconds: 380), () {
      _settleTimers.remove(index);
      if (!mounted) return;
      _prevSymbols[index] = _currSymbols[index] ?? '';
      _prevTexts[index] = _currTexts[index] ?? '';
      if (_animatingNotifier.value.contains(index)) {
        final next = <int>{..._animatingNotifier.value}..remove(index);
        _animatingNotifier.value = next;
      }
    });
  }

  void _setColors(ui.FragmentShader shader) {
    shader
      ..setFloat(5, AppTheme.green.r)
      ..setFloat(6, AppTheme.green.g)
      ..setFloat(7, AppTheme.green.b)
      ..setFloat(8, AppTheme.green.a)
      ..setFloat(9, AppTheme.red.r)
      ..setFloat(10, AppTheme.red.g)
      ..setFloat(11, AppTheme.red.b)
      ..setFloat(12, AppTheme.red.a)
      ..setFloat(13, AppTheme.background.r)
      ..setFloat(14, AppTheme.background.g)
      ..setFloat(15, AppTheme.background.b)
      ..setFloat(16, AppTheme.background.a);
  }
}

class _WatchboardsMarketsWidgetsBubblePainter extends CustomPainter {
  final ui.FragmentShader? shader;
  final List<WatchboardsMarketsWidgetsBubbleSlot> bubbles;
  final ui.Image? atlasImage;
  final double dpr;
  final ValueNotifier<int?> hoveredNotifier;
  final ValueNotifier<Set<int>> animatingNotifier;
  final ValueNotifier<double> timeNotifier;
  final ValueGetter<Offset?> pointerGetter;
  final List<double> motions;

  final Paint _shaderPaint = Paint();
  final Paint _atlasPaint = Paint()..filterQuality = FilterQuality.medium;
  final Float64List _offsetBuf = Float64List(2);
  final List<RSTransform> _transforms = <RSTransform>[];
  final List<Rect> _rects = <Rect>[];

  _WatchboardsMarketsWidgetsBubblePainter({
    required this.shader,
    required this.bubbles,
    required this.atlasImage,
    required this.dpr,
    required this.hoveredNotifier,
    required this.animatingNotifier,
    required this.timeNotifier,
    required this.pointerGetter,
    required this.motions,
  }) : super(repaint: timeNotifier);

  @override
  void paint(Canvas canvas, Size size) {
    if (bubbles.isEmpty || size.isEmpty) return;

    final t = timeNotifier.value;
    final ptr = pointerGetter();
    final activeShader = shader;

    if (activeShader != null) {
      final count = math.min(bubbles.length, 40);
      _shaderPaint.shader = activeShader;

      activeShader
        ..setFloat(0, size.width)
        ..setFloat(1, size.height)
        ..setFloat(2, t)
        ..setFloat(3, ptr?.dx ?? -1000.0)
        ..setFloat(4, ptr?.dy ?? -1000.0)
        ..setFloat(17, count.toDouble());

      double minX = double.infinity;
      double minY = double.infinity;
      double maxX = double.negativeInfinity;
      double maxY = double.negativeInfinity;

      for (int i = 0; i < count; i++) {
        final base = 18 + (i * 4);
        final slot = bubbles[i];
        final m = slot.index < motions.length ? motions[slot.index] : 1.0;
        final motionBucket = (m * 1000.0).round().clamp(0, 1000);
        final meta = slot.sign * ((slot.index * 400000.0) + (motionBucket * 350.0) + slot.safeFlip);

        activeShader
          ..setFloat(base, slot.x)
          ..setFloat(base + 1, slot.y)
          ..setFloat(base + 2, slot.effectiveRadius)
          ..setFloat(base + 3, meta);

        final reach = slot.effectiveRadius + 26;
        minX = math.min(minX, slot.x - reach);
        minY = math.min(minY, slot.y - reach);
        maxX = math.max(maxX, slot.x + reach);
        maxY = math.max(maxY, slot.y + reach);
      }

      final left = minX.clamp(0.0, size.width);
      final top = minY.clamp(0.0, size.height);
      final right = maxX.clamp(0.0, size.width);
      final bottom = maxY.clamp(0.0, size.height);

      if (right > left && bottom > top) {
        canvas.drawRect(Rect.fromLTRB(left, top, right, bottom), _shaderPaint);
      }
    }

    final activeImage = atlasImage;
    if (activeImage == null) return;

    final hoveredIdx = hoveredNotifier.value;
    final animatingSet = animatingNotifier.value;
    final invDpr = 1.0 / dpr;

    _transforms.clear();
    _rects.clear();

    for (int i = 0; i < bubbles.length; i++) {
      final slot = bubbles[i];
      if (slot.index == hoveredIdx || animatingSet.contains(slot.index)) continue;

      final src = slot.atlasRect;
      if (src == null) continue;

      slot.writeOffset(t, ptr, motions, _offsetBuf);
      final left = slot.x + _offsetBuf[0] - (src.width * invDpr * 0.5);
      final top = slot.y + _offsetBuf[1] - (src.height * invDpr * 0.5);

      _rects.add(src);
      _transforms.add(RSTransform(invDpr, 0.0, left, top));
    }

    if (_rects.isNotEmpty) {
      canvas.drawAtlas(activeImage, _transforms, _rects, null, null, null, _atlasPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _WatchboardsMarketsWidgetsBubblePainter oldDelegate) =>
      shader != oldDelegate.shader || bubbles != oldDelegate.bubbles || atlasImage != oldDelegate.atlasImage || dpr != oldDelegate.dpr;
}

class _WatchboardsMarketsWidgetsBubbleFlowDelegate extends FlowDelegate {
  final List<WatchboardsMarketsWidgetsBubbleSlot> bubbles;
  final ValueNotifier<double> timeNotifier;
  final ValueGetter<Offset?> pointerGetter;
  final List<double> motions;

  final Float64List _offsetBuf = Float64List(2);
  final Matrix4 _transform = Matrix4.identity();

  _WatchboardsMarketsWidgetsBubbleFlowDelegate({
    required this.bubbles,
    required this.timeNotifier,
    required this.pointerGetter,
    required this.motions,
  }) : super(repaint: timeNotifier);

  @override
  BoxConstraints getConstraintsForChild(int i, BoxConstraints constraints) {
    final d = bubbles[i].diameter;
    return BoxConstraints.tightFor(width: d, height: d);
  }

  @override
  bool shouldRelayout(covariant _WatchboardsMarketsWidgetsBubbleFlowDelegate oldDelegate) => bubbles != oldDelegate.bubbles;

  @override
  void paintChildren(FlowPaintingContext context) {
    final t = timeNotifier.value;
    final ptr = pointerGetter();
    final count = context.childCount;

    for (int i = 0; i < count; i++) {
      final slot = bubbles[i];
      final halfD = slot.diameter * 0.5;
      slot.writeOffset(t, ptr, motions, _offsetBuf);

      _transform.setTranslationRaw((slot.x - halfD) + _offsetBuf[0], (slot.y - halfD) + _offsetBuf[1], 0.0);
      context.paintChild(i, transform: _transform);
    }
  }

  @override
  bool shouldRepaint(covariant _WatchboardsMarketsWidgetsBubbleFlowDelegate oldDelegate) => bubbles != oldDelegate.bubbles;
}
