import 'package:material_ui/material_ui.dart';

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
  final Map<String, Map<TransactionsFlagsType, bool>> txsFlags;

  const TransactionHistory({
    super.key,
    required this.transactions,
    required this.sortMode,
    required this.onStatusChanged,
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
  int _txsVersion = 0;

  @override
  final scrollToUtil = CoreScrollTo('tx-group-offset-history');

  @override
  void initState() {
    super.initState();
    txController = CoreLocator.getit<TransactionsController>();

    _sortMode = widget.sortMode;
    _txsVersion = txController.version;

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

    switch (states.get("tx-toggle-panels", defaultValue: "")) {
      case "show":
        states.remove("tx-toggle-panels");
        if (_collapsedIds.isNotEmpty) {
          _collapsedIds.clear();
          txs = _processTx();
        }
        return;
      case "close":
        states.remove("tx-toggle-panels");
        var matchCount = 0;
        var hasChanged = false;

        for (final tx in widget.transactions) {
          if (fxsHasLeaf(tx)) {
            matchCount++;
            if (!_collapsedIds.contains(tx.tid)) {
              hasChanged = true;
              break;
            }
          }
        }

        if (!hasChanged && matchCount != _collapsedIds.length) {
          hasChanged = true;
        }

        if (hasChanged) {
          _collapsedIds
            ..clear()
            ..addAll(widget.transactions.where((tx) => fxsHasLeaf(tx)).map((tx) => tx.tid));
          txs = _processTx();
        }
        return;
      default:
        break;
    }

    if (_txsVersion == txController.version &&
        identical(oldWidget.transactions, widget.transactions) &&
        widget.sortMode == oldWidget.sortMode) {
      return;
    }

    _sortMode = widget.sortMode;
    _txsVersion = txController.version;

    txs = widget.transactions;
    txs = _processTx();
    fxs = widget.txsFlags;
  }

  @override
  double scrollToGroupGetGroupHeight(String id, List<TransactionsModel> atxs, double currentWidth) {
    return 59.0;
  }

  @override
  double scrollToGroupGetSeparatorHeight() {
    return 16;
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
          ...TransactionsHelper.collectAllLeaves(root, ctxsMap: txsByParent).where((leaf) {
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
