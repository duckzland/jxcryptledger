import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:hive_ce/hive_ce.dart';
import 'package:jxledger/core/abstracts/models/exportable.dart';
import 'package:jxledger/core/decimal.dart';
import 'package:jxledger/core/log.dart';
import 'package:jxledger/core/env.dart';
import 'package:jxledger/app/constants.dart';
import 'package:jxledger/features/archives/adapter.dart';
import 'package:jxledger/features/archives/model.dart';
import 'package:jxledger/features/cryptos/adapter.dart';
import 'package:jxledger/features/cryptos/model.dart';
import 'package:jxledger/features/cryptos/parsers/legacy.dart';
import 'package:jxledger/features/rates/adapter.dart';
import 'package:jxledger/features/rates/model.dart';
import 'package:jxledger/features/transactions/helper.dart';
import 'package:jxledger/system/settings/adapter.dart';
import 'package:jxledger/system/settings/keys.dart';
import 'package:jxledger/system/settings/model.dart';
import 'package:jxledger/features/transactions/adapter.dart';
import 'package:jxledger/features/transactions/model.dart';
import 'package:jxledger/features/watchboard/panels/adapter.dart';
import 'package:jxledger/features/watchboard/panels/model.dart';
import 'package:jxledger/features/watchboard/tickers/adapter.dart';
import 'package:jxledger/features/watchers/adapter.dart';
import 'package:jxledger/features/watchers/model.dart';

final Random _secureRandom = Random.secure();
final String latestDB = "v1.2.0";
const int defaultTransactionCount = 40;
const int defaultTransactionDepth = 8;

final List<int> staticCmcIds = [1, 2, 52, 1831, 2010, 6636, 5426, 5805, 20947, 1975, 512, 1958, 1321, 328, 3794];
final Map<int, String> staticCmcSymbol = {
  1: "BTC",
  2: "LTC",
  52: "XRP",
  1831: "BCH",
  2010: "ADA",
  6636: "DOT",
  5426: "SOL",
  5805: "AVAX",
  20947: "SUI",
  1975: "LINK",
  512: "XLM",
  1958: "TRX",
  1321: "ETC",
  328: "XMR",
  3794: "ATOM",
};

int pickCmcId(int index) => staticCmcIds[index % staticCmcIds.length];

String pickCmcSymbol(int index) => staticCmcSymbol[index] ?? "UNK";

Future<bool> fetchCryptos({required String endpoint, required Box<CryptosModel> cryptosBox}) async {
  try {
    final client = HttpClient();
    final uri = Uri.parse(endpoint);

    final request = await client.getUrl(uri);
    request.headers.set('Accept', 'application/json');

    final response = await request.close();

    if (response.statusCode != 200) {
      logln("Failed to fetch cryptos: HTTP ${response.statusCode}", "TOOLS");
      return false;
    }

    final body = await response.transform(utf8.decoder).join();
    final parsed = cryptosParsersLegacy({"body": body});

    if (parsed.isEmpty) {
      logln("Failed to fetch cryptos: empty parsed list", "TOOLS");
      return false;
    }

    await cryptosBox.clear();

    for (final m in parsed) {
      cryptosBox.add(CryptosModel(id: m["id"], name: m["name"], symbol: m["symbol"], status: m["status"], active: m["active"]));
    }

    await cryptosBox.flush();
    logln("Fetching cryptos completed", "TOOLS");
    return true;
  } catch (e) {
    logln("Failed to fetch cryptos: $e", "TOOLS");
    return false;
  }
}

String requireEnv(String key) {
  final v = CoreEnv.get(key);
  if (v.isEmpty) {
    throw Exception("$key $v not set in .env");
  }
  return v.replaceAll('\uFEFF', '').trim();
}

Future<String> encryptValue(String plainText, Uint8List keyBytes) async {
  final algorithm = AesGcm.with256bits();
  final secretKey = SecretKey(keyBytes);
  final nonce = Uint8List.fromList(List<int>.generate(12, (_) => _secureRandom.nextInt(256)));

  final secretBox = await algorithm.encrypt(utf8.encode(plainText), secretKey: secretKey, nonce: nonce);

  final combined = Uint8List(nonce.length + secretBox.cipherText.length + secretBox.mac.bytes.length)
    ..setAll(0, nonce)
    ..setAll(nonce.length, secretBox.cipherText)
    ..setAll(nonce.length + secretBox.cipherText.length, secretBox.mac.bytes);

  return base64Encode(combined);
}

Future<Uint8List> derivePasswordKey(String password, String salt) async {
  final pbkdf2 = Pbkdf2(macAlgorithm: Hmac.sha256(), iterations: 100000, bits: 256);

  final secretKey = await pbkdf2.deriveKey(secretKey: SecretKey(utf8.encode(password)), nonce: utf8.encode(salt));

  return Uint8List.fromList(await secretKey.extractBytes());
}

String generateId() {
  final chars = 'abcdefghijklmnopqrstuvwxyz0123456789';
  final random = Random();

  while (true) {
    final now = DateTime.now().microsecondsSinceEpoch;
    final timePart = now.toRadixString(36).padLeft(4, '0');
    final timeSuffix = timePart.substring(timePart.length - 4);
    final randomPart = String.fromCharCodes(Iterable.generate(8, (_) => chars.codeUnitAt(random.nextInt(chars.length))));

    return '$timeSuffix$randomPart';
  }
}

Future<String> export<T>(Box box) async {
  final items = box.values.toList();
  final jsonList = items.cast<T>().map((e) => (e as CoreModelExportable).toJson()).toList();
  return jsonEncode(jsonList);
}

int? parseOption(List<String> args, String name) {
  final prefix = '$name=';
  final argIndex = args.indexWhere((arg) => arg == name || arg.startsWith(prefix));
  if (argIndex == -1) return null;

  final value = args[argIndex] == name ? (argIndex + 1 < args.length ? args[argIndex + 1] : null) : args[argIndex].substring(prefix.length);
  final parsed = value == null ? null : int.tryParse(value);
  if (parsed == null || parsed < 0) {
    throw ArgumentError('Use $name=<non-negative integer>.');
  }
  return parsed;
}

Future<void> generateTransactions(Box<TransactionsModel> txRepo, int count, int depth) async {
  const batchSize = 1000;
  final baseTimestamp = DateTime.now().toUtc().subtract(Duration(minutes: count + 10)).microsecondsSinceEpoch;
  var batch = <String, TransactionsModel>{};
  var index = 0;

  Future<void> flushBatch() async {
    if (batch.isEmpty) return;
    await txRepo.putAll(batch);
    batch = <String, TransactionsModel>{};
  }

  int nextCmcId(int currentId) {
    final idx = staticCmcIds.indexOf(currentId);
    if (idx == -1 || idx + 1 >= staticCmcIds.length) {
      return staticCmcIds.first;
    }
    return staticCmcIds[idx + 1];
  }

  while (index < count) {
    final rootIndex = index;
    final rootId = 'edge${rootIndex.toString().padLeft(8, '0')}';
    final rootSrId = pickCmcId(rootIndex);
    final rootRrId = nextCmcId(rootSrId);

    final initialRootRr = CoreDecimal.fromInt(100000);
    final treeMap = <String, TransactionsModel>{};

    var parent = TransactionsModel(
      tid: rootId,
      pid: '0',
      rid: '0',
      srAmount: CoreDecimal.fromInt(1000),
      srId: rootSrId,
      rrAmount: initialRootRr,
      rrId: rootRrId,
      balance: initialRootRr,
      status: TransactionStatus.active.index,
      closable: false,
      timestamp: baseTimestamp + rootIndex * const Duration(minutes: 1).inMicroseconds,
      meta: {'stressIndex': rootIndex, 'stressDepth': 0},
    );

    batch[parent.tid] = parent;
    treeMap[parent.tid] = parent;
    index++;

    for (var level = 1; level <= depth && index < count; level++) {
      final tid = 'edge${index.toString().padLeft(8, '0')}';
      final childRrId = nextCmcId(parent.rrId);

      final spendAmount = (level == 1 && parent.balance > CoreDecimal.fromInt(10)) ? CoreDecimal.fromInt(10) : parent.balance;
      final receivedAmount = (spendAmount * CoreDecimal.parse('1.15')).round(scale: 8);

      var child = TransactionsModel(
        tid: tid,
        pid: parent.tid,
        rid: rootId,
        srAmount: spendAmount,
        srId: parent.rrId,
        rrAmount: receivedAmount,
        rrId: childRrId,
        balance: receivedAmount,
        status: TransactionStatus.active.index,
        closable: false,
        timestamp: baseTimestamp + index * const Duration(minutes: 1).inMicroseconds,
        meta: {'stressIndex': index, 'stressDepth': level},
      );

      final remainingBalance = parent.balance - spendAmount;
      final isDepleted = remainingBalance <= CoreDecimal.zero;

      final updatedParent = parent.copyWith(
        balance: remainingBalance,
        status: isDepleted ? TransactionStatus.inactive.index : TransactionStatus.partial.index,
        closable: false,
      );

      batch[updatedParent.tid] = updatedParent;
      treeMap[updatedParent.tid] = updatedParent;
      batch[child.tid] = child;
      treeMap[child.tid] = child;

      final validClosable = TransactionsHelper.getCloseTargetParent(child, txsMap: treeMap) != null;
      if (validClosable) {
        child = child.copyWith(closable: true);
        batch[child.tid] = child;
        treeMap[child.tid] = child;
      }

      if (batch.length >= batchSize) {
        await flushBatch();
      }

      parent = child;
      index++;
    }

    if (batch.length >= batchSize) {
      await flushBatch();
    }
  }

  await flushBatch();
}

void printHelp() {
  // ignore: avoid_print
  print('''
Vault Seeder CLI

Usage: dart run <script.dart> [options]

If no options are provided, all boxes (transactions, cryptos, panels, rates, 
watchers, and archives) are seeded by default using the built-in app salt.

Flags:
  --seed-transactions         Seed the transactions box
  --seed-cryptos              Seed the cryptos box from CMC_ENDPOINT
  --seed-panels               Seed the panels box
  --seed-rates                Seed the rates box from transactions, panels, and watchers
  --seed-watchers             Seed the watchers box
  --seed-archives             Seed the archives box from active seeded data
  --use-env-salt              Use APP_SALT from .env instead of the default appSalt
  -h, --help                  Show this help message and exit

Options:
  --transaction-count <int>   Number of transactions to generate (default: $defaultTransactionCount)
                              Implicitly enables --seed-transactions
  --transaction-depth <int>   Depth of generated transactions (default: $defaultTransactionDepth)
  --panel-count <int>         Number of panels to generate (defaults to transaction count)
                              Implicitly enables --seed-panels

Required Environment Variables (.env):
  APP_DATA_DIR                Directory path for Hive storage
  APP_DB_PASSWORD             Encryption password for secured boxes
  CMC_ENDPOINT                Endpoint URL for fetching crypto data (when seeding cryptos)
''');
}

Future<void> main(List<String> args) async {
  if (args.contains('--help') || args.contains('-h')) {
    printHelp();
    exit(0);
  }

  final rootEnvPath = Platform.script.resolve('../.env').toFilePath();
  CoreEnv.load(path: rootEnvPath);

  final bool noArgs = args.isEmpty;
  final transactionCount = parseOption(args, '--transaction-count') ?? defaultTransactionCount;
  final transactionDepth = parseOption(args, '--transaction-depth') ?? defaultTransactionDepth;
  final panelCount = parseOption(args, '--panel-count');

  final bool seedTx = noArgs ? true : args.contains('--seed-transactions') || args.any((arg) => arg.startsWith('--transaction-count'));

  final bool seedCryptos = noArgs ? true : args.contains('--seed-cryptos');

  final bool seedPanels = noArgs ? true : args.contains('--seed-panels') || args.any((arg) => arg.startsWith('--panel-count'));

  final bool seedRates = noArgs ? true : args.contains('--seed-rates');

  final bool seedWatchers = noArgs ? true : args.contains('--seed-watchers');

  final bool seedArchives = noArgs ? true : args.contains('--seed-archives');

  final bool useEnvSalt = noArgs ? false : args.contains('--use-env-salt');

  final dir = requireEnv('APP_DATA_DIR');
  final password = requireEnv('APP_DB_PASSWORD');

  logln("Initializing Hives...", "TOOLS");
  Hive.init(dir);

  Hive.registerAdapter(TransactionsAdapter());
  Hive.registerAdapter(RatesAdapter());
  Hive.registerAdapter(CryptosAdapter());
  Hive.registerAdapter(WatchersAdapter());
  Hive.registerAdapter(PanelsAdapter());
  Hive.registerAdapter(TickersAdapter());
  Hive.registerAdapter(ArchivesAdapter());

  logln("Wiping old boxes...", "TOOLS");
  final boxes = ['settings_box'];

  if (seedTx) {
    boxes.add('transactions_box');
  }

  if (seedCryptos) {
    boxes.add('cryptos_box');
  }

  if (seedRates) {
    boxes.add('rates_box');
  }

  if (seedPanels) {
    boxes.add('panels_box');
  }

  if (seedWatchers) {
    boxes.add('watchers_box');
  }

  if (seedArchives) {
    boxes.add('archives_box');
  }

  for (final box in boxes) {
    try {
      await Hive.deleteBoxFromDisk(box);
      logln("Deleted: $box", "TOOLS");
    } catch (e) {
      logln("Failed to delete $box: $e", "TOOLS");
    }
  }

  String salt = appSalt;
  if (useEnvSalt) {
    final maybeSalt = CoreEnv.get('APP_SALT', fallback: appSalt);
    if (maybeSalt.isNotEmpty) {
      salt = maybeSalt;
    }
  }

  logln("Preparing for encryption using salt: $salt", "TOOLS");

  final key = await derivePasswordKey(password, salt);
  final cipher = HiveAesCipher(key);

  logln("Seeding settings...", "TOOLS");
  Hive.registerAdapter<SettingsModel>(SettingsAdapter());
  final settingsBox = await Hive.openBox<SettingsModel>('settings_box', encryptionCipher: cipher, crashRecovery: false);
  final encryptedMarker = await encryptValue("initialized", key);
  await settingsBox.put(
    SettingKey.vaultInitialized.id,
    SettingsModel(keyId: SettingKey.vaultInitialized.id, type: SettingKey.vaultInitialized.type, value: encryptedMarker),
  );

  logln("Marking dbversion to ${CoreEnv.get('DB_VERSION', fallback: latestDB)}", "TOOLS");

  await settingsBox.put(
    SettingKey.migrateVersion.id,
    SettingsModel(
      keyId: SettingKey.migrateVersion.id,
      type: SettingKey.migrateVersion.type,
      value: CoreEnv.get('DB_VERSION', fallback: latestDB),
    ),
  );

  final cryptosBox = await Hive.openBox<CryptosModel>('cryptos_box');

  final txRepo = await Hive.openBox<TransactionsModel>('transactions_box', encryptionCipher: cipher, crashRecovery: false);

  final pxRepo = await Hive.openBox<PanelsModel>('panels_box', encryptionCipher: cipher, crashRecovery: false);

  final axRepo = await Hive.openBox<ArchivesModel>('archives_box', encryptionCipher: cipher, crashRecovery: false);

  final wxRepo = await Hive.openBox<WatchersModel>('watchers_box', encryptionCipher: null, crashRecovery: false);

  final rtRepo = await Hive.openBox<RatesModel>('rates_box', encryptionCipher: null, crashRecovery: false);

  if (seedCryptos) {
    logln("Seeding cryptos...", "TOOLS");
    await fetchCryptos(endpoint: requireEnv('CMC_ENDPOINT'), cryptosBox: cryptosBox);
  }

  if (seedTx) {
    logln("Seeding $transactionCount transactions with depth $transactionDepth...", "TOOLS");
    await generateTransactions(txRepo, transactionCount, transactionDepth);
  }

  if (seedWatchers) {
    logln("Seeding watchers...", "TOOLS");

    final txs = txRepo.values.toList();
    for (final tx in txs) {
      await wxRepo.add(
        WatchersModel(
          wid: generateId(),
          srId: tx.srId,
          rrId: tx.rrId,
          rates: (tx.rrAmount / tx.srAmount) * CoreDecimal.fromInt(2),
          sent: 0,
          operator: 2,
          limit: 10,
          duration: 60,
          message: "",
          timestamp: DateTime.now().toUtc().microsecondsSinceEpoch,
          meta: {},
        ),
      );
    }
  }

  if (seedPanels) {
    logln("Seeding panels...", "TOOLS");
    final txs = txRepo.values.toList();
    final count = panelCount ?? txs.length;
    const batchSize = 1000;
    var batch = <String, PanelsModel>{};

    for (var i = 0; i < count; i++) {
      final tx = txs.isEmpty ? null : txs[i % txs.length];
      final srId = tx?.srId ?? pickCmcId(i);
      var rrId = tx?.rrId ?? pickCmcId(i + 1);
      if (srId == rrId) {
        rrId = pickCmcId(staticCmcIds.indexOf(srId) + 1);
      }

      final panel = PanelsModel(
        tid: 'edge-panel-${i.toString().padLeft(8, '0')}',
        srId: srId,
        srAmount: tx?.srAmount ?? CoreDecimal.fromInt(1),
        rrId: rrId,
        digit: 6,
        rate: tx != null ? (tx.rrAmount / tx.srAmount) : CoreDecimal.one,
        order: i,
        meta: {},
      );
      batch[panel.tid] = panel;

      if (batch.length >= batchSize) {
        await pxRepo.putAll(batch);
        batch = <String, PanelsModel>{};
      }
    }

    if (batch.isNotEmpty) {
      await pxRepo.putAll(batch);
    }
    logln("Generated $count panels", "TOOLS");
  }

  if (seedRates) {
    logln("Seeding rates from transactions", "TOOLS");
    final txs = txRepo.values.toList();
    for (final tx in txs) {
      await rtRepo.add(
        RatesModel(
          sourceSymbol: pickCmcSymbol(tx.srId),
          sourceId: tx.srId,
          sourceAmount: CoreDecimal.parse("1"),
          targetSymbol: pickCmcSymbol(tx.rrId),
          targetId: tx.rrId,
          targetAmount: CoreDecimal.parse("0"),
          timestamp: DateTime.now().toUtc().microsecondsSinceEpoch,
        ),
      );
    }

    logln("Seeding rates from panels", "TOOLS");
    final pxs = pxRepo.values.toList();
    for (final tx in pxs) {
      await rtRepo.add(
        RatesModel(
          sourceSymbol: pickCmcSymbol(tx.srId),
          sourceId: tx.srId,
          sourceAmount: CoreDecimal.parse("1"),
          targetSymbol: pickCmcSymbol(tx.rrId),
          targetId: tx.rrId,
          targetAmount: CoreDecimal.parse("0"),
          timestamp: DateTime.now().toUtc().microsecondsSinceEpoch,
        ),
      );
    }

    logln("Seeding rates from watchers", "TOOLS");
    final wxs = wxRepo.values.toList();
    for (final tx in wxs) {
      await rtRepo.add(
        RatesModel(
          sourceSymbol: pickCmcSymbol(tx.srId),
          sourceId: tx.srId,
          sourceAmount: CoreDecimal.parse("1"),
          targetSymbol: pickCmcSymbol(tx.rrId),
          targetId: tx.rrId,
          targetAmount: CoreDecimal.parse("0"),
          timestamp: DateTime.now().toUtc().microsecondsSinceEpoch,
        ),
      );
    }
  }

  if (seedArchives) {
    logln("Seeding archives", "TOOLS");

    if (seedTx) {
      final data = await export<TransactionsModel>(txRepo);
      axRepo.add(
        ArchivesModel(
          aid: generateId(),
          type: ArchivesDataType.transactions.index,
          data: data,
          timestamp: DateTime.now().toUtc().microsecondsSinceEpoch,
          meta: {'notes': "Transactions data archived from cli"},
        ),
      );
    }

    if (seedPanels) {
      final data = await export<PanelsModel>(pxRepo);
      axRepo.add(
        ArchivesModel(
          aid: generateId(),
          type: ArchivesDataType.watchboards.index,
          data: data,
          timestamp: DateTime.now().toUtc().microsecondsSinceEpoch,
          meta: {'notes': "Watchboard data archived from cli"},
        ),
      );
    }

    if (seedWatchers) {
      final data = await export<WatchersModel>(wxRepo);
      axRepo.add(
        ArchivesModel(
          aid: generateId(),
          type: ArchivesDataType.watchers.index,
          data: data,
          timestamp: DateTime.now().toUtc().microsecondsSinceEpoch,
          meta: {'notes': "Watchers data archived from cli"},
        ),
      );
    }
  }

  logln("Vault seeded successfully.", "TOOLS");
  await Hive.close();
  exit(0);
}
