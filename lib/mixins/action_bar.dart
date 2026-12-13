import 'package:material_ui/material_ui.dart';

import '../app/layout.dart';
import '../widgets/layouts/adaptive_row.dart';

mixin MixinsActionBar<T extends StatefulWidget> on State<T> {
  Widget? actionbarLeftAction() => null;
  Widget? actionbarMainAction() => null;
  Widget? actionbarRightAction() => null;

  void actionbarRegister(String? title) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (title != null) {
        AppLayout.setTitle?.call(title);
      }

      final left = actionbarLeftAction();
      final main = actionbarMainAction();
      final right = actionbarRightAction();

      if (left != null || main != null || right != null) {
        AppLayout.setActions?.call(WidgetsLayoutAdaptiveRow(leftActions: left, mainActions: main, rightActions: right));
      }
    });
  }

  void actionbarRemove() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      AppLayout.setActions?.call(null);
    });
  }
}
