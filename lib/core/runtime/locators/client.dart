import 'package:material_ui/material_ui.dart';

import '../../../app/root.dart';
import '../../../app/shaders.dart';
import '../../../features/archives/controller.dart';
import '../../../features/archives/repository.dart';
import '../../../features/rates/repository.dart';
import '../../../features/rates/controller.dart';
import '../../../features/cryptos/repository.dart';
import '../../../features/cryptos/controller.dart';
import '../../../features/watchboard/markets/controller.dart';
import '../../../features/watchboard/markets/repository.dart';
import '../../../system/error/controller.dart';
import '../../../system/settings/controller.dart';
import '../../../system/settings/repository.dart';
import '../../../system/settings/states.dart';
import '../../../features/watchboard/panels/controller.dart';
import '../../../features/watchboard/panels/repository.dart';
import '../../../features/watchboard/tickers/controller.dart';
import '../../../features/watchboard/tickers/repository.dart';
import '../../../features/transactions/controller.dart';
import '../../../features/transactions/repository.dart';
import '../../../features/watchers/controller.dart';
import '../../../features/watchers/repository.dart';
import '../../../system/unlock/controller.dart';
import '../../locator.dart';
import '../client.dart';
import 'ipc.dart' as ipc;

Future<void> init() async {
  // IPC
  ipc.init();

  // Systems
  CoreLocator.get.registerLazySingleton<SystemUnlockController>(() => SystemUnlockController());
  CoreLocator.get.registerLazySingleton<SystemErrorController>(() => SystemErrorController());

  // Settings
  CoreLocator.get.registerLazySingleton<SettingsRepository>(() => SettingsRepository());
  CoreLocator.get.registerLazySingleton<SettingsController>(() => SettingsController(CoreLocator.get<SettingsRepository>()));

  // States
  CoreLocator.get.registerLazySingleton<StateController>(() => StateController(CoreLocator.get<SettingsController>()));

  // Transactions
  CoreLocator.get.registerLazySingleton<TransactionsRepository>(() => TransactionsRepository());
  CoreLocator.get.registerLazySingleton<TransactionsController>(() => TransactionsController(CoreLocator.get<TransactionsRepository>()));

  // Cryptos
  CoreLocator.get.registerLazySingleton<CryptosRepository>(() => CryptosRepository());
  CoreLocator.get.registerLazySingleton<CryptosController>(() => CryptosController(CoreLocator.get<CryptosRepository>()));

  // Rates
  CoreLocator.get.registerLazySingleton<RatesRepository>(() => RatesRepository());
  CoreLocator.get.registerLazySingleton<RatesController>(() => RatesController(CoreLocator.get<RatesRepository>()));

  // Watchers
  CoreLocator.get.registerLazySingleton<WatchersRepository>(() => WatchersRepository());
  CoreLocator.get.registerLazySingleton<WatchersController>(
    () => WatchersController(CoreLocator.get<WatchersRepository>(), CoreLocator.get<CryptosController>()),
  );

  // Panels
  CoreLocator.get.registerLazySingleton<PanelsRepository>(() => PanelsRepository());
  CoreLocator.get.registerLazySingleton<PanelsController>(
    () => PanelsController(CoreLocator.get<PanelsRepository>(), CoreLocator.get<TransactionsRepository>()),
  );

  // Tickers
  CoreLocator.get.registerLazySingleton<TickersRepository>(() => TickersRepository());
  CoreLocator.get.registerLazySingleton<TickersController>(() => TickersController(CoreLocator.get<TickersRepository>()));

  // Markets
  CoreLocator.get.registerLazySingleton<MarketsRepository>(() => MarketsRepository());
  CoreLocator.get.registerLazySingleton<MarketsController>(() => MarketsController(CoreLocator.get<MarketsRepository>()));

  // Archives
  CoreLocator.get.registerLazySingleton<ArchivesRepository>(() => ArchivesRepository());
  CoreLocator.get.registerLazySingleton<ArchivesController>(() => ArchivesController(CoreLocator.get<ArchivesRepository>()));

  // Higher level boots, this will most likely depends on the lower level to boot first.
  CoreLocator.get.registerLazySingleton<CoreRuntimeClient>(() => CoreRuntimeClient());

  await CoreLocator.get<CoreRuntimeClient>().init();
  await AppShaders.init();

  runApp(AppRoot());
}
