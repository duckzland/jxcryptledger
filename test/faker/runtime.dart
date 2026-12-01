import 'package:get_it/get_it.dart';
import 'package:jxledger/ipc/abstracts/model.dart';
import 'package:jxledger/ipc/client.dart';

import 'ipc/adapters.dart';
import 'ipc/box.dart';
import 'ipc/client.dart';

class TestRuntime {
  final IpcClientFaker ipcClient;

  TestRuntime(this.ipcClient);

  IpcBoxFaker<T> box<T extends IpcModel>(String boxName) =>
      IpcBoxFaker<T>(boxName, IpcAdaptersFaker(), ipcClient);

  Future<void> dispose() => ipcClient.dispose();
}

Future<TestRuntime> bootTestRuntime() async {
  final locator = GetIt.instance;
  await locator.reset();

  final runtime = TestRuntime(IpcClientFaker());
  locator.registerSingleton<IpcClient>(runtime.ipcClient);
  return runtime;
}
