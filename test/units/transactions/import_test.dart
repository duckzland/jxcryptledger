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
}
