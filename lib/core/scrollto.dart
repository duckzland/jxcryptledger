import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../mixins/state.dart';

class CoreScrollTo with MixinsState {
  String? storeKey;

  late ScrollController controller;
  Timer? _debounce;

  CoreScrollTo([this.storeKey, bootAndScroll = true]) {
    controller = ScrollController(initialScrollOffset: bootAndScroll ? states.get(storeKey ?? "", defaultValue: 0.0) : 0.0);

    if (storeKey != null) {
      controller.addListener(storeOffset);
    }
  }

  void storeOffset() {
    if (storeKey != null) {
      states.set(storeKey!, controller.offset);
    }
  }

  void toOffset(double offset) {
    if (!controller.hasClients) {
      return;
    }
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 50), () {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!controller.hasClients) return;
        controller.jumpTo(offset.clamp(0, controller.position.maxScrollExtent));
      });
      WidgetsBinding.instance.scheduleFrame();
    });
  }

  void toStart() {
    toOffset(0);
  }

  void toEnd() {
    if (!controller.hasClients) {
      return;
    }

    // Need to calculate the maxscroll at the very late!
    _debounce?.cancel();
    _debounce = Timer(Duration(milliseconds: 200), () {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        controller.jumpTo(controller.position.maxScrollExtent);
      });
    });
  }

  void dispose() {
    if (storeKey != null) {
      controller.removeListener(storeOffset);
    }
    _debounce?.cancel();
    controller.dispose();
  }
}
