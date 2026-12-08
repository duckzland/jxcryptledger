import 'package:hive_ce/hive_ce.dart';
import 'package:jxledger/app/exceptions.dart';
import 'package:jxledger/features/transactions/adapter.dart';
import 'package:jxledger/features/transactions/controller.dart';
import 'package:jxledger/features/transactions/helper.dart';
import 'package:jxledger/features/transactions/model.dart';
import 'package:jxledger/features/transactions/repository.dart';
import 'package:jxledger/features/transactions/rules/import.dart';
import 'package:test/test.dart';

import '../../faker/hive.dart';
import '../../support/units.dart';

export '../../support/performance.dart';
export '../../support/units.dart';

Matcher ruleError(int code) => isA<ValidationException>().having((error) => error.code, 'code', code);

bool isClosable(TransactionsModel tx, TransactionsTestContext context) {
  bool ctp;

  switch (tx.statusEnum) {
    case TransactionStatus.active:
    case TransactionStatus.partial:
      ctp =
          tx.isLeaf &&
          TransactionsHelper.getCloseTargetParent(
                tx,
                txsMap: context.repository.getIndexedRootMap()[tx.rid] ?? context.repository.getIndexedMap(),
              ) !=
              null;
      break;
    default:
      ctp = false;
      break;
  }

  return ctp;
}

TransactionsModel transaction({
  String? id,
  String? tid,
  String pid = '0',
  String rid = '0',
  String? parentId,
  String? rootId,
  String srAmount = '100',
  int srId = 1,
  String rrAmount = '100',
  int rrId = 2,
  String? balance,
  TransactionStatus status = TransactionStatus.active,
  bool closable = true,
  Map<String, dynamic> meta = const {},
}) {
  final transactionId = tid ?? id;
  if (transactionId == null) {
    throw ArgumentError('Provide either id or tid.');
  }

  final transactionParentId = parentId ?? pid;
  final transactionRootId = rootId ?? rid;
  return TransactionsModel(
    tid: transactionId,
    pid: transactionParentId,
    rid: transactionRootId,
    srAmount: d(srAmount),
    srId: srId,
    rrAmount: d(rrAmount),
    rrId: rrId,
    balance: d(balance ?? rrAmount),
    status: status.index,
    closable: closable,
    timestamp: DateTime.now().toUtc().microsecondsSinceEpoch - 1000,
    meta: meta,
  );
}

class TransactionsTreeFixture {
  static const _json = '''
[
  {"tid":"tx0","rid":"0","pid":"0","srAmount":"4197","srId":2,"rrAmount":"8541","rrId":1,"balance":"8000","status":2,"closable":true,"timestamp":1,"meta":{}},
  {"tid":"tx1","rid":"tx0","pid":"tx0","srAmount":"541","srId":1,"rrAmount":"418","rrId":2,"balance":"0","status":0,"closable":false,"timestamp":2,"meta":{}},
  {"tid":"tx2","rid":"tx0","pid":"tx1","srAmount":"418","srId":2,"rrAmount":"774.48","rrId":1,"balance":"0","status":0,"closable":true,"timestamp":3,"meta":{}},
  {"tid":"tx3","rid":"tx0","pid":"tx2","srAmount":"774.48","srId":1,"rrAmount":"577.346","rrId":2,"balance":"159.35","status":2,"closable":true,"timestamp":4,"meta":{}},
  {"tid":"tx4","rid":"tx0","pid":"tx3","srAmount":"417.996","srId":2,"rrAmount":"593.7528","rrId":1,"balance":"0","status":0,"closable":true,"timestamp":5,"meta":{}},
  {"tid":"tx5","rid":"tx0","pid":"tx4","srAmount":"593.7528","srId":1,"rrAmount":"449.356","rrId":2,"balance":"0","status":0,"closable":true,"timestamp":6,"meta":{}},
  {"tid":"tx6","rid":"tx0","pid":"tx5","srAmount":"449.356","srId":2,"rrAmount":"612.3248","rrId":1,"balance":"0","status":0,"closable":true,"timestamp":7,"meta":{}},
  {"tid":"tx7","rid":"tx0","pid":"tx6","srAmount":"612.3248","srId":1,"rrAmount":"472.5953","rrId":2,"balance":"0","status":0,"closable":true,"timestamp":8,"meta":{}},
  {"tid":"tx8","rid":"tx0","pid":"tx7","srAmount":"472.5953","srId":2,"rrAmount":"641.0698","rrId":1,"balance":"641.0698","status":1,"closable":true,"timestamp":9,"meta":{}},
  {"tid":"tx9","rid":"0","pid":"0","srAmount":"2107.101839214921620106120046047953579730613969091712","srId":36645,"rrAmount":"0.127266191291089153004429207673135602572699339075740039250169142912","rrId":1437,"balance":"0.127266191291089153004429207673135602572699339075740039250169142912","status":1,"closable":true,"timestamp":10,"meta":{}}
]
''';

  final String prefix;
  final List<TransactionsModel> transactions;
  late final Map<String, TransactionsModel> byId = {for (final tx in transactions) tx.tid: tx};

  TransactionsTreeFixture._(this.prefix, this.transactions);

  TransactionsModel get root => byId['$prefix-tx0']!;
  TransactionsModel get tx1 => byId['$prefix-tx1']!;
  TransactionsModel get tx2 => byId['$prefix-tx2']!;
  TransactionsModel get tx3 => byId['$prefix-tx3']!;
  TransactionsModel get tx4 => byId['$prefix-tx4']!;
  TransactionsModel get tx5 => byId['$prefix-tx5']!;
  TransactionsModel get tx6 => byId['$prefix-tx6']!;
  TransactionsModel get tx7 => byId['$prefix-tx7']!;
  TransactionsModel get leaf => byId['$prefix-tx8']!;
  TransactionsModel get maxRoot => byId['$prefix-tx9']!;

  factory TransactionsTreeFixture.complex({String prefix = 'complex'}) {
    final imported = TransactionsRulesImport().validateJson(_json);
    final transactions = [
      for (final tx in imported)
        tx.copyWith(tid: '$prefix-${tx.tid}', pid: tx.isRoot ? '0' : '$prefix-${tx.pid}', rid: tx.isRoot ? '0' : '$prefix-${tx.rid}'),
    ];
    return TransactionsTreeFixture._(prefix, transactions);
  }
}

class TransactionsTestContext {
  static var _boxSequence = 0;

  final Box<TransactionsModel> hiveBox;
  final TransactionsRepository repository;
  final TransactionsController controller;

  TransactionsTestContext._(this.hiveBox, this.repository, this.controller);

  static Future<TransactionsTestContext> open(String boxName) async {
    final isolatedBoxName = '${boxName}_${DateTime.now().microsecondsSinceEpoch}_${_boxSequence++}';
    if (!Hive.isAdapterRegistered(1)) {
      Hive.init('./test/database');
      Hive.registerAdapter(TransactionsAdapter());
    }

    final hiveBox = await Hive.openBox<TransactionsModel>(isolatedBoxName);

    final repository = TransactionsRepository()
      ..boxNameDefault = isolatedBoxName
      ..box = HiveBoxFaker<TransactionsModel>(isolatedBoxName, hiveBoxOverride: hiveBox);
    await repository.init();

    final controller = TransactionsController(repository)..start();
    return TransactionsTestContext._(hiveBox, repository, controller);
  }

  Future<void> seed(Iterable<TransactionsModel> transactions) async {
    final items = transactions.toList();
    if (!repository.box.isEmpty) {
      await repository.box.clear();
    }
    await repository.box.addAll(items);
    repository.resetIndexes();
    controller.start();
  }

  Future<void> close() async {
    controller.dispose();
    await hiveBox.close();
    await Hive.deleteBoxFromDisk(repository.boxName);
  }
}
