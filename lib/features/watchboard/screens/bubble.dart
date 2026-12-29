import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../../app/content.dart';
import '../../../app/theme.dart';
import '../../../core/decimal.dart';
import '../../../core/locator.dart';
import '../../../mixins/action_bar.dart';
import '../../../mixins/state.dart';
import '../../../widgets/backgrounds/lava_bubbles.dart';
import '../../../widgets/separator.dart';
import '../markets/controller.dart';
import '../markets/mixins/filterable.dart';
import '../markets/model.dart';
import '../markets/widgets/bubble.dart';
import '../markets/widgets/notice.dart';

class WatchboardScreensBubble extends StatefulWidget {
  final Widget screenNavigation;
  const WatchboardScreensBubble({super.key, required this.screenNavigation});

  @override
  State<WatchboardScreensBubble> createState() => _WatchboardScreensBubbleState();
}

class _WatchboardScreensBubbleState extends State<WatchboardScreensBubble>
    with MixinsState, MixinsActionBar<WatchboardScreensBubble>, WatchboardMarketsMixinsFilterable<WatchboardScreensBubble> {
  static const _tickInterval = Duration(milliseconds: 42);
  static const _contentPadding = EdgeInsets.all(16);
  static const _maxSlots = 40;
  static const _goldenRatio = 1.618033988749895;

  late List<MarketsModel> txs;
  final List<MarketsModel> _sortBuffer = <MarketsModel>[];
  List<Map<String, dynamic>> bubbles = [];
  List<Map<String, dynamic>> slots = [];
  List<LavaBubbleNode> _nodes = const [];

  Size _lastSize = Size.zero;
  Size _currentSize = Size.zero;

  final ValueNotifier<double> _lavaTime = ValueNotifier<double>(0.0);
  final ValueNotifier<Offset?> _pointerPos = ValueNotifier<Offset?>(null);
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
        final next = Offset.lerp(current, target, 0.22);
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
          _motions[i] = cur + diff * (goal == 0.0 ? 0.14 : 0.09);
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
    _motionNotifier.dispose();
    _controller.removeListener(onMarketChange);
    super.dispose();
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
              _generateSlots(_currentSize, _lastSize);
              _lastSize = _currentSize;
              _assignBubbles();
            }

            return MouseRegion(
              opaque: false,
              onHover: (event) => _targetPointer = event.localPosition,
              onExit: (_) {
                _targetPointer = null;
                _hoveredIndex = null;
              },
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Positioned.fill(
                    child: WidgetsBackgroundsLavaBubbles(
                      nodes: _nodes,
                      timeNotifier: _lavaTime,
                      pointerNotifier: _pointerPos,
                      motionNotifier: _motionNotifier,
                    ),
                  ),
                  ...bubbles.map((item) {
                    final tx = item['tx'] as MarketsModel;
                    final idx = item['index'] as int;
                    return WatchboardsMarketsWidgetsBubble(
                      key: ObjectKey(item),
                      slotIndex: idx,
                      lavaTime: _lavaTime,
                      pointerNotifier: _pointerPos,
                      motionNotifier: _motionNotifier,
                      onHoverChanged: (hovered) {
                        if (hovered != null) {
                          _hoveredIndex = hovered;
                        } else if (_hoveredIndex == idx) {
                          _hoveredIndex = null;
                        }
                      },
                      tx: tx,
                      x: item['x'] as double,
                      y: item['y'] as double,
                      radius: item['radius'] as double,
                      showPercentage: item['showPercentage'] as bool,
                      symbolStyle: item['symbolStyle'] as TextStyle,
                      percentStyle: item['percentStyle'] as TextStyle,
                      phase: item['phase'] as double,
                      speed: item['speed'] as double,
                      value: marketFilterableGetPercentageValue(tx),
                      text: marketFilterableGetPercentageText(tx),
                    );
                  }),
                ],
              ),
            );
          },
        ),
      ],
    );
  }

  static double _round2(double v) => (v * 100.0).roundToDouble() * 0.01;

  void _generateSlots(Size currentSize, Size oldSize) {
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

      double rDist = sqrt(i) * (maxRadius * 0.6);
      angle += ratio * 2 * pi;

      double startX = (currentSize.width / 2) + cos(angle) * rDist;
      double startY = (currentSize.height / 2) + sin(angle) * rDist;

      slots.add({
        'index': i,
        'uuid': i.toString(),
        'radius': radius,
        'x': startX.clamp(radius, (currentSize.width - radius).clamp(radius, currentSize.width)),
        'y': startY.clamp(radius, (currentSize.height - radius).clamp(radius, currentSize.height)),
      });
    }

    const double gravityForce = 0.35;
    const int relaxationIterations = 90;
    final double centerX = currentSize.width / 2;
    final double centerY = currentSize.height / 2;

    for (int pass = 0; pass < relaxationIterations; pass++) {
      for (var b in slots) {
        final double bX = b['x'] as double;
        final double bY = b['y'] as double;
        final double bRadius = b['radius'] as double;

        double dx = centerX - bX;
        double dy = centerY - bY;
        double dist = sqrt(dx * dx + dy * dy);

        if (dist > 1.0) {
          b['x'] = bX + (dx / dist) * gravityForce;
          b['y'] = bY + (dy / dist) * gravityForce;
        }

        if ((b['x'] as double) - bRadius < 0) b['x'] = bRadius;
        if ((b['x'] as double) + bRadius > currentSize.width) b['x'] = currentSize.width - bRadius;
        if ((b['y'] as double) - bRadius < 0) b['y'] = bRadius;
        if ((b['y'] as double) + bRadius > currentSize.height) b['y'] = currentSize.height - bRadius;
      }

      for (int i = 0; i < slots.length; i++) {
        for (int j = i + 1; j < slots.length; j++) {
          final b1 = slots[i];
          final b2 = slots[j];

          final double b1X = b1['x'] as double;
          final double b1Y = b1['y'] as double;
          final double b1R = b1['radius'] as double;

          final double b2X = b2['x'] as double;
          final double b2Y = b2['y'] as double;
          final double b2R = b2['radius'] as double;

          double dx = b2X - b1X;
          double dy = b2Y - b1Y;
          double distance = sqrt(dx * dx + dy * dy);
          double minDist = b1R + b2R + margin;

          if (distance < minDist) {
            double overlap = minDist - distance;
            double nx = distance == 0 ? 1.0 : dx / distance;
            double ny = distance == 0 ? 0.0 : dy / distance;

            b1['x'] = b1X - nx * overlap * 0.5;
            b1['y'] = b1Y - ny * overlap * 0.5;
            b2['x'] = b2X + nx * overlap * 0.5;
            b2['y'] = b2Y + ny * overlap * 0.5;
          }
        }
      }
    }

    for (final item in slots) {
      final idx = item['index'] as int;
      final r = _round2(item['radius'] as double);
      final fontSizeSymbol = (r * 0.36).clamp(8.0, 50.0);
      final fontSizePercent = (r * 0.28).clamp(8.0, 16.0);

      item['radius'] = r;
      item['x'] = _round2(item['x'] as double);
      item['y'] = _round2(item['y'] as double);
      item['showPercentage'] = r > 30.0;
      item['symbolStyle'] = TextStyle(color: AppTheme.text, fontSize: fontSizeSymbol, fontWeight: FontWeight.w600, height: 1);
      item['percentStyle'] = TextStyle(color: AppTheme.text, fontSize: fontSizePercent, fontWeight: FontWeight.w400);
      item['phase'] = idx * _goldenRatio;
      item['speed'] = 0.85 + (idx % 5) * 0.12;
    }
  }

  void _assignBubbles() {
    if (txs.isEmpty || slots.isEmpty) return;

    _sortBuffer
      ..clear()
      ..addAll(txs)
      ..sort((a, b) => marketFilterableGetPercentageValue(b).abs().compareTo(marketFilterableGetPercentageValue(a).abs()));

    final activeCount = min(_sortBuffer.length, slots.length);
    bubbles.clear();
    final nextNodes = <LavaBubbleNode>[];

    for (int i = 0; i < activeCount; i++) {
      final slot = slots[i];
      final nextTx = _sortBuffer[i];
      final val = marketFilterableGetPercentageValue(nextTx);
      final nextPositive = val >= CoreDecimal.zero;
      final lastPositive = slot['lastPositive'] as bool?;

      if (lastPositive != null && lastPositive != nextPositive) {
        slot['flipTime'] = _lavaTime.value;
      }

      slot['lastPositive'] = nextPositive;
      slot['tx'] = nextTx;
      bubbles.add(slot);

      final baseRadius = slot['radius'] as double;
      final extra = WatchboardsMarketsWidgetsBubble.calcExtraRadius(val);
      nextNodes.add(
        LavaBubbleNode(
          x: slot['x'] as double,
          y: slot['y'] as double,
          radius: (baseRadius + extra * 0.5).clamp(12.0, 200.0),
          isPositive: nextPositive,
          flipTime: (slot['flipTime'] as double?) ?? -10.0,
        ),
      );
    }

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
    txs = [..._controller.items];
    txs = txs.where((m) => !m.isStableCoin).toList();
    txs = marketFilterableFilter(txs);
    txs.sort((a, b) => a.rank.compareTo(b.rank));

    _assignBubbles();
  }
}
