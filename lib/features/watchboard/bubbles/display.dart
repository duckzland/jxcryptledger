import 'dart:async';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../../../app/shaders.dart';
import '../../../../app/theme.dart';
import '../../../../widgets/numbers/flow.dart';
import '../../../../widgets/text/flow.dart';
import 'atlas.dart';
import 'delegate.dart';
import 'model.dart';
import 'painter.dart';

class BubblesDisplay extends StatefulWidget {
  final List<BubblesModel> bubbles;
  final List<double> motions;

  final ValueNotifier<double> timeNotifier;
  final ValueNotifier<int?> hoveredNotifier;
  final ValueGetter<Offset?> pointerGetter;

  const BubblesDisplay({
    super.key,
    required this.bubbles,
    required this.timeNotifier,
    required this.hoveredNotifier,
    required this.pointerGetter,
    required this.motions,
  });

  @override
  State<BubblesDisplay> createState() => _BubblesDisplayState();
}

class _BubblesDisplayState extends State<BubblesDisplay> {
  late final BubblesAtlas _symbolAtlas;
  late final BubblesAtlas _percentAtlas;

  final Duration _flowDuration = const Duration(milliseconds: 350);
  final Duration _settleDuration = const Duration(milliseconds: 380);

  final ValueNotifier<Set<int>> _animatingNotifier = ValueNotifier<Set<int>>(<int>{});
  final Map<int, Timer> _timers = <int, Timer>{};

  TextStyle? _lastBaseTextStyle;
  TextScaler? _lastTextScaler;
  ui.FragmentShader? _shader;
  double _lastDpr = 0.0;

  @override
  void initState() {
    super.initState();

    _symbolAtlas = BubblesAtlas(onUpdated: _onAtlasUpdated);
    _percentAtlas = BubblesAtlas(onUpdated: _onAtlasUpdated);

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
      _symbolAtlas.reset();
      _percentAtlas.reset();
      _syncAtlases(dpr, baseStyle, textScaler, animate: false);
    }
  }

  @override
  void didUpdateWidget(covariant BubblesDisplay oldWidget) {
    super.didUpdateWidget(oldWidget);
    final dpr = _lastDpr > 0 ? _lastDpr : MediaQuery.devicePixelRatioOf(context);
    final baseStyle = _lastBaseTextStyle ?? DefaultTextStyle.of(context).style;
    final textScaler = _lastTextScaler ?? MediaQuery.textScalerOf(context);
    _syncAtlases(dpr, baseStyle, textScaler, animate: true);
  }

  @override
  void dispose() {
    for (final t in _timers.values) {
      t.cancel();
    }
    _timers.clear();
    _symbolAtlas.dispose();
    _percentAtlas.dispose();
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
              painter: BubblesPainter(
                shader: shader,
                bubbles: widget.bubbles,
                symbolAtlas: _symbolAtlas,
                percentAtlas: _percentAtlas,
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

                final activeSlots = <BubblesModel>[];
                for (final s in widget.bubbles) {
                  if (!s.isEmpty && (s.index == hoveredIdx || animatingSet.contains(s.index))) {
                    activeSlots.add(s);
                  }
                }

                if (activeSlots.isEmpty) return const SizedBox.shrink();

                return Flow(
                  delegate: BubblesFlowDelegate(
                    bubbles: activeSlots,
                    timeNotifier: widget.timeNotifier,
                    pointerGetter: widget.pointerGetter,
                    motions: widget.motions,
                  ),
                  children: activeSlots.map((slot) {
                    final idx = slot.index;
                    final isAnimating = animatingSet.contains(idx);
                    final canSelect = hoveredIdx == idx;

                    return SizedBox(
                      key: ValueKey(idx),
                      width: slot.diameter,
                      height: slot.diameter,
                      child: Padding(
                        padding: EdgeInsets.symmetric(horizontal: slot.horizontalPadding),
                        child: Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              WidgetsTextFlow(
                                begin: isAnimating ? slot.oldSymbol : slot.symbol,
                                end: slot.symbol,
                                duration: _flowDuration,
                                style: _symbolStyle(slot),
                                selectable: canSelect,
                              ),
                              if (slot.showPercentage)
                                WidgetsNumbersFlow(
                                  begin: isAnimating ? slot.oldRate : slot.rate,
                                  prefix: slot.ratePrefix,
                                  end: slot.rate,
                                  suffix: '%',
                                  duration: _flowDuration,
                                  style: _percentStyle(slot),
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

  TextStyle _symbolStyle(BubblesModel slot) =>
      TextStyle(color: AppTheme.text, fontSize: slot.symbolFontSize, fontWeight: FontWeight.w600, height: 1);

  TextStyle _percentStyle(BubblesModel slot) => TextStyle(
    color: AppTheme.text,
    fontSize: slot.percentFontSize,
    fontWeight: FontWeight.w400,
    fontFeatures: const [FontFeature.tabularFigures()],
  );

  void _onAtlasUpdated() {
    if (mounted) setState(() {});
  }

  void _syncAtlases(double dpr, TextStyle baseStyle, TextScaler textScaler, {required bool animate}) {
    final symbolEntries = <BubblesAtlasEntry>[];
    final percentEntries = <BubblesAtlasEntry>[];

    for (final slot in widget.bubbles) {
      if (slot.isEmpty) continue;

      symbolEntries.add((id: slot.index, text: slot.symbol, style: baseStyle.merge(_symbolStyle(slot)), maxWidth: slot.textMaxWidth));

      if (slot.showPercentage) {
        percentEntries.add((
          id: slot.index,
          text: slot.formattedRate,
          style: baseStyle.merge(_percentStyle(slot)),
          maxWidth: slot.textMaxWidth,
        ));
      }

      if (slot.consumeChanged()) {
        if (animate) {
          _startAnimating(slot);
        } else {
          slot.settle();
        }
      }
    }

    _symbolAtlas.sync(symbolEntries, dpr, textScaler);
    _percentAtlas.sync(percentEntries, dpr, textScaler);
  }

  void _startAnimating(BubblesModel slot) {
    final index = slot.index;
    _timers[index]?.cancel();
    _animatingNotifier.value = <int>{..._animatingNotifier.value, index};

    _timers[index] = Timer(_settleDuration, () {
      _timers.remove(index);
      if (!mounted) return;
      slot.settle();
      if (_animatingNotifier.value.contains(index)) {
        _animatingNotifier.value = <int>{..._animatingNotifier.value}..remove(index);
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
