import 'dart:async';
import 'dart:math';

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/content.dart';
import '../../../app/theme.dart';
import '../../../core/decimal.dart';
import '../../../core/locator.dart';
import '../../../mixins/action_bar.dart';
import '../../../mixins/state.dart';
import '../../../widgets/separator.dart';
import '../markets/controller.dart';
import '../markets/mixins/filterable.dart';
import '../markets/model.dart';
import '../markets/widgets/bubble.dart';
import '../markets/widgets/notice.dart';

class _BubbleSlot {
  final int index;
  double x;
  double y;
  double radius;
  double diameter;
  double drift;
  bool showPercentage;
  TextStyle symbolStyle;
  TextStyle percentStyle;
  final double phase;
  final double speed;
  MarketsModel? tx;
  bool? lastPositive;
  double flipTime;

  _BubbleSlot({required this.index, required this.x, required this.y, required this.radius, required this.phase, required this.speed})
    : diameter = radius * 2,
      drift = (radius * 0.075).clamp(2.5, 7.0),
      showPercentage = radius > 30.0,
      symbolStyle = TextStyle(color: AppTheme.text, fontSize: (radius * 0.36).clamp(8.0, 50.0), fontWeight: FontWeight.w600, height: 1),
      percentStyle = TextStyle(color: AppTheme.text, fontSize: (radius * 0.28).clamp(8.0, 16.0), fontWeight: FontWeight.w400),
      flipTime = -10.0;
}

class WatchboardScreensBubble extends StatefulWidget {
  final Widget screenNavigation;
  const WatchboardScreensBubble({super.key, required this.screenNavigation});

  @override
  State<WatchboardScreensBubble> createState() => _WatchboardScreensBubbleState();
}

class _WatchboardScreensBubbleState extends State<WatchboardScreensBubble>
    with MixinsState, MixinsActionBar<WatchboardScreensBubble>, WatchboardMarketsMixinsFilterable<WatchboardScreensBubble> {
  static const _tickInterval = Duration(milliseconds: 90);
  static const _contentPadding = EdgeInsets.all(16);
  static const _maxSlots = 40;
  static const _goldenRatio = 1.618033988749895;

  List<MarketsModel> txs = const [];
  final List<MarketsModel> _sortBuffer = <MarketsModel>[];
  List<_BubbleSlot> bubbles = const [];
  final List<_BubbleSlot> slots = <_BubbleSlot>[];
  List<LavaBubbleNode> _nodes = const [];

  Size _lastSize = Size.zero;
  Size _currentSize = Size.zero;

  final ValueNotifier<double> _lavaTime = ValueNotifier<double>(0.0);
  final ValueNotifier<Offset?> _pointerPos = ValueNotifier<Offset?>(null);
  final ValueNotifier<int?> _hoveredNotifier = ValueNotifier<int?>(null);
  final List<double> _motions = List<double>.filled(_maxSlots, 1.0);
  late final ValueNotifier<List<double>> _motionNotifier = ValueNotifier<List<double>>(_motions);
  int? _hoveredIndex;
  Offset? _targetPointer;
  Offset? _smoothedPointer;
  final Stopwatch _lavaWatch = Stopwatch();
  Timer? _lavaTimer;

  MarketsController get _controller => CoreLocator.get<MarketsController>();

  @override
  String get marketFilterableKey => "px-group-bubbles";

  @override
  void initState() {
    super.initState();
    _controller.addListener(onMarketChange);
    _processTxs();
    _lavaWatch.start();
    _lavaTimer = Timer.periodic(_tickInterval, (_) {
      if (!mounted || !TickerMode.valuesOf(context).enabled) return;
      _lavaTime.value = _lavaWatch.elapsedMilliseconds / 1000.0;

      final target = _targetPointer;
      if (target == null) {
        if (_smoothedPointer != null) {
          _smoothedPointer = null;
          _pointerPos.value = null;
        }
      } else {
        final current = _smoothedPointer ?? target;
        final next = Offset.lerp(current, target, 0.35);
        if (next != _smoothedPointer) {
          _smoothedPointer = next;
          _pointerPos.value = next;
        }
      }

      bool changed = false;
      for (int i = 0; i < _motions.length; i++) {
        final goal = _hoveredIndex == i ? 0.0 : 1.0;
        final cur = _motions[i];
        final diff = goal - cur;
        if (diff.abs() > 0.005) {
          _motions[i] = cur + diff * (goal == 0.0 ? 0.28 : 0.18);
          changed = true;
        } else if (cur != goal) {
          _motions[i] = goal;
          changed = true;
        }
      }
      if (changed) {
        // ignore: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
        _motionNotifier.notifyListeners();
      }
    });
  }

  @override
  void dispose() {
    _lavaTimer?.cancel();
    _lavaWatch.stop();
    _lavaTime.dispose();
    _pointerPos.dispose();
    _hoveredNotifier.dispose();
    _motionNotifier.dispose();
    _controller.removeListener(onMarketChange);
    super.dispose();
  }

  void _updateHover(PointerHoverEvent event) {
    final ps = event.localPosition;
    _targetPointer = ps;
    int? hit;
    for (int i = 0; i < bubbles.length; i++) {
      final sx = bubbles[i];
      if (!sx.showPercentage) break;
      final dx = ps.dx - sx.x;
      final dy = ps.dy - sx.y;
      final r = sx.diameter * 0.5;
      if ((dx * dx + dy * dy) <= (r * r)) {
        hit = sx.index;
        break;
      }
    }
    if (_hoveredIndex != hit) {
      _hoveredIndex = hit;
      _hoveredNotifier.value = hit;
    }
  }

  @override
  void marketFilterableOnPriceFiltering(int value) => onMarketChange();

  @override
  void marketFilterableOnPercentFiltering(int value) => onMarketChange();

  @override
  Widget actionbarLeftAction() {
    List<Widget> navigation = [widget.screenNavigation];
    if (_controller.isNotEmpty()) {
      navigation = [widget.screenNavigation, const WidgetsSeparator(), marketFilterableRankFilters(), marketFilterablePercentFilters()];
    }
    return Row(mainAxisSize: MainAxisSize.min, spacing: 10, children: navigation);
  }

  @override
  Widget build(BuildContext context) {
    actionbarRegister("Crypto Bubbles");

    if (_controller.isEmpty()) {
      return WatchboardsMarketsWidgetsNotice(callback: () => setState(() {}));
    }

    return AppContent(
      padding: _contentPadding,
      spacing: 10,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            _currentSize = Size(constraints.maxWidth, constraints.maxHeight);

            if (_lastSize != _currentSize) {
              _generateSlots(_currentSize);
              _lastSize = _currentSize;
              _assignBubbles();
            }

            return MouseRegion(
              opaque: false,
              onHover: _updateHover,
              onExit: (_) {
                _targetPointer = null;
                if (_hoveredIndex != null) {
                  _hoveredIndex = null;
                  _hoveredNotifier.value = null;
                }
              },
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Positioned.fill(
                    child: WatchboardsMarketsWidgetsBubbleBackground(
                      nodes: _nodes,
                      timeNotifier: _lavaTime,
                      pointerNotifier: _pointerPos,
                      motionNotifier: _motionNotifier,
                    ),
                  ),
                  ValueListenableBuilder<int?>(
                    valueListenable: _hoveredNotifier,
                    builder: (context, hoveredIdx, _) {
                      return Flow(
                        delegate: _BubbleLabelsFlowDelegate(
                          bubbles: bubbles,
                          lavaTime: _lavaTime,
                          pointerNotifier: _pointerPos,
                          motions: _motions,
                        ),
                        children: bubbles.map((slot) {
                          final tx = slot.tx!;
                          return WatchboardsMarketsWidgetsBubble(
                            key: ObjectKey(slot),
                            tx: tx,
                            diameter: slot.diameter,
                            showPercentage: slot.showPercentage,
                            isHovered: slot.showPercentage && hoveredIdx == slot.index,
                            symbolStyle: slot.symbolStyle,
                            percentStyle: slot.percentStyle,
                            value: marketFilterableGetPercentageValue(tx),
                            text: marketFilterableGetPercentageText(tx),
                          );
                        }).toList(),
                      );
                    },
                  ),
                ],
              ),
            );
          },
        ),
      ],
    );
  }

  double _round2(double v) => (v * 100.0).roundToDouble() * 0.01;

  void _generateSlots(Size currentSize) {
    if (txs.isEmpty || currentSize == Size.zero) return;

    double maxRadius = 150.0;
    double minRadius = 24.0;
    double margin = 6.0;
    int maxSlot = _maxSlots;

    if (currentSize.width < 1200) {
      maxRadius = 110.0;
      minRadius = 20.0;
      margin = 5.0;
      maxSlot = 40;
    }

    if (currentSize.width < 800) {
      maxRadius = 90.0;
      minRadius = 20.0;
      margin = 4.0;
      maxSlot = 35;
    }

    if (currentSize.width < 560) {
      maxRadius = 65.0;
      minRadius = 16.0;
      margin = 4.0;
      maxSlot = 25;
    }

    if (maxRadius > currentSize.width) maxRadius = currentSize.width / 2;
    if (maxRadius > currentSize.height) maxRadius = currentSize.height / 2;

    double angle = 0.0;
    const double ratio = (1 + 2.23606797749979) / 2;

    slots.clear();

    for (int i = 0; i < maxSlot; i++) {
      double radius = minRadius;

      if (i == 0) {
        radius = maxRadius;
      } else if (i == 1) {
        radius = maxRadius * 0.90;
      } else if (i == 2) {
        radius = maxRadius * 0.80;
      } else if (i == 3) {
        radius = maxRadius * 0.73;
      } else if (i >= 4 && i <= 9) {
        radius = maxRadius * (0.66 - ((i - 4) * 0.03));
      } else if (i >= 10 && i <= 34) {
        radius = maxRadius * (0.46 - ((i - 10) * 0.015));
      }

      radius = radius.clamp(minRadius, maxRadius);

      final rDist = sqrt(i) * (maxRadius * 0.6);
      angle += ratio * 2 * pi;

      final startX = (currentSize.width / 2) + cos(angle) * rDist;
      final startY = (currentSize.height / 2) + sin(angle) * rDist;

      slots.add(
        _BubbleSlot(
          index: i,
          radius: radius,
          x: startX.clamp(radius, (currentSize.width - radius).clamp(radius, currentSize.width)),
          y: startY.clamp(radius, (currentSize.height - radius).clamp(radius, currentSize.height)),
          phase: i * _goldenRatio,
          speed: 0.85 + (i % 5) * 0.12,
        ),
      );
    }

    const double gravityForce = 0.35;
    const int relaxationIterations = 90;
    final centerX = currentSize.width / 2;
    final centerY = currentSize.height / 2;

    for (int pass = 0; pass < relaxationIterations; pass++) {
      for (final b in slots) {
        final dx = centerX - b.x;
        final dy = centerY - b.y;
        final dist = sqrt(dx * dx + dy * dy);

        if (dist > 1.0) {
          b.x += (dx / dist) * gravityForce;
          b.y += (dy / dist) * gravityForce;
        }

        if (b.x - b.radius < 0) b.x = b.radius;
        if (b.x + b.radius > currentSize.width) b.x = currentSize.width - b.radius;
        if (b.y - b.radius < 0) b.y = b.radius;
        if (b.y + b.radius > currentSize.height) b.y = currentSize.height - b.radius;
      }

      for (int i = 0; i < slots.length; i++) {
        for (int j = i + 1; j < slots.length; j++) {
          final b1 = slots[i];
          final b2 = slots[j];

          final dx = b2.x - b1.x;
          final dy = b2.y - b1.y;
          final distance = sqrt(dx * dx + dy * dy);
          final minDist = b1.radius + b2.radius + margin;

          if (distance < minDist) {
            final overlap = minDist - distance;
            final nx = distance == 0 ? 1.0 : dx / distance;
            final ny = distance == 0 ? 0.0 : dy / distance;

            b1.x -= nx * overlap * 0.5;
            b1.y -= ny * overlap * 0.5;
            b2.x += nx * overlap * 0.5;
            b2.y += ny * overlap * 0.5;
          }
        }
      }
    }

    for (final slot in slots) {
      final r = _round2(slot.radius);
      final fontSizeSymbol = (r * 0.36).clamp(8.0, 50.0);
      final fontSizePercent = (r * 0.28).clamp(8.0, 16.0);

      slot.radius = r;
      slot.x = _round2(slot.x);
      slot.y = _round2(slot.y);
      slot.showPercentage = r > 30.0;
      slot.symbolStyle = TextStyle(color: AppTheme.text, fontSize: fontSizeSymbol, fontWeight: FontWeight.w600, height: 1);
      slot.percentStyle = TextStyle(color: AppTheme.text, fontSize: fontSizePercent, fontWeight: FontWeight.w400);
      slot.diameter = r * 2;
      slot.drift = (r * 0.075).clamp(2.5, 7.0);
    }
  }

  void _assignBubbles() {
    if (txs.isEmpty || slots.isEmpty) return;

    _sortBuffer
      ..clear()
      ..addAll(txs)
      ..sort((a, b) => marketFilterableGetPercentageValue(b).abs().compareTo(marketFilterableGetPercentageValue(a).abs()));

    final activeCount = min(_sortBuffer.length, slots.length);
    final nextBubbles = <_BubbleSlot>[];
    final nextNodes = <LavaBubbleNode>[];

    for (int i = 0; i < activeCount; i++) {
      final slot = slots[i];
      final nextTx = _sortBuffer[i];
      final val = marketFilterableGetPercentageValue(nextTx);
      final nextPositive = val >= CoreDecimal.zero;

      if (slot.lastPositive != null && slot.lastPositive != nextPositive) {
        slot.flipTime = _lavaTime.value;
      }

      final extra = WatchboardsMarketsWidgetsBubble.calcExtraRadius(val);
      final effectiveRadius = (slot.radius + extra * 0.5).clamp(12.0, 200.0);

      slot.lastPositive = nextPositive;
      slot.tx = nextTx;
      slot.diameter = _round2(effectiveRadius * 2);
      slot.drift = (effectiveRadius * 0.075).clamp(2.5, 7.0);
      nextBubbles.add(slot);

      nextNodes.add(
        LavaBubbleNode(
          slotIndex: slot.index,
          x: slot.x,
          y: slot.y,
          radius: effectiveRadius,
          isPositive: nextPositive,
          flipTime: slot.flipTime,
        ),
      );
    }

    bubbles = nextBubbles;
    _nodes = nextNodes;
  }

  void onMarketChange() {
    if (_controller.isBothEqualGroup(txs, _controller.items)) {
      return;
    }

    setState(() {
      _processTxs();
    });
  }

  void _processTxs() {
    final nonStable = _controller.items.where((m) => !m.isStableCoin).toList();
    txs = marketFilterableFilter(nonStable);
    _assignBubbles();
  }
}

class _BubbleLabelsFlowDelegate extends FlowDelegate {
  final List<_BubbleSlot> bubbles;
  final ValueNotifier<double> lavaTime;
  final ValueNotifier<Offset?> pointerNotifier;
  final List<double> motions;

  static const _repelRadius = 150.0;
  static const _repelRadiusSq = _repelRadius * _repelRadius;

  _BubbleLabelsFlowDelegate({required this.bubbles, required this.lavaTime, required this.pointerNotifier, required this.motions})
    : super(repaint: lavaTime);

  @override
  BoxConstraints getConstraintsForChild(int i, BoxConstraints constraints) {
    final d = bubbles[i].diameter;
    return BoxConstraints.tightFor(width: d, height: d);
  }

  @override
  bool shouldRelayout(covariant _BubbleLabelsFlowDelegate oldDelegate) => bubbles != oldDelegate.bubbles;

  @override
  void paintChildren(FlowPaintingContext context) {
    final t = lavaTime.value;
    final ptr = pointerNotifier.value;
    final count = context.childCount;

    for (int i = 0; i < count; i++) {
      final slot = bubbles[i];
      final slotIndex = slot.index;
      final halfD = slot.diameter * 0.5;
      final motion = slotIndex < motions.length ? motions[slotIndex] : 1.0;

      double dx = 0.0;
      double dy = 0.0;

      if (motion > 0.001) {
        dx = sin(t * slot.speed + slot.phase) * slot.drift * motion;
        dy = cos(t * slot.speed * 0.78 + slot.phase) * slot.drift * motion;

        if (ptr != null) {
          final bx = slot.x + dx;
          final by = slot.y + dy;
          final pdx = bx - ptr.dx;
          final pdy = by - ptr.dy;
          final distSq = pdx * pdx + pdy * pdy;
          if (distSq < _repelRadiusSq && distSq > 0.0001) {
            final dist = sqrt(distSq);
            final push = 1.0 - (dist / _repelRadius);
            final strength = push * push * 10.0 * motion;
            dx += (pdx / dist) * strength;
            dy += (pdy / dist) * strength;
          }
        }
      }

      context.paintChild(i, transform: Matrix4.translationValues((slot.x - halfD) + dx, (slot.y - halfD) + dy, 0.0));
    }
  }

  @override
  bool shouldRepaint(covariant _BubbleLabelsFlowDelegate oldDelegate) => bubbles != oldDelegate.bubbles;
}
