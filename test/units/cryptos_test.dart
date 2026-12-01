import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:jxledger/features/cryptos/adapter.dart';
import 'package:jxledger/features/cryptos/controller.dart';
import 'package:jxledger/features/cryptos/model.dart';
import 'package:jxledger/features/cryptos/parsers/legacy.dart';
import 'package:jxledger/features/cryptos/parsers/pro_v1.dart';
import 'package:jxledger/features/cryptos/repository.dart';
import 'package:jxledger/ipc/protocol/reader.dart';
import 'package:jxledger/ipc/status/op.dart';
import 'package:jxledger/ipc/protocol/writer.dart';

import '../faker/controllers.dart';
import '../faker/runtime.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('CryptosModel maps fields and maintains a searchable key', () {
    final bitcoin = testCryptos.first;
    final decoded = CryptosModel.fromMap(bitcoin.toMap());
    final renamed = bitcoin.copyWith(name: 'Bitcoin Test');

    expect(bitcoin.searchKey, 'btc bitcoin 1');
    expect(decoded.toMap(), bitcoin.toMap());
    expect(renamed.id, bitcoin.id);
    expect(renamed.searchKey, 'btc bitcoin test 1');
  });

  test('CryptosAdapter round-trips a crypto record', () {
    final adapter = CryptosAdapter();
    final writer = IpcWriter();
    final original = testCryptos.first;

    adapter.write(writer, original);

    final decoded = adapter.read(IpcReader(writer.toBytes()));
    expect(decoded.toMap(), original.toMap());
  });

  test('legacy parser filters inactive entries and normalizes symbols', () {
    final parsed = cryptosParsersLegacy({
      'body': jsonEncode({
        'values': [
          [1, ' Bitcoin ', 'btc', 0, 1, 1],
          [2, 'Inactive Coin', 'off', 0, 0, 1],
          [3, 'Ethereum', 'eth', 0, 1, 2],
          [0, 'Invalid Coin', 'bad', 0, 1, 1],
        ],
      }),
    });

    expect(parsed, [
      {'id': 1, 'name': 'Bitcoin', 'symbol': 'BTC', 'status': 1, 'active': 1},
      {'id': 3, 'name': 'Ethereum', 'symbol': 'ETH', 'status': 2, 'active': 1},
    ]);
  });

  test('Pro v1 parser maps statuses and excludes inactive or zero IDs', () {
    final parsed = cryptosParsersProV1({
      'body': jsonEncode({
        'data': [
          {
            'id': 1,
            'name': ' Bitcoin ',
            'symbol': 'btc',
            'is_active': 1,
            'status': 'active',
          },
          {
            'id': 2,
            'name': 'Inactive Coin',
            'symbol': 'off',
            'is_active': 0,
            'status': 'inactive',
          },
          {
            'id': 3,
            'name': 'Ethereum',
            'symbol': 'eth',
            'is_active': 1,
            'status': 'untracked',
          },
          {
            'id': 0,
            'name': 'Invalid Coin',
            'symbol': 'bad',
            'is_active': 1,
            'status': 'active',
          },
        ],
      }),
    });

    expect(parsed, [
      {'id': 1, 'name': 'Bitcoin', 'symbol': 'BTC', 'status': 1, 'active': 1},
      {'id': 3, 'name': 'Ethereum', 'symbol': 'ETH', 'status': 3, 'active': 1},
    ]);
  });

  group('CryptosRepository and controller', () {
    late TestRuntime runtime;
    late CryptosRepository repository;

    setUp(() async {
      runtime = await bootTestRuntime();
      repository = CryptosRepository()
        ..box = runtime.box<CryptosModel>('cryptos_test');
      await repository.box.replace(testCryptos);
    });

    tearDown(() async {
      await runtime.dispose();
    });

    test('looks up crypto IDs and symbols and filters case-insensitively', () {
      expect(repository.get('1')?.symbol, 'BTC');
      expect(repository.get('invalid'), isNull);
      expect(repository.getSymbol(2), 'USD');
      expect(repository.getIdBySymbol('EUR'), 3);
      expect(repository.filter('bitcoin'), [testCryptos.first]);
      expect(repository.filter('BTC'), [testCryptos.first]);
    });

    test(
      'controller delegates lookups and sends fetch requests over IPC',
      () async {
        final controller = CryptosController(repository)..start();

        expect(controller.getSymbol(1), 'BTC');
        expect(controller.filter('usd').single.id, 2);

        await controller.fetch();

        expect(controller.isFetching, isFalse);
        expect(runtime.ipcClient.lastAction, 'action');
        expect(runtime.ipcClient.lastOp, IpcStatusOp.getCode('refreshCryptos'));

        controller.dispose();
      },
    );
  });
}
