import 'dart:convert';

import 'package:decimal/decimal.dart';

import '../../../app/exceptions.dart';
import '../../../core/math.dart';

import '../calculations.dart';
import '../helper.dart';
import '../model.dart';

class TransactionsRulesImport {
  TransactionsRulesImport();

  final _calc = TransactionCalculation();

  List<TransactionsModel> validateJson(String rawJson) {
    final decoded = jsonDecode(rawJson);
    if (decoded is! List) {
      throw ValidationException(AppErrorCode.txImportInvalidJSON, "Invalid JSON format", "Import failed");
    }

    final tids = <String>{};
    final List<TransactionsModel> txs = [];

    for (final item in decoded) {
      final tx = TransactionsModel.fromJson(item);
      txs.add(tx);
    }

    for (final tx in txs) {
      if (!tids.add(tx.tid)) {
        throw ValidationException(AppErrorCode.txImportDuplicateTid, "Duplicate TID detected: ${tx.tid}", "Import failed");
      }
    }

    final map = {for (final t in txs) t.tid: t};

    for (final tx in txs) {
      if (tx.pid.isNotEmpty && tx.pid != '0' && !map.containsKey(tx.pid)) {
        throw ValidationException(AppErrorCode.txImportInvalidParent, "Invalid parent: ${tx.pid} for ${tx.tid}", "Import failed");
      }

      if (tx.rid.isNotEmpty && tx.rid != '0' && !map.containsKey(tx.rid)) {
        throw ValidationException(AppErrorCode.txImportInvalidRid, "Invalid rid: ${tx.rid} for ${tx.tid}", "Import failed");
      }

      if (!tx.isRoot && !tx.isLeaf) {
        throw ValidationException(AppErrorCode.txImportInvalidRootStructure, "Invalid root structure for ${tx.tid}", "Import failed");
      }

      final visited = <String>{tx.tid};
      var curr = tx;
      while (curr.pid.isNotEmpty && curr.pid != '0') {
        if (!visited.add(curr.pid)) {
          throw ValidationException(
            AppErrorCode.txImportInvalidParent,
            "Circular parent reference detected for ${tx.tid}",
            "Import failed",
          );
        }
        final parent = map[curr.pid];
        if (parent == null) break;
        curr = parent;
      }
    }

    final children = <String, List<TransactionsModel>>{};
    for (final tx in txs) {
      if (tx.pid.isNotEmpty && tx.pid != '0') {
        children.putIfAbsent(tx.pid, () => []).add(tx);
      }
    }

    final returnedBalances = _calc.totalReturnedBalances(txs, txsMap: map, childrenMap: children);

    for (final tx in txs) {
      if (!tx.isLeaf) continue;

      final parent = map[tx.pid]!;
      if (tx.srId != parent.rrId) {
        throw ValidationException(AppErrorCode.txImportSrIdMismatch, "srId mismatch for ${tx.tid}", "Import failed");
      }

      final available = Math.add(parent.rrAmount, returnedBalances[parent.tid] ?? Decimal.zero);
      if (tx.srAmount > available) {
        // TransactionsHelper.debugPrintTree(tx, map, children, returnedBalances);
        throw ValidationException(
          AppErrorCode.txImportSrAmountExceedsParent,
          "srAmount exceeds parent available amount for ${tx.tid}",
          "Import failed",
        );
      }
    }

    for (final tx in txs) {
      final list = TransactionsHelper.getLeaf(tx, childrenMap: children);
      if (list.isNotEmpty) {
        final sum = list.fold<Decimal>(Decimal.zero, (a, b) => Math.add(a, b.srAmount));
        final available = Math.add(tx.rrAmount, returnedBalances[tx.tid] ?? Decimal.zero);
        if (sum > available) {
          // TransactionsHelper.debugPrintTree(tx, map, children, returnedBalances);
          throw ValidationException(
            AppErrorCode.txImportChildAmountSumExceeded,
            "Child srAmount sum exceeds parent rrAmount for ${tx.tid} total: $sum available: $available",
            "Import failed",
          );
        }
      }
    }

    for (final tx in txs) {
      final list = TransactionsHelper.getLeaf(tx, childrenMap: children);

      if (tx.balance == Decimal.zero) {
        if (tx.status != TransactionStatus.inactive.index && tx.status != TransactionStatus.closed.index) {
          throw ValidationException(
            AppErrorCode.txImportZeroBalanceNotInactive,
            "Zero balance must be inactive for ${tx.tid}",
            "Import failed",
          );
        }
        continue;
      }

      final hasActiveChild = list.any((c) => c.status == TransactionStatus.active.index);

      if (tx.balance > Decimal.zero) {
        if (hasActiveChild) {
          if (tx.status != TransactionStatus.partial.index) {
            throw ValidationException(
              AppErrorCode.txImportNonZeroBalanceNotPartial,
              "Non-zero balance with active children must be partial for ${tx.tid}",
              "Import failed",
            );
          }
        } else {
          if (tx.status != TransactionStatus.active.index &&
              tx.status != TransactionStatus.partial.index &&
              tx.status != TransactionStatus.finalized.index) {
            throw ValidationException(
              AppErrorCode.txImportNonZeroBalanceNotActive,
              "Non-zero balance without active children must be active or finalized for ${tx.tid}",
              "Import failed",
            );
          }
        }
      }
    }

    // Experimental autofix closable state.
    // for (var i = 0; i < txs.length; i++) {
    //   final tx = txs[i];

    //   final bool expectedClosable = !tx.isRoot && tx.isActive && TransactionsHelper.getCloseTargetParent(tx, txsMap: map) != null;

    //   if (tx.closable != expectedClosable) {
    //     final ntx = tx.copyWith(closable: expectedClosable);
    //     map[tx.tid] = ntx;
    //     txs[i] = ntx;
    //   }
    // }

    for (var i = 0; i < txs.length; i++) {
      final tx = txs[i];
      if (tx.isRoot) continue;

      // Non-active transactions (closed, inactive, partial) cannot be closed -> closable must be false
      if (!tx.isActive) {
        if (tx.closable) {
          final ntx = tx.copyWith(closable: false);
          map[tx.tid] = ntx;
          txs[i] = ntx;
        }
        continue;
      }

      final bool closable = TransactionsHelper.getCloseTargetParent(tx, txsMap: map) != null;
      if (tx.closable != closable) {
        // TransactionsHelper.debugPrintTree(tx, map, children, returnedBalances);
        throw ValidationException(AppErrorCode.txImportInvalidClosableState, "Invalid closable state for ${tx.tid}", "Import failed");
      }
    }

    return txs;
  }
}
