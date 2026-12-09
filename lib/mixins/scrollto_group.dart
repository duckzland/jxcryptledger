import 'package:material_ui/material_ui.dart';

import '../core/scrollto.dart';
import '../core/abstracts/models/with_id.dart';

mixin MixinsScrollToGroup<T extends StatefulWidget, K extends CoreModelWithId> {
  ScrollTo get scrollToUtil;

  double scrollToGroupGetGroupHeight(String id, List<K> txs, double currentWidth);
  double scrollToGroupGetSeparatorHeight();

  void scrollToGroup(String groupKey, Map<String, List<K>> grouped, BuildContext context) {
    if (!scrollToUtil.controller.hasClients) {
      return;
    }

    double offset = 0.0;
    double currentWidth = MediaQuery.of(context).size.width;

    if (grouped.keys.first == groupKey) {
      scrollToUtil.toStart();
    } else {
      double currentScrollTop = scrollToUtil.controller.offset;
      double currentScrollBottom = currentScrollTop + scrollToUtil.controller.position.viewportDimension;

      for (var id in grouped.keys) {
        if (id == groupKey) break;

        final txs = grouped[id]!;
        offset += scrollToGroupGetGroupHeight(id, txs, currentWidth) + scrollToGroupGetSeparatorHeight();
      }

      final targetTxs = grouped[groupKey];
      if (targetTxs == null) return;

      final targetBottom = offset + scrollToGroupGetGroupHeight(groupKey, targetTxs, currentWidth);
      final isAlreadyVisible = targetBottom > currentScrollTop && offset < currentScrollBottom;

      if (isAlreadyVisible) {
        offset = currentScrollTop;
      }

      scrollToUtil.toOffset(offset);
    }
  }

  String? scrollToGroupGetDifferenceKey(Map<String, List<K>> a, Map<String, List<K>> b) {
    if (a.isEmpty || b.isEmpty) {
      return null;
    }

    final keysA = a.keys.toList();
    final keysB = b.keys.toList();

    for (int i = 0; i < keysA.length; i++) {
      if (i >= keysB.length) {
        return keysA[i];
      }
      
      if (keysA[i] != keysB[i] && !keysB.contains(keysA[i])) {
        return keysA[i];
      }

      if (keysA[i] != keysB[i] && keysB.contains(keysA[i]) && a[keysA[i]]?.length != b[keysB[i]]?.length) {
        return keysA[i];
      }
    }

    return null;
  }
}
