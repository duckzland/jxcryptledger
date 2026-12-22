import 'dart:convert';

import '../../../app/exceptions.dart';
import '../../../core/decimal.dart';

import '../calculations.dart';
import '../helper.dart';
import '../model.dart';

class TransactionsRulesImport {
  TransactionsRulesImport();

  final _calc = const TransactionCalculation();

  List<TransactionsModel> validateJson(String rawJson) {
    final decoded = jsonDecode(rawJson);
    if (decoded is! List) {
      throw ValidationException(
        AppErrorCode.txImportInvalidJSON,
        "Invalid JSON format",
        "The selected file is not a valid transaction backup.",
      );
    }

    final List<TransactionsModel> txs = [];
    final Map<String, TransactionsModel> byTid = {};
    final Map<String, List<TransactionsModel>> byPid = {};
    final Map<String, Map<String, TransactionsModel>> byRid = {};

    // Stage1: decode and do model sanity
    for (final item in decoded) {
      TransactionsModel tx = TransactionsModel.fromJson(item);

      if (!tx.isRoot && !tx.isLeaf) {
        throw ValidationException(
          AppErrorCode.txImportInvalidRootStructure,
          "Invalid root structure for ${tx.tid}",
          "A transaction has an invalid hierarchy structure.",
        );
      }

      if (tx.pid == tx.tid) {
        throw ValidationException(
          AppErrorCode.txImportInvalidParent,
          "Circular parent reference detected for ${tx.tid}",
          "A transaction links back to itself.",
        );
      }

      if (tx.balance == CoreDecimal.zero && !tx.isInactive && !tx.isClosed) {
        throw ValidationException(
          AppErrorCode.txImportZeroBalanceNotInactive,
          "Zero balance must be inactive for ${tx.tid}",
          "A zero-balance transaction has an invalid status.",
        );
      }

      if (byTid.containsKey(tx.tid)) {
        throw ValidationException(
          AppErrorCode.txImportDuplicateTid,
          "Duplicate TID detected: ${tx.tid}",
          "Duplicate transaction entries were found in the file.",
        );
      }

      if (!tx.isActive && !tx.isRoot) {
        if (tx.closable) {
          tx = tx.copyWith(closable: false);
        }
      }

      txs.add(tx);
      byTid[tx.tid] = tx;
    }

    // Stage2: create index and check against bad tree
    for (final tx in txs) {
      if (tx.pid.isNotEmpty && tx.pid != '0' && !byTid.containsKey(tx.pid)) {
        throw ValidationException(
          AppErrorCode.txImportInvalidParent,
          "Invalid parent: ${tx.pid} for ${tx.tid}",
          "A linked parent transaction is missing from the file.",
        );
      }

      if (tx.rid.isNotEmpty && tx.rid != '0' && !byTid.containsKey(tx.rid)) {
        throw ValidationException(
          AppErrorCode.txImportInvalidRid,
          "Invalid rid: ${tx.rid} for ${tx.tid}",
          "A root transaction record is missing from the file.",
        );
      }

      final visited = <String>{tx.tid};
      var curr = tx;
      while (curr.pid.isNotEmpty && curr.pid != '0') {
        if (!visited.add(curr.pid)) {
          throw ValidationException(
            AppErrorCode.txImportInvalidParent,
            "Circular parent reference detected for ${tx.tid}",
            "Circular transaction links were detected in the file.",
          );
        }
        if (byTid[curr.pid] == null) break;
        curr = byTid[curr.pid]!;
      }

      (byRid[tx.isRoot ? tx.tid : tx.rid] ??= <String, TransactionsModel>{})[tx.tid] = tx;
      (byPid[tx.pid] ??= <TransactionsModel>[]).add(tx);
    }

    final returnedBalances = _calc.totalReturnedBalances(txs, txsMap: byTid, ctxsMap: byPid);

    // Stage3: check for the values and more advanced tree sanity
    for (final tx in txs) {
      if (tx.isLeaf) {
        final ptx = byTid[tx.pid]!;
        if (tx.srId != ptx.rrId) {
          throw ValidationException(
            AppErrorCode.txImportSrIdMismatch,
            "srId mismatch for ${tx.tid}",
            "A child transaction currency does not match its parent.",
          );
        }

        final available = (ptx.rrAmount + (returnedBalances[ptx.tid] ?? CoreDecimal.zero));

        if (tx.srAmount > available) {
          // TransactionsHelper.debugPrintTree(tx, map, children, returnedBalances);
          throw ValidationException(
            AppErrorCode.txImportSrAmountExceedsParent,
            "srAmount exceeds parent available amount for ${tx.tid}",
            "A child transaction amount exceeds its parent's available balance.",
          );
        }

        final bool closable = tx.isActive && TransactionsHelper.getCloseTargetParent(tx, txsMap: byRid[tx.rid] ?? byTid) != null;
        if (tx.closable != closable) {
          print("closable tx target: ${TransactionsHelper.getCloseTargetParent(tx, txsMap: byRid[tx.rid] ?? byTid)?.tid}");
          TransactionsHelper.debugPrintTree(tx, byTid, byPid, returnedBalances);
          throw ValidationException(
            AppErrorCode.txImportInvalidClosableState,
            "Invalid closable state for ${tx.tid}",
            "A transaction's closable state does not match its group status.",
          );
        }
      }

      final list = TransactionsHelper.getLeaf(tx, ctxsMap: byPid);

      if (list.length > 1) {
        final sum = list.fold<CoreDecimal>(CoreDecimal.zero, (a, b) => (a + b.srAmount));
        final available = (tx.rrAmount + (returnedBalances[tx.tid] ?? CoreDecimal.zero));
        if (sum > available) {
          // TransactionsHelper.debugPrintTree(tx, map, children, returnedBalances, fullTree: true);
          throw ValidationException(
            AppErrorCode.txImportChildAmountSumExceeded,
            "Child srAmount sum exceeds parent rrAmount for ${tx.tid} total: $sum available: $available",
            "Combined child amounts exceed the parent's available balance.",
          );
        }
      }

      if (tx.hasBalance) {
        final hasActiveChild = list.any((c) => c.isActive);

        if (hasActiveChild && !tx.isPartial) {
          throw ValidationException(
            AppErrorCode.txImportNonZeroBalanceNotPartial,
            "Non-zero balance with active children must be partial for ${tx.tid}",
            "A transaction with active sub-entries must be marked as partial.",
          );
        }

        if (!hasActiveChild && !tx.isActive && !tx.isPartial && !tx.isFinalized) {
          throw ValidationException(
            AppErrorCode.txImportNonZeroBalanceNotActive,
            "Non-zero balance without active children must be active or finalized for ${tx.tid}",
            "A transaction with a remaining balance has an invalid status.",
          );
        }
      }
    }

    return txs;
  }
}
