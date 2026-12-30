import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import 'model.dart';

class BubblesFlowDelegate extends FlowDelegate {
  final List<BubblesModel> bubbles;
  final ValueNotifier<double> timeNotifier;
  final ValueGetter<Offset?> pointerGetter;
  final List<double> motions;

  final Float64List _offsetBuf = Float64List(2);
  final Matrix4 _transform = Matrix4.identity();

  BubblesFlowDelegate({required this.bubbles, required this.timeNotifier, required this.pointerGetter, required this.motions})
    : super(repaint: timeNotifier);

  @override
  BoxConstraints getConstraintsForChild(int i, BoxConstraints constraints) {
    final d = bubbles[i].diameter;
    return BoxConstraints.tightFor(width: d, height: d);
  }

  @override
  bool shouldRelayout(covariant BubblesFlowDelegate oldDelegate) => bubbles != oldDelegate.bubbles;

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
  bool shouldRepaint(covariant BubblesFlowDelegate oldDelegate) => bubbles != oldDelegate.bubbles;
}
