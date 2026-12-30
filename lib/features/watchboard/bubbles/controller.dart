import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import 'constants.dart';
import 'model.dart';

typedef BubbleInput = ({String symbol, String rate, double absValue, bool isPositive});

class BubblesController {
  final Float64List motions = Float64List(BubblePreset.xl.slots.length)..fillRange(0, BubblePreset.xl.slots.length, 1.0);
  final ValueNotifier<double> timeNotifier = ValueNotifier<double>(0.0);
  final ValueNotifier<int?> hoveredNotifier = ValueNotifier<int?>(null);

  final List<BubblesModel> _slots = <BubblesModel>[];
  final List<BubbleInput> _sortBuffer = <BubbleInput>[];

  late final Ticker _ticker;

  List<BubblesModel> _bubbles = const [];
  List<BubbleInput> _inputs = const [];

  Offset? _targetPointer;
  Offset? _smoothedPointer;
  Size _lastSize = Size.zero;
  BubblePreset? _lastPreset;
  int? _hoveredIndex;
  bool _motionsDirty = false;
  Duration _lastElapsed = Duration.zero;

  BubblesController(TickerProvider vsync) {
    _ticker = vsync.createTicker(_onTick);
  }

  List<BubblesModel> get bubbles => _bubbles;

  Offset? get smoothedPointer => _smoothedPointer;

  void updateLayout(Size size) {
    if (_lastSize == size || size == Size.zero) return;
    _lastSize = size;
    _generateSlots(size);
    _assignBubbles();
  }

  void updateInputs(List<BubbleInput> items) {
    _inputs = items;
    _assignBubbles();
  }

  void updatePointer(Offset localPosition) {
    _targetPointer = localPosition;
    _setHovered(_hitTest(localPosition));
  }

  void clearPointer() {
    _targetPointer = null;
    _setHovered(null);
  }

  void dispose() {
    _ticker.dispose();
    timeNotifier.dispose();
    hoveredNotifier.dispose();
  }

  void _onTick(Duration elapsed) {
    final dt = ((elapsed - _lastElapsed).inMicroseconds * 0.000001).clamp(0.0, 0.05);
    _lastElapsed = elapsed;

    if (dt <= 0) return;

    _stepPointer(dt);
    if (_motionsDirty) _stepMotions(dt);

    timeNotifier.value = (timeNotifier.value + dt) % 300.0;
  }

  void _stepPointer(double dt) {
    final target = _targetPointer;
    if (target == null) {
      _smoothedPointer = null;
      return;
    }

    final alpha = 1.0 - math.exp(-dt * 12.0);
    _smoothedPointer = Offset.lerp(_smoothedPointer ?? target, target, alpha);
  }

  void _stepMotions(double dt) {
    final hoverInAlpha = 1.0 - math.exp(-dt * 10.0);
    final hoverOutAlpha = 1.0 - math.exp(-dt * 6.0);
    final activeCount = _bubbles.length;
    bool stillMoving = false;

    for (int i = 0; i < activeCount; i++) {
      final goal = _hoveredIndex == i ? 0.0 : 1.0;
      final cur = motions[i];
      final diff = goal - cur;

      if (diff.abs() > 0.001) {
        final alpha = goal == 0.0 ? hoverInAlpha : hoverOutAlpha;
        motions[i] = cur + diff * alpha;
        stillMoving = true;
      } else if (cur != goal) {
        motions[i] = goal;
      }
    }

    _motionsDirty = stillMoving;
  }

  int? _hitTest(Offset position) {
    for (int i = 0; i < _bubbles.length; i++) {
      final slot = _bubbles[i];
      final dx = position.dx - slot.x;
      final dy = position.dy - slot.y;
      final r = slot.effectiveRadius;

      if ((dx * dx + dy * dy) <= (r * r)) {
        return slot.index;
      }
    }
    return null;
  }

  void _setHovered(int? index) {
    if (_hoveredIndex == index) return;
    _hoveredIndex = index;
    hoveredNotifier.value = index;
    _motionsDirty = true;
  }

  void _generateSlots(Size currentSize) {
    final preset = BubblePreset.fromWidth(currentSize.width);
    final slotsData = preset.slots;
    final baseSize = preset.size;

    final maxBaseR = slotsData[0].$3;
    final maxAllowedR = math.min(currentSize.width, currentSize.height) * 0.5;
    final radiusScale = maxBaseR > maxAllowedR ? (maxAllowedR / maxBaseR) : 1.0;

    final offsetX = (currentSize.width - baseSize.width) * 0.5;
    final offsetY = (currentSize.height - baseSize.height) * 0.5;

    final reuseExisting = _lastPreset == preset && _slots.length == slotsData.length;
    _lastPreset = preset;

    if (!reuseExisting) {
      _slots.clear();
    }

    for (int i = 0; i < slotsData.length; i++) {
      final (bx, by, br) = slotsData[i];
      final r = _round2(br * radiusScale);
      final maxX = math.max(r, currentSize.width - r);
      final maxY = math.max(r, currentSize.height - r);
      final x = _round2((bx + offsetX).clamp(r, maxX));
      final y = _round2((by + offsetY).clamp(r, maxY));

      if (reuseExisting) {
        final slot = _slots[i];
        slot.x = x;
        slot.y = y;
        slot.radius = r;
      } else {
        _slots.add(BubblesModel(index: i, x: x, y: y, radius: r, phase: i * 1.618033988749895, speed: 0.85 + (i % 5) * 0.12));
      }
    }
  }

  void _assignBubbles() {
    if (_inputs.isEmpty || _slots.isEmpty) return;

    _sortBuffer
      ..clear()
      ..addAll(_inputs)
      ..sort((a, b) => b.absValue.compareTo(a.absValue));

    final activeCount = math.min(_sortBuffer.length, _slots.length);
    final nextBubbles = List<BubblesModel>.generate(activeCount, (i) {
      final slot = _slots[i];
      final item = _sortBuffer[i];

      if (slot.lastPositive != null && slot.lastPositive != item.isPositive) {
        slot.flipTime = timeNotifier.value;
      }

      final extra = _calcExtraRadius(item.absValue, !item.isPositive);
      final nextRadius = (slot.radius + extra * 0.5).clamp(12.0, 200.0);

      slot.lastPositive = item.isPositive;
      slot.isPositive = item.isPositive;
      slot.symbol = item.symbol;
      slot.rate = item.rate;
      slot.sign = item.isPositive ? 1.0 : -1.0;
      slot.safeFlip = (slot.flipTime + 11.0).clamp(1.0, 349.0);
      slot.effectiveRadius = nextRadius;
      slot.diameter = _round2(nextRadius * 2);
      slot.drift = (nextRadius * 0.075).clamp(2.5, 7.0);

      return slot;
    }, growable: false);

    _bubbles = nextBubbles;
    _syncTicker();
  }

  void _syncTicker() {
    if (_bubbles.isEmpty) {
      if (_ticker.isActive) _ticker.stop();
    } else if (!_ticker.isActive) {
      _lastElapsed = Duration.zero;
      _ticker.start();
    }
  }

  double _calcExtraRadius(double absVal, bool isNegative) {
    if (absVal == 0.0) return 0.0;

    final magnitude = math.pow(10, (math.log(absVal) / math.ln10).floor()).toDouble();
    final normalized = (absVal / magnitude).clamp(0.0, 10.0);

    return isNegative ? -normalized : normalized;
  }

  double _round2(double v) => (v * 100.0).roundToDouble() * 0.01;
}
