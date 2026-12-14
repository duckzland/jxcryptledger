import 'package:flutter/foundation.dart';


import '../../core/mode.dart';
import '../../core/locator.dart';
import '../../core/log.dart';
import '../../core/runtime/client.dart';

class SystemUnlockController extends ChangeNotifier {
  bool _unlocked = false;
  bool get unlocked => _unlocked;
  bool get isFirstRun => CoreMode.isFirstRun;

  late CoreRuntimeClient client;

  Future<void> init() async {
    client = CoreLocator.getit<CoreRuntimeClient>();
    notifyListeners();
  }

  Future<bool> unlock(String password) async {
    try {
      _unlocked = await client.unlock(password);

      await Future.delayed(Duration(milliseconds: 50));

      notifyListeners();

      return true;
    } catch (e) {
      logln("$e", "SYSTEM");
      return false;
    }
  }
}
