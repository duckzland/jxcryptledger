import 'dart:io';
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/router.dart';
import '../../ipc/client.dart';
import '../../ipc/mixins/broadcaster.dart';
import '../../ipc/server.dart';
import '../locator.dart';
import '../runtime/process.dart';
import '../log.dart';
import '../mode.dart';

abstract class CoreBaseRuntime with IpcMixinsBroadcaster {
  CoreBaseRuntime();

  @override
  IpcClient get ipcClient => CoreLocator.getit<IpcClient>();

  @override
  IpcServer get ipcServer => CoreLocator.getit<IpcServer>();

  AppLifecycleListener? lifecycleListener;

  Future<void> init();

  Future<bool> reconnect(IpcClient client);

  Future<void> shutdown();

  Future<void> setup() async {
    final home = Platform.isWindows ? (Platform.environment['USERPROFILE'] ?? '.') : (Platform.environment['HOME'] ?? '.');
    final docsPath = Uri.file('$home/Documents').toFilePath();

    final subDir = (kDebugMode || kProfileMode) ? 'jxledger/dev' : 'jxledger/live';
    CoreMode.path = Uri.file('$docsPath/$subDir').toFilePath();
    CoreMode.ipcPipeName = Uri.file('${CoreMode.path}/jxledger.sock').toFilePath();

    final newDir = Directory(CoreMode.path);
    if (!await newDir.exists()) {
      await newDir.create(recursive: true);
      CoreMode.isFirstRun = true;
      return;
    }

    final settingsFile = File('${CoreMode.path}/settings_box.hive');
    final transactionsFile = File('${CoreMode.path}/transactions_box.hive');

    if (!await settingsFile.exists() || !await transactionsFile.exists()) {
      CoreMode.isFirstRun = true;
      return;
    }
  }

  Future<void> bindLifecycle() async {
    lifecycleListener ??= AppLifecycleListener(
      onExitRequested: () async {
        try {
          await shutdown();
          await Future.delayed(Duration(milliseconds: 350));
          return AppExitResponse.exit;
        } catch (e) {
          logln("Failed to clean exit: $e", "RUNTIME");
          return AppExitResponse.exit;
        }
      },
    );
  }

  Future<void> bindSignal() async {
    ProcessSignal.sigint.watch().listen((_) async {
      await shutdown();
      exit(0);
    });

    if (Platform.isLinux) {
      ProcessSignal.sigterm.watch().listen((_) async {
        await shutdown();
        exit(0);
      });

      ProcessSignal.sighup.watch().listen((_) async {
        await shutdown();
        exit(0);
      });
    }
  }

  Future<bool> checkDatabaseExists() async {
    final settingsFile = File('${CoreMode.path}/settings_box.hive');
    CoreMode.isFirstRun = !await settingsFile.exists();
    return CoreMode.isFirstRun;
  }

  Future<void> spawnServer() async {
    try {
      ProcessStartMode detachmode = ProcessStartMode.detachedWithStdio;
      String executable = Platform.resolvedExecutable;
      final List<String> serverArgs = [];

      if (kDebugMode || kProfileMode) {
        serverArgs.add('--enable-vm-service');
        serverArgs.add('--development');
        detachmode = ProcessStartMode.detachedWithStdio;
      }

      serverArgs.add('--server');

      final proc = await Process.start(executable, serverArgs, mode: detachmode);

      CoreMode.isMain = true;

      logln("Spawned detached IPC server process (pid=${proc.pid}) with flags: ${serverArgs.join(' ')}", "RUNTIME");
    } catch (e) {
      logln("Failed to spawn server: $e", "RUNTIME");
    }
  }

  Future<bool> waitForServer() async {
    for (var retries = 0; retries < 30; retries++) {
      try {
        if (isServerAvailable()) {
          final socket = await Socket.connect(InternetAddress(CoreMode.ipcPipeName, type: InternetAddressType.unix), 0);
          socket.destroy();
          return true;
        }
      } catch (_) {
        await Future.delayed(Duration(milliseconds: 150));
      }
    }

    return false;
  }

  bool hasClient({int? exclude}) {
    final List<int> activeClients = CoreProcessDetector.getActiveUiClientPids();

    if (exclude != null) {
      activeClients.remove(exclude);
    }

    return activeClients.isNotEmpty;
  }

  bool shouldSpawn() {
    final List<int> activeClients = CoreProcessDetector.getActiveUiClientPids();

    if (activeClients.isEmpty) {
      return true;
    }

    if (!activeClients.contains(pid)) {
      activeClients.add(pid);
    }

    activeClients.sort();

    return activeClients.first == pid;
  }

  void cleanSocketFile() {
    try {
      final socketFile = FileSystemEntity.typeSync(CoreMode.ipcPipeName);
      if (socketFile != FileSystemEntityType.notFound) {
        File(CoreMode.ipcPipeName).deleteSync();
        logln("Cleaned up stale socket file prior to server spawn.", "RUNTIME");
      }
    } catch (e) {
      logln("Warning: Failed to clear stale socket file: $e", "RUNTIME");
    }
  }

  bool isServerAvailable() {
    return CoreProcessDetector.isServerInstanceRunning();
  }

  void fatalErrorNotice() {
    AppRouter.router.go('/error');
  }
}
