import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../ipc/client.dart';
import '../../ipc/protocol/event.dart';
import '../../ipc/mixins/broadcaster.dart';
import '../../ipc/server.dart';
import '../locator.dart';
import '../mode.dart';
import '../mixins/box.dart';
import 'models/with_id.dart';
import 'repository.dart';

abstract class CoreBaseController<T extends CoreModelWithId, R extends CoreBaseRepository<T>> extends ChangeNotifier
    with CoreMixinsBox<T>, IpcMixinsBroadcaster {
  Timer? _notifyTimer;

  List<T> listItems = [];
  List<T> get items => listItems;

  int version = 0;

  @override
  IpcClient get ipcClient => CoreLocator.getit<IpcClient>();

  @override
  IpcServer get ipcServer => CoreLocator.getit<IpcServer>();

  @override
  final R repo;

  CoreBaseController(this.repo);

  Future<void> init() async {
    await repo.init();
    load();
    broadcasterListen();
  }

  @override
  void broadcasterAction(IpcBroadcastEvent event) {
    if (event.action != repo.boxName) {
      return;
    }

    repo.receive(event);
    load();
  }

  void start() {
    listItems = repo.extract();
  }

  @override
  void load() {
    version++;
    start();
    debounceNotify();
  }

  void debounceNotify() {
    if (!CoreMode.isServer) {
      _notifyTimer?.cancel();
      _notifyTimer = Timer(Duration(milliseconds: 32), () {
        notifyListeners();
      });
    }
  }

  T? findNew({List<T>? oldItems, List<T>? newItems}) {
    if (oldItems == null && newItems == null) {
      throw ArgumentError('At least one of oldItems or newItems must be provided.');
    }

    final oldList = oldItems ?? items;
    final newList = newItems ?? items;

    if (oldList.isEmpty) return newList.first;

    final oldIds = <String>{};
    for (int i = 0; i < oldList.length; i++) {
      oldIds.add(oldList[i].uuid);
    }

    for (int i = 0; i < newList.length; i++) {
      final item = newList[i];
      if (!oldIds.contains(item.uuid)) {
        return item;
      }
    }

    return null;
  }

  @override
  void dispose() {
    broadcasterDispose();
    _notifyTimer?.cancel();
    super.dispose();
  }
}
