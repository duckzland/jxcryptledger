import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

class BubblesModel {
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
  double symbolFontSize;
  double percentFontSize;

  bool showPercentage;
  bool isPositive = true;
  bool? lastPositive;

  String _symbol = '';
  String _rate = '';
  String _oldSymbol = '';
  String _oldRate = '';
  bool _changed = false;

  BubblesModel({
    required this.index,
    required this.x,
    required this.y,
    required this.radius,
    required this.phase,
    required this.speed,
  })  : effectiveRadius = radius,
        diameter = radius * 2,
        drift = (radius * 0.075).clamp(2.5, 7.0),
        showPercentage = radius > 30.0,
        symbolFontSize = (radius * 0.36).clamp(8.0, 50.0),
        percentFontSize = (radius * 0.28).clamp(8.0, 16.0),
        sign = 1.0,
        flipTime = -10.0,
        safeFlip = 1.0;

  String get symbol => _symbol;

  set symbol(String value) {
    final next = value.toUpperCase();
    if (_symbol == next) return;
    _oldSymbol = _symbol.isEmpty ? next : _symbol;
    if (_symbol.isNotEmpty) _changed = true;
    _symbol = next;
  }

  String get rate => _rate;

  set rate(String value) {
    if (_rate == value) return;
    _oldRate = _rate.isEmpty ? value : _rate;
    if (_rate.isNotEmpty) _changed = true;
    _rate = value;
  }

  String get oldSymbol => _oldSymbol;

  String get oldRate => _oldRate;

  String get ratePrefix => isPositive ? '+' : '';

  String get formattedRate => '$ratePrefix$_rate%';

  double get textMaxWidth => diameter * 0.8;

  double get horizontalPadding => diameter * 0.1;

  bool get isEmpty => _symbol.isEmpty;

  bool consumeChanged() {
    if (!_changed) return false;
    _changed = false;
    return true;
  }

  void settle() {
    _oldSymbol = _symbol;
    _oldRate = _rate;
  }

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
