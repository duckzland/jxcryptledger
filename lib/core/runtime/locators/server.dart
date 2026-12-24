import '../../../features/archives/repository.dart';
import '../../../features/archives/service.dart';

import '../../../features/notification/service.dart';

import '../../../features/rates/repository.dart';
import '../../../features/rates/service.dart';

import '../../../features/cryptos/repository.dart';
import '../../../features/cryptos/service.dart';

import '../../../features/watchboard/panels/repository.dart';
import '../../../features/watchboard/panels/service.dart';
import '../../../features/watchboard/tickers/repository.dart';
import '../../../features/watchboard/tickers/service.dart';
import '../../../features/watchboard/markets/repository.dart';
import '../../../features/watchboard/markets/service.dart';

import '../../../features/transactions/service.dart';
import '../../../features/transactions/repository.dart';

import '../../../features/watchers/repository.dart';
import '../../../features/watchers/service.dart';

import '../../../system/settings/repository.dart';
import '../../../system/settings/service.dart';

import '../../locator.dart';
import '../../pooler.dart';

import '../server.dart';
import 'ipc.dart' as ipc;

Future<void> init() async {
  // IPC
  ipc.init();

  // Settings
  CoreLocator.get.registerLazySingleton<SettingsRepository>(() => SettingsRepository());
  CoreLocator.get.registerLazySingleton<SettingsService>(() => SettingsService(CoreLocator.get<SettingsRepository>()));

  // Transactions
  CoreLocator.get.registerLazySingleton<TransactionsRepository>(() => TransactionsRepository());
  CoreLocator.get.registerLazySingleton<TransactionsService>(() => TransactionsService(CoreLocator.get<TransactionsRepository>()));

  // Cryptos
  CoreLocator.get.registerLazySingleton<CryptosRepository>(() => CryptosRepository());
  CoreLocator.get.registerLazySingleton<CryptosService>(
    () => CryptosService(CoreLocator.get<CryptosRepository>(), CoreLocator.get<SettingsRepository>()),
  );

  // Rates
  CoreLocator.get.registerLazySingleton<RatesRepository>(() => RatesRepository());
  CoreLocator.get.registerLazySingleton<RatesService>(
    () => RatesService(CoreLocator.get<RatesRepository>(), CoreLocator.get<SettingsRepository>()),
  );

  // Workers
  CoreLocator.get.registerLazySingleton<CorePooler>(() => CorePooler());

  // Notification
  CoreLocator.get.registerLazySingleton(() => NotificationService());

  // Watchers
  CoreLocator.get.registerLazySingleton<WatchersRepository>(() => WatchersRepository());
  CoreLocator.get.registerLazySingleton<WatchersService>(
    () => WatchersService(CoreLocator.get<WatchersRepository>(), CoreLocator.get<NotificationService>(), CoreLocator.get<CryptosService>()),
  );

  // Panels
  CoreLocator.get.registerLazySingleton<PanelsRepository>(() => PanelsRepository());
  CoreLocator.get.registerLazySingleton<PanelsService>(() => PanelsService(CoreLocator.get<PanelsRepository>()));

  // Tickers
  CoreLocator.get.registerLazySingleton<TickersRepository>(() => TickersRepository());
  CoreLocator.get.registerLazySingleton<TickersService>(
    () => TickersService(CoreLocator.get<TickersRepository>(), CoreLocator.get<SettingsRepository>(), CoreLocator.get<MarketsService>()),
  );

  // Markets
  CoreLocator.get.registerLazySingleton<MarketsRepository>(() => MarketsRepository());
  CoreLocator.get.registerLazySingleton<MarketsService>(
    () => MarketsService(CoreLocator.get<MarketsRepository>(), CoreLocator.get<SettingsRepository>()),
  );

  // Archives
  CoreLocator.get.registerLazySingleton<ArchivesRepository>(() => ArchivesRepository());
  CoreLocator.get.registerLazySingleton<ArchivesService>(() => ArchivesService(CoreLocator.get<ArchivesRepository>()));

  // Higher level boots, this will most likely depends on the lower level to boot first.
  CoreLocator.get.registerLazySingleton<CoreRuntimeServer>(() => CoreRuntimeServer());

  await CoreLocator.get<CoreRuntimeServer>().init();
}
