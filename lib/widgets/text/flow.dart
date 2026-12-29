import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../text/selectable.dart';

class WidgetsTextFlow extends StatelessWidget {
  final String? begin;
  final String end;
  final Duration duration;
  final Curve curve;
  final TextStyle style;
  final String prefix;
  final String suffix;
  final bool selectable;

  const WidgetsTextFlow({
    super.key,
    required this.end,
    this.begin,
    this.prefix = '',
    this.suffix = '',
    this.duration = const Duration(milliseconds: 600),
    this.curve = Curves.easeInOut,
    this.style = const TextStyle(),
    this.selectable = true,
  });

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<String>(
      tween: WidgetsTextFlowTween(begin: begin, end: end),
      duration: duration,
      curve: curve,
      builder: (context, value, child) {
        final text = '$prefix$value$suffix';

        Widget output = selectable
            ? WidgetsTextSelectable(text, maxLines: 1, textAlign: TextAlign.center, style: style)
            : Text(text, maxLines: 1, textAlign: TextAlign.center, style: style);

        if (value != end) {
          output = RepaintBoundary(child: output);
        }

        return output;
      },
    );
  }
}

class WidgetsTextFlowTween extends Tween<String> {
  static const _alphabet = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789';

  WidgetsTextFlowTween({String? begin, required String end}) : super(begin: begin ?? end, end: end);

  @override
  String lerp(double t) {
    final safeStart = begin ?? end ?? '';
    final safeTarget = end ?? '';

    if (t <= 0.0) return safeStart;
    if (t >= 1.0) return safeTarget;
    if (safeStart == safeTarget) return safeTarget;

    final maxLen = math.max(safeStart.length, safeTarget.length);
    if (maxLen == 0) return '';

    final activeLen = (safeStart.length + (safeTarget.length - safeStart.length) * t).round().clamp(1, maxLen);
    final result = StringBuffer();

    for (int i = 0; i < activeLen; i++) {
      final targetChar = i < safeTarget.length ? safeTarget[i] : '';
      final startChar = i < safeStart.length ? safeStart[i] : 'A';

      if (targetChar.isEmpty) continue;
      if (startChar == targetChar) {
        result.write(targetChar);
        continue;
      }

      final slotStart = (i / maxLen) * 0.45;
      final slotEnd = (slotStart + 0.55).clamp(0.0, 1.0);
      final localT = t <= slotStart ? 0.0 : ((t - slotStart) / (slotEnd - slotStart)).clamp(0.0, 1.0);

      if (localT >= 1.0) {
        result.write(targetChar);
      } else if (localT <= 0.0) {
        result.write(startChar);
      } else {
        final sIdx = _alphabet.indexOf(startChar);
        final tIdx = _alphabet.indexOf(targetChar);
        if (sIdx == -1 || tIdx == -1) {
          result.write(localT < 0.5 ? startChar : targetChar);
        } else {
          final currentIdx = (sIdx + (tIdx - sIdx) * localT).round().clamp(0, _alphabet.length - 1);
          result.write(_alphabet[currentIdx]);
        }
      }
    }

    return result.toString();
  }
}
