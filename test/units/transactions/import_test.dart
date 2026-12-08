import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:jxledger/app/exceptions.dart';
import 'package:jxledger/features/transactions/model.dart';
import 'package:jxledger/features/transactions/rules/import.dart';

import 'support.dart';

void main() {
  late TransactionsTreeFixture tree;
  final List<PerformanceResult> report = [];

  setUp(() {
    tree = TransactionsTreeFixture.complex();
  });

  tearDownAll(() {
    if (report.isNotEmpty) {
      reportPerformance('Transaction Import Test', report);
    }
  });

  String canonicalSnapshot({TransactionsModel? replacement}) =>
      jsonEncode([for (final tx in tree.transactions) (tx.tid == replacement?.tid ? replacement! : tx).toJson()]);

  test('accepts the canonical transaction tree snapshot', () {
    final imported = TransactionsRulesImport().validateJson(canonicalSnapshot());

    expect(imported.map((tx) => tx.tid), tree.transactions.map((tx) => tx.tid));
  });

  test('rejects a child whose source account differs from its canonical parent', () {
    final invalidLeaf = tree.leaf.copyWith(srId: tree.leaf.srId + 1);

    expect(
      () => TransactionsRulesImport().validateJson(canonicalSnapshot(replacement: invalidLeaf)),
      throwsA(isA<ValidationException>().having((error) => error.code, 'code', AppErrorCode.txImportSrIdMismatch)),
    );
  });

  test('profiles import validation of the canonical tree', () {
    final rule = TransactionsRulesImport();
    final json = canonicalSnapshot();

    expect(rule.validateJson(json), hasLength(tree.transactions.length));
    report.add(measure('validateJson', () => rule.validateJson(json)));
  });

  test('accepts when child closes with profit and parent re-spends returned funds', () {
    const json = '''
      [
        {"tid": "r", "pid": "0", "rid": "0", "srId": 1, "rrId": 2, "srAmount": "1000", "rrAmount": "2000", "balance": "500", "status": 2, "closable": false, "timestamp": 1700000001000, "meta": {}},
        {"tid": "c1", "pid": "r", "rid": "r", "srId": 2, "rrId": 1, "srAmount": "1500", "rrAmount": "1000", "balance": "0", "status": 0, "closable": false, "timestamp": 1700000002000, "meta": {}},
        {"tid": "gc1", "pid": "c1", "rid": "r", "srId": 1, "rrId": 2, "srAmount": "1000", "rrAmount": "1800", "balance": "0", "status": 3, "closable": true, "timestamp": 1700000003000, "meta": {}},
        {"tid": "c2", "pid": "r", "rid": "r", "srId": 2, "rrId": 1, "srAmount": "1800", "rrAmount": "1200", "balance": "1200", "status": 1, "closable": false, "timestamp": 1700000004000, "meta": {}}
      ]
      ''';

    expect(() => TransactionsRulesImport().validateJson(json), returnsNormally);
  });

  test('accepts when child closes at a LOSS and parent re-spends the partial returned funds', () {
    const json = '''
      [
        {"tid": "r", "pid": "0", "rid": "0", "srId": 1, "rrId": 2, "srAmount": "1000", "rrAmount": "2000", "balance": "0", "status": 0, "closable": false, "timestamp": 1700000001000, "meta": {}},
        {"tid": "c1", "pid": "r", "rid": "r", "srId": 2, "rrId": 1, "srAmount": "1500", "rrAmount": "1000", "balance": "0", "status": 0, "closable": false, "timestamp": 1700000002000, "meta": {}},
        {"tid": "gc1", "pid": "c1", "rid": "r", "srId": 1, "rrId": 2, "srAmount": "1000", "rrAmount": "1200", "balance": "0", "status": 3, "closable": true, "timestamp": 1700000003000, "meta": {}},
        {"tid": "c2", "pid": "r", "rid": "r", "srId": 2, "rrId": 1, "srAmount": "1700", "rrAmount": "1100", "balance": "1100", "status": 1, "closable": false, "timestamp": 1700000004000, "meta": {}}
      ]
      ''';

    expect(() => TransactionsRulesImport().validateJson(json), returnsNormally);
  });

  test('accepts when intermediate parent receives returned funds instead of root', () {
    const json = '''
      [
        {"tid": "r", "pid": "0", "rid": "0", "srId": 1, "rrId": 2, "srAmount": "1000", "rrAmount": "2000", "balance": "1500", "status": 2, "closable": false, "timestamp": 1700000001000, "meta": {}},
        {"tid": "c1", "pid": "r", "rid": "r", "srId": 2, "rrId": 1, "srAmount": "500", "rrAmount": "205.803", "balance": "4.873", "status": 2, "closable": false, "timestamp": 1700000002000, "meta": {}},
        {"tid": "gc1", "pid": "c1", "rid": "r", "srId": 1, "rrId": 2, "srAmount": "205.803", "rrAmount": "300", "balance": "0", "status": 0, "closable": true, "timestamp": 1700000003000, "meta": {}},
        {"tid": "ggc1", "pid": "gc1", "rid": "r", "srId": 2, "rrId": 1, "srAmount": "300", "rrAmount": "280", "balance": "0", "status": 3, "closable": true, "timestamp": 1700000004000, "meta": {}},
        {"tid": "c1b", "pid": "c1", "rid": "r", "srId": 1, "rrId": 2, "srAmount": "275.127", "rrAmount": "400", "balance": "400", "status": 1, "closable": false, "timestamp": 1700000005000, "meta": {}}
      ]
      ''';

    expect(() => TransactionsRulesImport().validateJson(json), returnsNormally);
  });

  test('rejects non-list JSON', () {
    expect(
      () => TransactionsRulesImport().validateJson('{"tid": "r"}'),
      throwsA(isA<ValidationException>().having((e) => e.code, 'code', AppErrorCode.txImportInvalidJSON)),
    );
  });

  test('rejects duplicate tid', () {
    const json = '''
      [
        {"tid": "r", "pid": "0", "rid": "0", "srId": 1, "rrId": 2, "srAmount": "100", "rrAmount": "200", "balance": "200", "status": 1, "closable": false, "timestamp": 1700000001000, "meta": {}},
        {"tid": "r", "pid": "0", "rid": "0", "srId": 1, "rrId": 2, "srAmount": "100", "rrAmount": "200", "balance": "200", "status": 1, "closable": false, "timestamp": 1700000002000, "meta": {}}
      ]
      ''';

    expect(
      () => TransactionsRulesImport().validateJson(json),
      throwsA(isA<ValidationException>().having((e) => e.code, 'code', AppErrorCode.txImportDuplicateTid)),
    );
  });

  test('rejects missing parent tid', () {
    const json = '''
      [
        {"tid": "r", "pid": "0", "rid": "0", "srId": 1, "rrId": 2, "srAmount": "100", "rrAmount": "200", "balance": "200", "status": 1, "closable": false, "timestamp": 1700000001000, "meta": {}},
        {"tid": "c1", "pid": "missing", "rid": "r", "srId": 2, "rrId": 1, "srAmount": "50", "rrAmount": "50", "balance": "50", "status": 1, "closable": false, "timestamp": 1700000002000, "meta": {}}
      ]
      ''';

    expect(
      () => TransactionsRulesImport().validateJson(json),
      throwsA(isA<ValidationException>().having((e) => e.code, 'code', AppErrorCode.txImportInvalidParent)),
    );
  });

  test('rejects circular parent reference', () {
    const json = '''
      [
        {"tid": "r", "pid": "0", "rid": "0", "srId": 1, "rrId": 2, "srAmount": "100", "rrAmount": "200", "balance": "200", "status": 1, "closable": false, "timestamp": 1700000001000, "meta": {}},
        {"tid": "a", "pid": "b", "rid": "r", "srId": 2, "rrId": 1, "srAmount": "50", "rrAmount": "50", "balance": "50", "status": 1, "closable": false, "timestamp": 1700000002000, "meta": {}},
        {"tid": "b", "pid": "a", "rid": "r", "srId": 1, "rrId": 2, "srAmount": "50", "rrAmount": "50", "balance": "50", "status": 1, "closable": false, "timestamp": 1700000003000, "meta": {}}
      ]
      ''';

    expect(
      () => TransactionsRulesImport().validateJson(json),
      throwsA(isA<ValidationException>().having((e) => e.code, 'code', AppErrorCode.txImportInvalidParent)),
    );
  });

  test('rejects invalid rid', () {
    const json = '''
      [
        {"tid": "r", "pid": "0", "rid": "0", "srId": 1, "rrId": 2, "srAmount": "100", "rrAmount": "200", "balance": "200", "status": 1, "closable": false, "timestamp": 1700000001000, "meta": {}},
        {"tid": "c1", "pid": "r", "rid": "bad_rid", "srId": 2, "rrId": 1, "srAmount": "50", "rrAmount": "50", "balance": "50", "status": 1, "closable": false, "timestamp": 1700000002000, "meta": {}}
      ]
      ''';

    expect(
      () => TransactionsRulesImport().validateJson(json),
      throwsA(isA<ValidationException>().having((e) => e.code, 'code', AppErrorCode.txImportInvalidRid)),
    );
  });

  test('rejects single child srAmount exceeding parent available amount', () {
    const json = '''
      [
        {"tid": "r", "pid": "0", "rid": "0", "srId": 1, "rrId": 2, "srAmount": "100", "rrAmount": "200", "balance": "0", "status": 0, "closable": false, "timestamp": 1700000001000, "meta": {}},
        {"tid": "c1", "pid": "r", "rid": "r", "srId": 2, "rrId": 1, "srAmount": "250", "rrAmount": "100", "balance": "100", "status": 1, "closable": false, "timestamp": 1700000002000, "meta": {}}
      ]
      ''';

    expect(
      () => TransactionsRulesImport().validateJson(json),
      throwsA(isA<ValidationException>().having((e) => e.code, 'code', AppErrorCode.txImportSrAmountExceedsParent)),
    );
  });

  test('rejects zero balance when status is not inactive or closed', () {
    const json = '''
      [
        {"tid": "r", "pid": "0", "rid": "0", "srId": 1, "rrId": 2, "srAmount": "100", "rrAmount": "200", "balance": "0", "status": 1, "closable": false, "timestamp": 1700000001000, "meta": {}}
      ]
      ''';

    expect(
      () => TransactionsRulesImport().validateJson(json),
      throwsA(isA<ValidationException>().having((e) => e.code, 'code', AppErrorCode.txImportZeroBalanceNotInactive)),
    );
  });

  test('rejects non-zero balance with active child when status is not partial', () {
    const json = '''
      [
        {"tid": "r", "pid": "0", "rid": "0", "srId": 1, "rrId": 2, "srAmount": "100", "rrAmount": "200", "balance": "100", "status": 1, "closable": false, "timestamp": 1700000001000, "meta": {}},
        {"tid": "c1", "pid": "r", "rid": "r", "srId": 2, "rrId": 1, "srAmount": "100", "rrAmount": "50", "balance": "50", "status": 1, "closable": false, "timestamp": 1700000002000, "meta": {}}
      ]
      ''';

    expect(
      () => TransactionsRulesImport().validateJson(json),
      throwsA(isA<ValidationException>().having((e) => e.code, 'code', AppErrorCode.txImportNonZeroBalanceNotPartial)),
    );
  });

  test('rejects non-zero balance without active children when status is inactive or closed', () {
    const json = '''
      [
        {"tid": "r", "pid": "0", "rid": "0", "srId": 1, "rrId": 2, "srAmount": "100", "rrAmount": "200", "balance": "200", "status": 0, "closable": false, "timestamp": 1700000001000, "meta": {}}
      ]
      ''';

    expect(
      () => TransactionsRulesImport().validateJson(json),
      throwsA(isA<ValidationException>().having((e) => e.code, 'code', AppErrorCode.txImportNonZeroBalanceNotActive)),
    );
  });

  test('rejects tampered closable state', () {
    const json = '''
      [
        {"tid": "r", "pid": "0", "rid": "0", "srId": 1, "rrId": 2, "srAmount": "100", "rrAmount": "200", "balance": "100", "status": 2, "closable": false, "timestamp": 1700000001000, "meta": {}},
        {"tid": "c1", "pid": "r", "rid": "r", "srId": 2, "rrId": 1, "srAmount": "100", "rrAmount": "50", "balance": "50", "status": 1, "closable": true, "timestamp": 1700000002000, "meta": {}}
      ]
      ''';

    expect(
      () => TransactionsRulesImport().validateJson(json),
      throwsA(isA<ValidationException>().having((e) => e.code, 'code', AppErrorCode.txImportInvalidClosableState)),
    );
  });

  test('routes returned balance to lower matching ancestor when multiple ancestors share rrId', () {
    const json = '''
      [
        {"tid": "r", "pid": "0", "rid": "0", "srId": 1, "rrId": 2, "srAmount": "4197", "rrAmount": "8541", "balance": "7541", "status": 2, "closable": false, "timestamp": 1700000001000, "meta": {}},
        {"tid": "mid1", "pid": "r", "rid": "r", "srId": 2, "rrId": 1, "srAmount": "1000", "rrAmount": "784", "balance": "0", "status": 0, "closable": false, "timestamp": 1700000002000, "meta": {}},
        {"tid": "mid2", "pid": "mid1", "rid": "r", "srId": 1, "rrId": 2, "srAmount": "784", "rrAmount": "1433", "balance": "0", "status": 0, "closable": true, "timestamp": 1700000003000, "meta": {}},
        {"tid": "target", "pid": "mid2", "rid": "r", "srId": 2, "rrId": 1, "srAmount": "250", "rrAmount": "205.803", "balance": "0", "status": 0, "closable": true, "timestamp": 1700000004000, "meta": {}},
        {"tid": "c1", "pid": "target", "rid": "r", "srId": 1, "rrId": 2, "srAmount": "205.803", "rrAmount": "360.28", "balance": "0", "status": 0, "closable": true, "timestamp": 1700000005000, "meta": {}},
        {"tid": "gc1", "pid": "c1", "rid": "r", "srId": 2, "rrId": 1, "srAmount": "360.28", "rrAmount": "275.127", "balance": "0", "status": 3, "closable": true, "timestamp": 1700000006000, "meta": {}},
        {"tid": "c2", "pid": "target", "rid": "r", "srId": 1, "rrId": 3, "srAmount": "205.803", "rrAmount": 0.177, "balance": "0.177", "status": 1, "closable": false, "timestamp": 1700000007000, "meta": {}},
        {"tid": "c3", "pid": "target", "rid": "r", "srId": 1, "rrId": 4, "srAmount": "69.324", "rrAmount": "64.197", "balance": "64.197", "status": 4, "closable": false, "timestamp": 1700000008000, "meta": {}}
      ]
      ''';

    expect(() => TransactionsRulesImport().validateJson(json), returnsNormally);
  });

  test('silently repairs stale closable true on closed and inactive transactions', () {
    const json = '''
      [
        {"tid": "r", "pid": "0", "rid": "0", "srId": 1, "rrId": 2, "srAmount": "100", "rrAmount": "200", "balance": "150", "status": 2, "closable": false, "timestamp": 1700000001000, "meta": {}},
        {"tid": "c1", "pid": "r", "rid": "r", "srId": 2, "rrId": 3, "srAmount": "50", "rrAmount": "50", "balance": "0", "status": 3, "closable": true, "timestamp": 1700000002000, "meta": {}},
        {"tid": "gc1", "pid": "c1", "rid": "r", "srId": 3, "rrId": 2, "srAmount": "50", "rrAmount": "60", "balance": "0", "status": 0, "closable": true, "timestamp": 1700000003000, "meta": {}}
      ]
      ''';

    final repaired = TransactionsRulesImport().validateJson(json);

    expect(repaired.firstWhere((tx) => tx.tid == 'c1').closable, isFalse);
    expect(repaired.firstWhere((tx) => tx.tid == 'gc1').closable, isFalse);
  });

  test('still rejects invalid closable state on active transactions', () {
    const json = '''
      [
        {"tid": "r", "pid": "0", "rid": "0", "srId": 1, "rrId": 2, "srAmount": "100", "rrAmount": "200", "balance": "150", "status": 2, "closable": false, "timestamp": 1700000001000, "meta": {}},
        {"tid": "c1", "pid": "r", "rid": "r", "srId": 2, "rrId": 1, "srAmount": "50", "rrAmount": "50", "balance": "0", "status": 3, "closable": false, "timestamp": 1700000002000, "meta": {}},
        {"tid": "gc1", "pid": "c1", "rid": "r", "srId": 1, "rrId": 2, "srAmount": "50", "rrAmount": "60", "balance": "60", "status": 1, "closable": false, "timestamp": 1700000003000, "meta": {}}
      ]
      ''';

    expect(
      () => TransactionsRulesImport().validateJson(json),
      throwsA(isA<ValidationException>().having((e) => e.code, 'code', AppErrorCode.txImportInvalidClosableState)),
    );
  });
}
