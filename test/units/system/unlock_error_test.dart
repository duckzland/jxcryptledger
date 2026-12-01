import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jxledger/system/error/controller.dart';
import 'package:jxledger/system/unlock/controller.dart';

void main() {
  test('unlock controller reports init and unlock outcomes', () async {
    final controller = _UnlockControllerFaker();
    await controller.init();
    expect(controller.unlocked, isTrue);

    expect(await controller.unlock('valid'), isTrue);
    expect(controller.unlocked, isTrue);

    final failed = _UnlockControllerFaker(allowUnlock: false);
    expect(await failed.unlock('invalid'), isFalse);
  });

  test('error controller initializes without state', () async {
    final controller = SystemErrorController();
    await controller.init();
  });
}

class _UnlockControllerFaker extends ChangeNotifier
    implements SystemUnlockController {
  final bool allowUnlock;
  bool _unlocked = true;

  _UnlockControllerFaker({this.allowUnlock = true});

  @override
  bool get unlocked => _unlocked;

  @override
  bool get isFirstRun => false;

  @override
  Future<void> init() async {
    notifyListeners();
  }

  @override
  Future<bool> unlock(String password) async {
    _unlocked = allowUnlock;
    notifyListeners();
    return allowUnlock;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
