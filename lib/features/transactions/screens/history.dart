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
import '../widgets/cards/tree.dart';
import '../controller.dart';
import '../model.dart';

class TransactionHistory extends StatefulWidget {
  final List<TransactionsModel> transactions;
  final int sortMode;
  final VoidCallback onStatusChanged;

  const TransactionHistory({super.key, required this.transactions, required this.sortMode, required this.onStatusChanged});

  @override
  State<TransactionHistory> createState() => _TransactionHistoryState();
}

class _TransactionHistoryState extends State<TransactionHistory>
    with MixinsState, MixinsScrollToGroup<TransactionHistory, TransactionsModel> {
  CryptosController get crxController => CoreLocator.getit<CryptosController>();
  TransactionsController get txController => CoreLocator.getit<TransactionsController>();

  late List<TransactionsModel> txs;
  List<TransactionsModel>? _sortedRoots;

  Map<String, int> _cacheDepth = const {};
  final Set<String> _collapsedIds = <String>{};

  late int _sortMode;
  int _txsVersion = 0;

  @override
  final scrollToUtil = CoreScrollTo('tx-group-offset-history');

  @override
  void initState() {
    super.initState();

    _sortMode = widget.sortMode;
    _txsVersion = txController.version;

    txs = widget.transactions;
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
        }
        return;
      case "close":
        states.remove("tx-toggle-panels");
        _collapsedIds
          ..clear()
          ..addAll(txs.where((tx) => !tx.isRoot).map((tx) => tx.tid));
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
    _sortedRoots = null;

    txs = _processTx();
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
          final tx = txs[index];
          if (_collapsedIds.contains(txs[index].tid)) return 0.0;
          return scrollToGroupGetGroupHeight(tx.tid, [], crossAxisExtent);
        },
        itemBuilder: (context, idx, cardTop, _) {
          final tx = txs[idx];

          if (_collapsedIds.contains(tx.tid)) return const SizedBox.shrink();

          return Padding(
            key: ValueKey(tx.uuid),
            padding: EdgeInsets.only(bottom: separatorHeight),
            child: TransactionsWidgetsCardsTree(
              key: ValueKey(tx.tid),
              tx: tx,
              isTradable: txController.isTradable(tx),
              isClosable: txController.isClosable(tx),
              isDeletable: txController.isDeletable(tx),
              isUpdatable: txController.isUpdatable(tx),
              isRefundable: txController.isRefundable(tx),
              isFinalizable: txController.isFinalizable(tx),
              hasLeaf: txController.hasLeaf(tx),
              hasTradeableLeaf: txController.hasTradeableLeaf(tx),
              onAction: widget.onStatusChanged,
              onToggleExpand: txController.hasLeaf(tx) ? () => _toggleNode(tx.tid) : null,
            ),
          );
        },
      ),
    );
  }

  void _toggleNode(String tid) {
    final tx = txController.getIndexedMap()[tid];
    if (tx == null) return;

    final leaves = TransactionsHelper.collectAllLeaves(tx, ctxsMap: txController.getIndexedParentMap());
    if (leaves.isEmpty) return;

    setState(() {
      final isCollapsed = _collapsedIds.contains(leaves.first.tid);

      if (!isCollapsed) {
        for (final leaf in leaves) {
          _collapsedIds.add(leaf.tid);
        }
      } else {
        for (final leaf in leaves) {
          _collapsedIds.remove(leaf.tid);
        }
      }
    });
  }

  List<TransactionsModel> _sortTxs() {
    if (_sortedRoots != null) return _sortedRoots!;

    final roots = txController.getRoots(widget.transactions);

    switch (_sortMode) {
      case 0:
        final symbols = <int, String>{};
        String symbolOf(int srId) => symbols[srId] ??= (crxController.getSymbol(srId) ?? srId.toString());
        roots.sort((a, b) => symbolOf(a.srId).compareTo(symbolOf(b.srId)));
      case 1:
        roots.sort((a, b) => a.sanitizedTimestamp.compareTo(b.sanitizedTimestamp));
      default:
        roots.sort((a, b) => b.sanitizedTimestamp.compareTo(a.sanitizedTimestamp));
    }

    return _sortedRoots = roots;
  }

  List<TransactionsModel> _processTx() {
    final roots = _sortTxs();
    final ordered = <TransactionsModel>[
      for (final root in roots) ...[root, ...TransactionsHelper.collectAllLeaves(root, ctxsMap: txController.getIndexedParentMap())],
    ];

    final depths = <String, int>{};
    for (final tx in ordered) {
      depths[tx.tid] = tx.isRoot ? 0 : (depths[tx.pid] ?? 0) + 1;
    }

    _cacheDepth = depths;
    return ordered;
  }
}
