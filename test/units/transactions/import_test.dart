import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:jxledger/app/exceptions.dart';
import 'package:jxledger/features/transactions/model.dart';
import 'package:jxledger/features/transactions/rules/import.dart';

import 'support.dart';

void main() {
  late TransactionsTreeFixture tree;
  final List<PerformanceResult> report = [];
  final rule = TransactionsRulesImport();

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

  Matcher throwsImportCode(int code) => throwsA(isA<ValidationException>().having((e) => e.code, 'code', code));

  group('canonical snapshot and performance', () {
    test('accepts the canonical fixture tree (Cases #1–#7)', () {
      final json = canonicalSnapshot();
      final imported = rule.validateJson(json);

      expect(imported.map((tx) => tx.tid), tree.transactions.map((tx) => tx.tid));
      report.add(measure('validateJson', () => rule.validateJson(json)));
    });
  });

  group('JSON structure and tree integrity', () {
    test('rejects non-list JSON', () {
      expect(() => rule.validateJson('{"tid": "r"}'), throwsImportCode(AppErrorCode.txImportInvalidJSON));
    });

    test('rejects duplicate tid', () {
      const json = '''
        [
          {"tid": "r", "pid": "0", "rid": "0", "srId": 1, "rrId": 2, "srAmount": "100", "rrAmount": "200", "balance": "200", "status": 1, "closable": false, "timestamp": 1, "meta": {}},
          {"tid": "r", "pid": "0", "rid": "0", "srId": 1, "rrId": 2, "srAmount": "100", "rrAmount": "200", "balance": "200", "status": 1, "closable": false, "timestamp": 2, "meta": {}}
        ]
      ''';
      expect(() => rule.validateJson(json), throwsImportCode(AppErrorCode.txImportDuplicateTid));
    });

    test('rejects missing parent tid and circular parent references', () {
      const missingParent = '''
        [
          {"tid": "r", "pid": "0", "rid": "0", "srId": 1, "rrId": 2, "srAmount": "100", "rrAmount": "200", "balance": "200", "status": 1, "closable": false, "timestamp": 1, "meta": {}},
          {"tid": "c1", "pid": "missing", "rid": "r", "srId": 2, "rrId": 1, "srAmount": "50", "rrAmount": "50", "balance": "50", "status": 1, "closable": false, "timestamp": 2, "meta": {}}
        ]
      ''';
      const circular = '''
        [
          {"tid": "r", "pid": "0", "rid": "0", "srId": 1, "rrId": 2, "srAmount": "100", "rrAmount": "200", "balance": "200", "status": 1, "closable": false, "timestamp": 1, "meta": {}},
          {"tid": "a", "pid": "b", "rid": "r", "srId": 2, "rrId": 1, "srAmount": "50", "rrAmount": "50", "balance": "50", "status": 1, "closable": false, "timestamp": 2, "meta": {}},
          {"tid": "b", "pid": "a", "rid": "r", "srId": 1, "rrId": 2, "srAmount": "50", "rrAmount": "50", "balance": "50", "status": 1, "closable": false, "timestamp": 3, "meta": {}}
        ]
      ''';

      expect(() => rule.validateJson(missingParent), throwsImportCode(AppErrorCode.txImportInvalidParent));
      expect(() => rule.validateJson(circular), throwsImportCode(AppErrorCode.txImportInvalidParent));
    });

    test('rejects invalid rid or mismatched child srId', () {
      const badRid = '''
        [
          {"tid": "r", "pid": "0", "rid": "0", "srId": 1, "rrId": 2, "srAmount": "100", "rrAmount": "200", "balance": "200", "status": 1, "closable": false, "timestamp": 1, "meta": {}},
          {"tid": "c1", "pid": "r", "rid": "bad_rid", "srId": 2, "rrId": 1, "srAmount": "50", "rrAmount": "50", "balance": "50", "status": 1, "closable": false, "timestamp": 2, "meta": {}}
        ]
      ''';
      final badSrId = tree.leaf.copyWith(srId: tree.leaf.srId + 1);

      expect(() => rule.validateJson(badRid), throwsImportCode(AppErrorCode.txImportInvalidRid));
      expect(() => rule.validateJson(canonicalSnapshot(replacement: badSrId)), throwsImportCode(AppErrorCode.txImportSrIdMismatch));
    });
  });

  group('amounts and returned-balance routing', () {
    test('rejects child srAmount exceeding parent available balance (single child and unclosed sibling)', () {
      const singleChildExceeds = '''
        [
          {"tid": "r", "pid": "0", "rid": "0", "srId": 1, "rrId": 2, "srAmount": "100", "rrAmount": "200", "balance": "0", "status": 0, "closable": false, "timestamp": 1, "meta": {}},
          {"tid": "c1", "pid": "r", "rid": "r", "srId": 2, "rrId": 1, "srAmount": "250", "rrAmount": "100", "balance": "100", "status": 1, "closable": false, "timestamp": 2, "meta": {}}
        ]
      ''';
      final unclosedReturnBranch = tree.tx35.copyWith(status: 1, balance: tree.tx35.rrAmount, closable: true);

      expect(() => rule.validateJson(singleChildExceeds), throwsImportCode(AppErrorCode.txImportSrAmountExceedsParent));
      expect(
        () => rule.validateJson(canonicalSnapshot(replacement: unclosedReturnBranch)),
        throwsImportCode(AppErrorCode.txImportChildAmountSumExceeded),
      );
    });

    test('accepts closed-branch returns at profit or loss re-spent by root', () {
      const profitReturn = '''
        [
          {"tid": "r", "pid": "0", "rid": "0", "srId": 1, "rrId": 2, "srAmount": "1000", "rrAmount": "2000", "balance": "500", "status": 2, "closable": false, "timestamp": 1, "meta": {}},
          {"tid": "c1", "pid": "r", "rid": "r", "srId": 2, "rrId": 1, "srAmount": "1500", "rrAmount": "1000", "balance": "0", "status": 0, "closable": false, "timestamp": 2, "meta": {}},
          {"tid": "gc1", "pid": "c1", "rid": "r", "srId": 1, "rrId": 2, "srAmount": "1000", "rrAmount": "1800", "balance": "0", "status": 3, "closable": false, "timestamp": 3, "meta": {}},
          {"tid": "c2", "pid": "r", "rid": "r", "srId": 2, "rrId": 1, "srAmount": "1800", "rrAmount": "1200", "balance": "1200", "status": 1, "closable": false, "timestamp": 4, "meta": {}}
        ]
      ''';
      const lossReturn = '''
        [
          {"tid": "r", "pid": "0", "rid": "0", "srId": 1, "rrId": 2, "srAmount": "1000", "rrAmount": "2000", "balance": "0", "status": 0, "closable": false, "timestamp": 1, "meta": {}},
          {"tid": "c1", "pid": "r", "rid": "r", "srId": 2, "rrId": 1, "srAmount": "1500", "rrAmount": "1000", "balance": "0", "status": 0, "closable": false, "timestamp": 2, "meta": {}},
          {"tid": "gc1", "pid": "c1", "rid": "r", "srId": 1, "rrId": 2, "srAmount": "1000", "rrAmount": "1200", "balance": "0", "status": 3, "closable": false, "timestamp": 3, "meta": {}},
          {"tid": "c2", "pid": "r", "rid": "r", "srId": 2, "rrId": 1, "srAmount": "1700", "rrAmount": "1100", "balance": "1100", "status": 1, "closable": false, "timestamp": 4, "meta": {}}
        ]
      ''';

      expect(() => rule.validateJson(profitReturn), returnsNormally);
      expect(() => rule.validateJson(lossReturn), returnsNormally);
    });

    test('routes returned balance to lower matching ancestor first and spills surplus upward', () {
      const partialIntermediateParent = '''
        [
          {"tid": "r", "pid": "0", "rid": "0", "srId": 1, "rrId": 2, "srAmount": "1000", "rrAmount": "2000", "balance": "1500", "status": 2, "closable": false, "timestamp": 1, "meta": {}},
          {"tid": "c1", "pid": "r", "rid": "r", "srId": 2, "rrId": 1, "srAmount": "500", "rrAmount": "205.803", "balance": "4.873", "status": 2, "closable": false, "timestamp": 2, "meta": {}},
          {"tid": "gc1", "pid": "c1", "rid": "r", "srId": 1, "rrId": 2, "srAmount": "205.803", "rrAmount": "300", "balance": "0", "status": 0, "closable": true, "timestamp": 3, "meta": {}},
          {"tid": "ggc1", "pid": "gc1", "rid": "r", "srId": 2, "rrId": 1, "srAmount": "300", "rrAmount": "280", "balance": "0", "status": 3, "closable": true, "timestamp": 4, "meta": {}},
          {"tid": "c1b", "pid": "c1", "rid": "r", "srId": 1, "rrId": 2, "srAmount": "275.127", "rrAmount": "400", "balance": "400", "status": 1, "closable": false, "timestamp": 5, "meta": {}}
        ]
      ''';
      const multiAncestorSpillover = '''
        [
          {"tid": "r", "pid": "0", "rid": "0", "srId": 1, "rrId": 2, "srAmount": "4197", "rrAmount": "8541", "balance": "7541", "status": 2, "closable": false, "timestamp": 1, "meta": {}},
          {"tid": "mid1", "pid": "r", "rid": "r", "srId": 2, "rrId": 1, "srAmount": "1000", "rrAmount": "784", "balance": "0", "status": 0, "closable": false, "timestamp": 2, "meta": {}},
          {"tid": "mid2", "pid": "mid1", "rid": "r", "srId": 1, "rrId": 2, "srAmount": "1008.873", "rrAmount": "1433", "balance": "0", "status": 0, "closable": true, "timestamp": 3, "meta": {}},
          {"tid": "target", "pid": "mid2", "rid": "r", "srId": 2, "rrId": 1, "srAmount": "250", "rrAmount": "205.803", "balance": "0", "status": 0, "closable": true, "timestamp": 4, "meta": {}},
          {"tid": "c1", "pid": "target", "rid": "r", "srId": 1, "rrId": 2, "srAmount": "205.803", "rrAmount": "360.28", "balance": "0", "status": 0, "closable": true, "timestamp": 5, "meta": {}},
          {"tid": "gc1", "pid": "c1", "rid": "r", "srId": 2, "rrId": 1, "srAmount": "360.28", "rrAmount": "500", "balance": "0", "status": 3, "closable": false, "timestamp": 6, "meta": {}},
          {"tid": "c2", "pid": "target", "rid": "r", "srId": 1, "rrId": 3, "srAmount": "205.803", "rrAmount": "0.177", "balance": "0.177", "status": 1, "closable": false, "timestamp": 7, "meta": {}},
          {"tid": "c3", "pid": "target", "rid": "r", "srId": 1, "rrId": 4, "srAmount": "69.324", "rrAmount": "64.197", "balance": "64.197", "status": 4, "closable": false, "timestamp": 8, "meta": {}}
        ]
      ''';

      expect(() => rule.validateJson(partialIntermediateParent), returnsNormally);
      expect(() => rule.validateJson(multiAncestorSpillover), returnsNormally);
    });
  });

  group('status and closable invariants', () {
    test('rejects balance/status mismatches', () {
      const zeroBalanceActive = '''
        [{"tid": "r", "pid": "0", "rid": "0", "srId": 1, "rrId": 2, "srAmount": "100", "rrAmount": "200", "balance": "0", "status": 1, "closable": false, "timestamp": 1, "meta": {}}]
      ''';
      const partialWithoutPartialStatus = '''
        [
          {"tid": "r", "pid": "0", "rid": "0", "srId": 1, "rrId": 2, "srAmount": "100", "rrAmount": "200", "balance": "100", "status": 1, "closable": false, "timestamp": 1, "meta": {}},
          {"tid": "c1", "pid": "r", "rid": "r", "srId": 2, "rrId": 1, "srAmount": "100", "rrAmount": "50", "balance": "50", "status": 1, "closable": false, "timestamp": 2, "meta": {}}
        ]
      ''';
      const nonZeroBalanceInactive = '''
        [{"tid": "r", "pid": "0", "rid": "0", "srId": 1, "rrId": 2, "srAmount": "100", "rrAmount": "200", "balance": "200", "status": 0, "closable": false, "timestamp": 1, "meta": {}}]
      ''';

      expect(() => rule.validateJson(zeroBalanceActive), throwsImportCode(AppErrorCode.txImportZeroBalanceNotInactive));
      expect(() => rule.validateJson(partialWithoutPartialStatus), throwsImportCode(AppErrorCode.txImportNonZeroBalanceNotPartial));
      expect(() => rule.validateJson(nonZeroBalanceInactive), throwsImportCode(AppErrorCode.txImportNonZeroBalanceNotActive));
    });

    test('rejects invalid closable state on active transactions', () {
      const falseClosableOnActive = '''
        [
          {"tid": "r", "pid": "0", "rid": "0", "srId": 1, "rrId": 2, "srAmount": "100", "rrAmount": "200", "balance": "150", "status": 2, "closable": false, "timestamp": 1, "meta": {}},
          {"tid": "c1", "pid": "r", "rid": "r", "srId": 2, "rrId": 1, "srAmount": "50", "rrAmount": "50", "balance": "0", "status": 3, "closable": false, "timestamp": 2, "meta": {}},
          {"tid": "gc1", "pid": "c1", "rid": "r", "srId": 1, "rrId": 2, "srAmount": "50", "rrAmount": "60", "balance": "60", "status": 1, "closable": false, "timestamp": 3, "meta": {}}
        ]
      ''';
      const trueClosableWithoutTarget = '''
        [
          {"tid": "r", "pid": "0", "rid": "0", "srId": 1, "rrId": 2, "srAmount": "100", "rrAmount": "200", "balance": "100", "status": 2, "closable": false, "timestamp": 1, "meta": {}},
          {"tid": "c1", "pid": "r", "rid": "r", "srId": 2, "rrId": 1, "srAmount": "100", "rrAmount": "50", "balance": "50", "status": 1, "closable": true, "timestamp": 2, "meta": {}}
        ]
      ''';

      expect(() => rule.validateJson(falseClosableOnActive), throwsImportCode(AppErrorCode.txImportInvalidClosableState));
      expect(() => rule.validateJson(trueClosableWithoutTarget), throwsImportCode(AppErrorCode.txImportInvalidClosableState));
    });

    test('silently repairs stale closable=true on closed and inactive transactions', () {
      const json = '''
        [
          {"tid": "r", "pid": "0", "rid": "0", "srId": 1, "rrId": 2, "srAmount": "100", "rrAmount": "200", "balance": "150", "status": 2, "closable": false, "timestamp": 1, "meta": {}},
          {"tid": "c1", "pid": "r", "rid": "r", "srId": 2, "rrId": 3, "srAmount": "50", "rrAmount": "50", "balance": "0", "status": 3, "closable": true, "timestamp": 2, "meta": {}},
          {"tid": "gc1", "pid": "c1", "rid": "r", "srId": 3, "rrId": 2, "srAmount": "50", "rrAmount": "60", "balance": "0", "status": 0, "closable": true, "timestamp": 3, "meta": {}}
        ]
      ''';

      final repaired = rule.validateJson(json);

      expect(repaired.firstWhere((tx) => tx.tid == 'c1').closable, isFalse);
      expect(repaired.firstWhere((tx) => tx.tid == 'gc1').closable, isFalse);
    });
  });
}
