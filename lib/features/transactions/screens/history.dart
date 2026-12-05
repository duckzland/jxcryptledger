import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';

import '../../../app/theme.dart';
import '../../../core/locator.dart';
import '../../../core/scrollto.dart';
import '../../../mixins/scrollto_group.dart';
import '../../../mixins/state.dart';
import '../../../widgets/panel.dart';
import '../../../widgets/virtualized/tree.dart';
import '../../cryptos/controller.dart';
import '../helper.dart';
import '../mixins/flags.dart';
import '../widgets/cards/tree.dart';
import '../controller.dart';
import '../model.dart';

class TransactionHistory extends StatefulWidget {
  final List<TransactionsModel> transactions;
  final int sortMode;
  final VoidCallback onStatusChanged;
  final String panelsAction;
  final Map<String, Map<TransactionsFlagsType, bool>> txsFlags;

  const TransactionHistory({
    super.key,
    required this.transactions,
    required this.sortMode,
    required this.onStatusChanged,
    required this.panelsAction,
    required this.txsFlags,
  });

  @override
  State<TransactionHistory> createState() => _TransactionHistoryState();
}

class _TransactionHistoryState extends State<TransactionHistory>
    with MixinsState, MixinsScrollToGroup<TransactionHistory, TransactionsModel>, TransactionsMixinsFlags {
  CryptosController get _cryptosController => CoreLocator.getit<CryptosController>();

  Map<String, int> _cacheDepth = const {};
  final Set<String> _collapsedIds = <String>{};

  late int _sortMode;

  @override
  final scrollToUtil = ScrollTo('tx-group-offset-history');

  @override
  void initState() {
    super.initState();
    txController = CoreLocator.getit<TransactionsController>();

    _sortMode = widget.sortMode;

    txs = widget.transactions;
    fxs = widget.txsFlags;
    txs = _processTx();
  }

  @override
  void dispose() {
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant TransactionHistory oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (!mounted) {
      return;
    }

    if (widget.panelsAction.isNotEmpty && oldWidget.panelsAction != widget.panelsAction) {
      if (widget.panelsAction == "show") {
        _collapsedIds.clear();
      } else if (widget.panelsAction == "close") {
        _collapsedIds
          ..clear()
          ..addAll(widget.transactions.where((tx) => fxsHasLeaf(tx)).map((tx) => tx.tid));
      }
    }

    _sortMode = widget.sortMode;

    txs = widget.transactions;
    txs = _processTx();
    fxs = widget.txsFlags;
  }

  @override
  double scrollToGroupGetGroupHeight(String id, List<TransactionsModel> atxs, double currentWidth) {
    double baseHeight = 71.0;
    final depth = _cacheDepth[id] ?? 0;
    final innerWidth = currentWidth - 20.0 - (depth * 24.0);

    if (innerWidth < 260) {
      baseHeight += 32;

      final tx = txController.getIndexedMap()[id];
      final hasBalance = tx != null && tx.balance > Decimal.zero;
      if (hasBalance) {
        baseHeight += 46;
      }
    }

    return baseHeight;
  }

  @override
  double scrollToGroupGetSeparatorHeight() {
    return 20;
  }

  @override
  Widget build(BuildContext context) {
    if (txs.isEmpty) {
      return const Center(
        child: Text("No transactions available", style: TextStyle(fontSize: 16, fontWeight: FontWeight.w500)),
      );
    }

    final separatorHeight = scrollToGroupGetSeparatorHeight();

    return WidgetsPanel(
      child: WidgetsVirtualizedTree(
        controller: scrollToUtil.controller,
        itemCount: txs.length,
        separatorHeight: separatorHeight,
        lineColor: AppTheme.treeConnector,
        depthBuilder: (idx) => _cacheDepth[txs[idx].tid] ?? 0,
        idBuilder: (idx) => txs[idx].tid,
        parentIdBuilder: (idx) => txs[idx].isRoot ? null : txs[idx].pid,
        itemHeightBuilder: (index, crossAxisExtent) {
          return scrollToGroupGetGroupHeight(txs[index].tid, [], crossAxisExtent);
        },
        itemBuilder: (context, idx, cardTop, _) {
          final tx = txs[idx];

          return Padding(
            key: ValueKey(tx.uuid),
            padding: EdgeInsets.only(bottom: separatorHeight),
            child: TransactionsWidgetsCardsTree(
              key: ValueKey(tx.tid),
              tx: tx,
              isTradable: fxsIsTradable(tx),
              isClosable: fxsIsClosable(tx),
              isDeletable: fxsIsDeletable(tx),
              isUpdatable: fxsIsUpdatable(tx),
              isRefundable: fxsIsRefundable(tx),
              isFinalizable: fxsIsFinalizable(tx),
              hasLeaf: fxsHasLeaf(tx),
              hasTradeableLeaf: fxsHasTradeableLeaf(tx),
              onAction: widget.onStatusChanged,
              onToggleExpand: fxsHasLeaf(tx) ? () => _toggleNode(tx.tid) : null,
            ),
          );
        },
      ),
    );
  }

  void _toggleNode(String tid) {
    setState(() {
      if (!_collapsedIds.remove(tid)) {
        _collapsedIds.add(tid);
      }
      txs = widget.transactions;
      txs = _processTx();
    });
  }

  List<TransactionsModel> _processTx() {
    int compareTx(TransactionsModel a, TransactionsModel b) {
      switch (_sortMode) {
        case 0:
          final aSr = _cryptosController.getSymbol(a.srId) ?? a.srId.toString();
          final bSr = _cryptosController.getSymbol(b.srId) ?? b.srId.toString();
          return aSr.compareTo(bSr);
        case 1:
          return a.sanitizedTimestamp.compareTo(b.sanitizedTimestamp);
        default:
          return b.sanitizedTimestamp.compareTo(a.sanitizedTimestamp);
      }
    }

    final txsMap = txController.getIndexedMap();
    final txsByParent = txController.getIndexedParentMap();

    final roots = TransactionsHelper.collectAllRoots(txs: widget.transactions)..sort(compareTx);

    final ordered = <TransactionsModel>[
      for (final root in roots) ...[
        root,
        if (!_collapsedIds.contains(root.tid))
          ...TransactionsHelper.collectAllLeaves(root, childrenMap: txsByParent).where((leaf) {
            final ancestors = TransactionsHelper.collectInBetweenLeaves(leaf, root, txsMap: txsMap);
            return !ancestors.any((a) => _collapsedIds.contains(a.tid));
          }),
      ],
    ];

    _cacheDepth = {
      for (final tx in ordered)
        tx.tid: tx.isRoot ? 0 : TransactionsHelper.collectInBetweenLeaves(tx, txsMap[tx.rid] ?? tx, txsMap: txsMap).length,
    };

    return ordered;
  }
}
