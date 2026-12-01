import 'package:decimal/decimal.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:jxledger/app/exceptions.dart';
import 'package:jxledger/features/cryptos/model.dart';
import 'package:jxledger/features/cryptos/repository.dart';
import 'package:jxledger/features/cryptos/service.dart';
import 'package:jxledger/features/notification/service.dart';
import 'package:jxledger/features/rates/controller.dart';
import 'package:jxledger/features/rates/repository.dart';
import 'package:jxledger/features/rates/service.dart';
import 'package:jxledger/features/watchers/controller.dart';
import 'package:jxledger/features/watchers/model.dart';
import 'package:jxledger/features/watchers/repository.dart';
import 'package:jxledger/features/watchers/service.dart';
import 'package:jxledger/system/settings/repository.dart';

import '../faker/controllers.dart';
import '../faker/runtime.dart';
import '../support/units.dart';

WatchersModel _watcher({
  String wid = 'watcher-1',
  int srId = 1,
  int rrId = 2,
  Decimal? rates,
  int sent = 0,
  int operator = 2,
  int limit = 3,
  int duration = 1,
  String message = '',
  int? timestamp,
  Map<String, dynamic> meta = const {},
}) {
  return WatchersModel(
    wid: wid,
    srId: srId,
    rrId: rrId,
    rates: rates ?? d('2.5'),
    sent: sent,
    operator: operator,
    limit: limit,
    duration: duration,
    message: message,
    timestamp:
        timestamp ??
        DateTime.now()
            .toUtc()
            .subtract(const Duration(hours: 1))
            .microsecondsSinceEpoch,
    meta: meta,
  );
}

class _NotificationServiceFaker extends NotificationService {
  final List<String> messages = [];

  @override
  Future<void> show(String message) async {
    messages.add(message);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('WatchersModel', () {
    test('validates watcher identity, pair, threshold, and timing', () {
      expect(
        () => _watcher(wid: ''),
        throwsA(
          isA<ValidationException>().having(
            (error) => error.code,
            'code',
            AppErrorCode.watcherWidEmpty,
          ),
        ),
      );
      expect(
        () => _watcher(srId: 0),
        throwsA(
          isA<ValidationException>().having(
            (error) => error.code,
            'code',
            AppErrorCode.watcherSourceInvalid,
          ),
        ),
      );
      expect(
        () => _watcher(rrId: 0),
        throwsA(
          isA<ValidationException>().having(
            (error) => error.code,
            'code',
            AppErrorCode.watcherReferenceInvalid,
          ),
        ),
      );
      expect(
        () => _watcher(srId: 1, rrId: 1),
        throwsA(
          isA<ValidationException>().having(
            (error) => error.code,
            'code',
            AppErrorCode.watcherPairSame,
          ),
        ),
      );
      expect(
        () => _watcher(rates: Decimal.zero),
        throwsA(
          isA<ValidationException>().having(
            (error) => error.code,
            'code',
            AppErrorCode.watcherRateInvalid,
          ),
        ),
      );
      expect(
        () => _watcher(limit: 0),
        throwsA(
          isA<ValidationException>().having(
            (error) => error.code,
            'code',
            AppErrorCode.watcherLimitInvalid,
          ),
        ),
      );
      expect(
        () => _watcher(duration: 0),
        throwsA(
          isA<ValidationException>().having(
            (error) => error.code,
            'code',
            AppErrorCode.watcherDurationInvalid,
          ),
        ),
      );
      expect(
        () => _watcher(operator: WatchersOperator.values.length),
        throwsA(
          isA<ValidationException>().having(
            (error) => error.code,
            'code',
            AppErrorCode.watcherInvalidOperator,
          ),
        ),
      );
      expect(
        () => _watcher(timestamp: 0),
        throwsA(
          isA<ValidationException>().having(
            (error) => error.code,
            'code',
            AppErrorCode.watcherInvalidTimestamp,
          ),
        ),
      );
      expect(
        () => _watcher(
          timestamp: DateTime.now()
              .toUtc()
              .add(const Duration(minutes: 1))
              .microsecondsSinceEpoch,
        ),
        throwsA(
          isA<ValidationException>().having(
            (error) => error.code,
            'code',
            AppErrorCode.watcherTimestampInFuture,
          ),
        ),
      );
    });

    test(
      'exposes operator labels, spent, rateable, and transaction-link state',
      () {
        final equal = _watcher(
          operator: WatchersOperator.equal.index,
          meta: {'txLink': 'tx-1'},
        );
        final lessThan = _watcher(operator: WatchersOperator.lessThan.index);
        final greaterThan = _watcher(
          operator: WatchersOperator.greaterThan.index,
        );

        expect(equal.operatorEnum, WatchersOperator.equal);
        expect(equal.operatorText, '=');
        expect(equal.operatorMessage, 'equal to');
        expect(equal.isLinked, isTrue);
        expect(equal.isRateable, isTrue);
        expect(lessThan.operatorText, '<');
        expect(lessThan.operatorMessage, 'less than');
        expect(greaterThan.operatorText, '>');
        expect(greaterThan.operatorMessage, 'greater than');
        expect(_watcher(sent: 2, limit: 3).isSpent, isFalse);
        expect(_watcher(sent: 3, limit: 3).isSpent, isTrue);
        expect(_watcher(sent: 3, limit: 3).isRateable, isFalse);
      },
    );

    test('copies and JSON round-trips all watcher fields', () {
      final original = _watcher(
        wid: 'watcher-json',
        rates: d('1.234567890123456789'),
        sent: 1,
        operator: WatchersOperator.lessThan.index,
        message: 'notify me',
        meta: {'txLink': 'tx-42', 'source': 'manual'},
      );
      final decoded = WatchersModel.fromJson(original.toJson());
      final copied = original.copyWith(sent: 2);

      expect(decoded.wid, original.wid);
      expect(decoded.srId, original.srId);
      expect(decoded.rrId, original.rrId);
      expect(decoded.rates, original.rates);
      expect(decoded.sent, original.sent);
      expect(decoded.operator, original.operator);
      expect(decoded.limit, original.limit);
      expect(decoded.duration, original.duration);
      expect(decoded.message, original.message);
      expect(decoded.timestamp, original.timestamp);
      expect(decoded.meta, original.meta);
      expect(copied.sent, 2);
      expect(copied.meta, original.meta);
    });
  });

  group('WatchersRepository and controller', () {
    final locator = GetIt.instance;
    late TestRuntime runtime;
    late WatchersRepository repository;
    late WatchersController controller;
    late CryptosControllerFaker cryptos;

    setUp(() async {
      runtime = await bootTestRuntime();
      cryptos = CryptosControllerFaker();
      locator.registerSingleton<RatesController>(RatesControllerFaker());
      repository = WatchersRepository()
        ..box = runtime.box<WatchersModel>('watchers_test');
      controller = WatchersController(repository, cryptos)..start();
    });

    tearDown(() async {
      controller.dispose();
      await runtime.dispose();
      await locator.reset();
    });

    test('exports and imports watcher records through JSON', () async {
      final watcher = _watcher(meta: {'txLink': 'tx-1'});
      await repository.add(watcher);

      final json = await repository.export();
      await repository.delete(watcher.wid);
      await repository.import(json);

      expect(repository.count(), 1);
      expect(repository.get(watcher.wid)?.toJson(), watcher.toJson());
    });

    test(
      'finds transaction-linked watchers and restarts spent watchers',
      () async {
        final watcher = _watcher(sent: 3, limit: 3, meta: {'txLink': 'tx-1'});
        await controller.add(watcher);

        expect(controller.getLinked('tx-1')?.wid, watcher.wid);
        expect(controller.getLinked('missing'), isNull);
        expect(controller.hasRestartable(), isTrue);

        await controller.restart();

        expect(controller.items.single.sent, 0);
        expect(controller.items.single.timestamp, 1);
        expect(controller.hasRestartable(), isFalse);
      },
    );

    test('sends a generated notification message over IPC', () async {
      await controller.sendNotification(_watcher(message: '  '));

      expect(runtime.ipcClient.lastAction, 'action');
      expect(runtime.ipcClient.lastKey, 'notification');
      expect(runtime.ipcClient.lastPayload, 'BTC to USD is greater than 2.5.');
    });
  });

  group('WatchersService', () {
    final locator = GetIt.instance;
    late TestRuntime runtime;
    late RatesService ratesService;
    late WatchersService service;
    late _NotificationServiceFaker notifications;
    late CryptosService cryptosService;

    setUp(() async {
      runtime = await bootTestRuntime();
      ratesService = RatesService(RatesRepository(), SettingsRepository());
      locator.registerSingleton<RatesService>(ratesService);
      final repository = WatchersRepository()
        ..box = runtime.box<WatchersModel>('watchers_service_test');
      notifications = _NotificationServiceFaker();
      final cryptosRepository = CryptosRepository()
        ..box = runtime.box<CryptosModel>('cryptos_service_test');
      await cryptosRepository.box.replace(testCryptos);
      cryptosService = CryptosService(cryptosRepository, SettingsRepository());
      service = WatchersService(repository, notifications, cryptosService);
    });

    tearDown(() async {
      await service.dispose();
      await cryptosService.dispose();
      await ratesService.dispose();
      await runtime.dispose();
      await locator.reset();
    });

    test('matches each rate operator and ignores non-matching rates', () async {
      final equal = _watcher(
        operator: WatchersOperator.equal.index,
        rates: d('2'),
        message: 'equal matched',
      );
      final lessThan = _watcher(
        operator: WatchersOperator.lessThan.index,
        rates: d('2'),
        message: 'less matched',
      );
      final greaterThan = _watcher(
        operator: WatchersOperator.greaterThan.index,
        rates: d('2'),
        message: 'greater matched',
      );

      expect((await service.processNewRate(equal, d('2')))?.sent, 1);
      expect(await service.processNewRate(equal, d('2.1')), isNull);
      expect((await service.processNewRate(lessThan, d('1.9')))?.sent, 1);
      expect(await service.processNewRate(lessThan, d('2')), isNull);
      expect((await service.processNewRate(greaterThan, d('2.1')))?.sent, 1);
      expect(await service.processNewRate(greaterThan, d('2')), isNull);
      expect(notifications.messages, [
        'equal matched',
        'less matched',
        'greater matched',
      ]);
    });

    test(
      'skips spent watchers and watchers inside the retry duration',
      () async {
        final now = DateTime.now().toUtc().microsecondsSinceEpoch;
        final spent = _watcher(sent: 3, limit: 3);
        final coolingDown = _watcher(timestamp: now, duration: 30);

        expect(await service.processNewRate(spent, d('3')), isNull);
        expect(await service.processNewRate(coolingDown, d('3')), isNull);
        expect(notifications.messages, isEmpty);
      },
    );

    test(
      'builds a default notification using crypto symbols and threshold',
      () async {
        await service.sendNotification(_watcher());

        expect(notifications.messages, ['BTC to USD is greater than 2.5.']);
      },
    );
  });
}
