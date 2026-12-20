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
  bool ctp = false;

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
  {"tid":"tx9","rid":"0","pid":"0","srAmount":"2107.101839214921620106120046047953579730613969091712","srId":36645,"rrAmount":"0.127266191291089153004429207673135602572699339075740039250169142912","rrId":1437,"balance":"0.127266191291089153004429207673135602572699339075740039250169142912","status":1,"closable":true,"timestamp":10,"meta":{}},
  {"tid":"tx10","rid":"0","pid":"0","srAmount":"220","srId":999,"rrAmount":"220","rrId":100,"balance":"88","status":2,"closable":false,"timestamp":11,"meta":{}},
  {"tid":"tx11","rid":"tx10","pid":"tx10","srAmount":"0.772317","srId":100,"rrAmount":"0.0707538","rrId":101,"balance":"0","status":0,"closable":false,"timestamp":12,"meta":{}},
  {"tid":"tx12","rid":"tx10","pid":"tx11","srAmount":"0.0707538","srId":101,"rrAmount":"0.856713","rrId":100,"balance":"0","status":0,"closable":false,"timestamp":13,"meta":{}},
  {"tid":"tx13","rid":"tx10","pid":"tx12","srAmount":"0.856713","srId":100,"rrAmount":"146.2465","rrId":102,"balance":"0","status":0,"closable":false,"timestamp":14,"meta":{}},
  {"tid":"tx14","rid":"tx10","pid":"tx13","srAmount":"146.2465","srId":102,"rrAmount":"0.908269","rrId":100,"balance":"0","status":0,"closable":false,"timestamp":15,"meta":{}},
  {"tid":"tx15","rid":"tx10","pid":"tx14","srAmount":"0.908269","srId":100,"rrAmount":"10.713327","rrId":103,"balance":"10.713327","status":2,"closable":false,"timestamp":16,"meta":{}},
  {"tid":"tx16","rid":"tx10","pid":"tx15","srAmount":"0.30252","srId":103,"rrAmount":"59.436092","rrId":104,"balance":"59.436092","status":1,"closable":false,"timestamp":17,"meta":{}},
  {"tid":"tx17","rid":"0","pid":"0","srAmount":"4197","srId":200,"rrAmount":"8541","rrId":201,"balance":"7541","status":2,"closable":false,"timestamp":18,"meta":{}},
  {"tid":"tx18","rid":"tx17","pid":"tx17","srAmount":"1000","srId":201,"rrAmount":"518","rrId":200,"balance":"0","status":0,"closable":false,"timestamp":19,"meta":{}},
  {"tid":"tx19","rid":"tx17","pid":"tx18","srAmount":"518","srId":200,"rrAmount":"60.49561","rrId":202,"balance":"60.49561","status":2,"closable":false,"timestamp":20,"meta":{}},
  {"tid":"tx20","rid":"tx17","pid":"tx19","srAmount":"3.339491","srId":202,"rrAmount":"656.1061","rrId":203,"balance":"656.1061","status":1,"closable":false,"timestamp":21,"meta":{}},
  {"tid":"tx21","rid":"0","pid":"0","srAmount":"21458","srId":399,"rrAmount":"21458","rrId":300,"balance":"20458","status":2,"closable":false,"timestamp":22,"meta":{}},
  {"tid":"tx22","rid":"tx21","pid":"tx21","srAmount":"1000","srId":300,"rrAmount":"158.19","rrId":301,"balance":"0","status":0,"closable":false,"timestamp":23,"meta":{}},
  {"tid":"tx23","rid":"tx21","pid":"tx22","srAmount":"158.19","srId":301,"rrAmount":"132.6026","rrId":302,"balance":"132.6026","status":2,"closable":false,"timestamp":24,"meta":{}},
  {"tid":"tx24","rid":"tx21","pid":"tx23","srAmount":"16.397004","srId":302,"rrAmount":"370.5326","rrId":303,"balance":"370.5326","status":1,"closable":false,"timestamp":25,"meta":{}},
  {"tid":"tx25","rid":"0","pid":"0","srAmount":"591.93","srId":499,"rrAmount":"591.93","rrId":400,"balance":"581.93","status":2,"closable":false,"timestamp":26,"meta":{}},
  {"tid":"tx26","rid":"tx25","pid":"tx25","srAmount":"10","srId":400,"rrAmount":"807.46","rrId":401,"balance":"833.3381","status":2,"closable":false,"timestamp":27,"meta":{}},
  {"tid":"tx27","rid":"tx25","pid":"tx26","srAmount":"62.591094","srId":401,"rrAmount":"1414.41","rrId":402,"balance":"1414.41","status":1,"closable":false,"timestamp":28,"meta":{}},
  {"tid":"tx28","rid":"0","pid":"0","srAmount":"4197","srId":500,"rrAmount":"8541","rrId":501,"balance":"6615.49","status":2,"closable":false,"timestamp":29,"meta":{}},
  {"tid":"tx29","rid":"tx28","pid":"tx28","srAmount":"1925.51","srId":501,"rrAmount":"1301.09","rrId":500,"balance":"1301.09","status":1,"closable":false,"timestamp":30,"meta":{}},
  {"tid":"tx30","rid":"0","pid":"0","srAmount":"4197","srId":600,"rrAmount":"8541","rrId":601,"balance":"7541","status":2,"closable":true,"timestamp":31,"meta":{}},
  {"tid":"tx31","rid":"tx30","pid":"tx30","srAmount":"1000","srId":601,"rrAmount":"1000","rrId":600,"balance":"0","status":0,"closable":true,"timestamp":32,"meta":{}},
  {"tid":"tx32","rid":"tx30","pid":"tx31","srAmount":"1000","srId":600,"rrAmount":"1200","rrId":602,"balance":"0","status":0,"closable":true,"timestamp":33,"meta":{}},
  {"tid":"tx33","rid":"tx30","pid":"tx32","srAmount":"1200","srId":602,"rrAmount":"784","rrId":600,"balance":"0","status":0,"closable":false,"timestamp":34,"meta":{}},
  {"tid":"tx34","rid":"tx30","pid":"tx33","srAmount":"784","srId":600,"rrAmount":"1200","rrId":603,"balance":"0","status":0,"closable":true,"timestamp":35,"meta":{}},
  {"tid":"tx35","rid":"tx30","pid":"tx34","srAmount":"1200","srId":603,"rrAmount":"1100","rrId":600,"balance":"0","status":3,"closable":true,"timestamp":36,"meta":{}},
  {"tid":"tx36","rid":"tx30","pid":"tx33","srAmount":"600","srId":600,"rrAmount":"800","rrId":604,"balance":"800","status":1,"closable":false,"timestamp":37,"meta":{}}
]
''';

  final String prefix;
  final List<TransactionsModel> transactions;
  late final Map<String, TransactionsModel> byId = {for (final tx in transactions) tx.tid: tx};

  TransactionsTreeFixture._(this.prefix, this.transactions);

  // Case #1: Canonical multi-hop tree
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

  // Case #2: Multi-round-trip take-profit leaf
  TransactionsModel get tx10 => byId['$prefix-tx10']!;
  TransactionsModel get tx11 => byId['$prefix-tx11']!;
  TransactionsModel get tx12 => byId['$prefix-tx12']!;
  TransactionsModel get tx13 => byId['$prefix-tx13']!;
  TransactionsModel get tx14 => byId['$prefix-tx14']!;
  TransactionsModel get tx15 => byId['$prefix-tx15']!;
  TransactionsModel get tx16 => byId['$prefix-tx16']!;

  // Case #3: Round-trip take-profit leaf
  TransactionsModel get tx17 => byId['$prefix-tx17']!;
  TransactionsModel get tx18 => byId['$prefix-tx18']!;
  TransactionsModel get tx19 => byId['$prefix-tx19']!;
  TransactionsModel get tx20 => byId['$prefix-tx20']!;

  // Case #4: Cross-asset take-profit leaf
  TransactionsModel get tx21 => byId['$prefix-tx21']!;
  TransactionsModel get tx22 => byId['$prefix-tx22']!;
  TransactionsModel get tx23 => byId['$prefix-tx23']!;
  TransactionsModel get tx24 => byId['$prefix-tx24']!;

  // Case #5: Surplus balance (balance > rrAmount) take-profit leaf
  TransactionsModel get tx25 => byId['$prefix-tx25']!;
  TransactionsModel get tx26 => byId['$prefix-tx26']!;
  TransactionsModel get tx27 => byId['$prefix-tx27']!;

  // Case #6: Direct root-to-leaf active position
  TransactionsModel get tx28 => byId['$prefix-tx28']!;
  TransactionsModel get tx29 => byId['$prefix-tx29']!;

  // Case #7: Multi-branch tree with intermediate ancestor child-sum deficit
  TransactionsModel get tx30 => byId['$prefix-tx30']!;
  TransactionsModel get tx31 => byId['$prefix-tx31']!;
  TransactionsModel get tx32 => byId['$prefix-tx32']!;
  TransactionsModel get tx33 => byId['$prefix-tx33']!;
  TransactionsModel get tx34 => byId['$prefix-tx34']!;
  TransactionsModel get tx35 => byId['$prefix-tx35']!;
  TransactionsModel get tx36 => byId['$prefix-tx36']!;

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
