import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/locator.dart';
import '../../../core/scrollto.dart';
import '../../../mixins/rateable.dart';
import '../../../mixins/scrollto_group.dart';
import '../../../mixins/state.dart';
import '../../../widgets/virtualized/list.dart';
import '../../cryptos/controller.dart';
import '../widgets/cards/active.dart';
import '../widgets/balance_bar.dart';
import '../mixins/flags.dart';
import '../controller.dart';
import '../model.dart';

class TransactionsActiveView extends StatefulWidget {
  final List<TransactionsModel> transactions;
  final Map<String, Map<TransactionsFlagsType, bool>> txsFlags;
  final int filterMode;
  final int sortMode;
  final VoidCallback onStatusChanged;
  final String panelsAction;

  const TransactionsActiveView({
    super.key,
    required this.transactions,
    required this.filterMode,
    required this.sortMode,
    required this.onStatusChanged,
    required this.panelsAction,
    required this.txsFlags,
  });

  @override
  State<TransactionsActiveView> createState() => _TransactionsActiveViewState();
}

class _TransactionsActiveViewState extends State<TransactionsActiveView>
    with MixinsState, MixinsRateable<TransactionsActiveView>, MixinsScrollToGroup<TransactionsActiveView, TransactionsModel> {
  late final TransactionsController txController;
  late final CryptosController cryptosController;
  late List<TransactionsModel> txs;
  late ValueNotifier<List<String>> selectableGroup;

  Map<String, List<TransactionsModel>> groups = {};
  List<String> groupKeys = [];

  List<TransactionsModel> filteredTxs = [];
  List<({String key, String symbol, int minDate, int maxDate, List<TransactionsModel> txs})> sortKeys = [];

  int _filterMode = 0;
  int _sortMode = 0;
  int _txsVersion = 0;

  @override
  final scrollToUtil = ScrollTo('tx-group-offset-active');

  @override
  void initState() {
    super.initState();
    txController = CoreLocator.getit<TransactionsController>();
    cryptosController = CoreLocator.getit<CryptosController>();

    txs = widget.transactions;

    selectableGroup = ValueNotifier(
      (states.get("tx-active-selectable-group", defaultValue: <String>[]) as List<dynamic>).map((e) => e.toString()).toList(),
    );
    selectableGroup.addListener(_selectableGroupOnChange);

    _filterMode = widget.filterMode;
    _sortMode = widget.sortMode;
    _txsVersion = txController.version;

    groups = _processTx();
    groupKeys = groups.keys.toList();

    if (widget.panelsAction.isNotEmpty) {
      final open = widget.panelsAction == 'show' ? true : false;
      for (final key in groups.keys) {
        states.set("tx-group-active-open-$key", open);
      }
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _registerRates();
    });
  }

  @override
  void dispose() {
    selectableGroup.removeListener(_selectableGroupOnChange);
    selectableGroup.dispose();
    scrollToUtil.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant TransactionsActiveView oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (!mounted) {
      return;
    }

    if (widget.panelsAction.isNotEmpty && oldWidget.panelsAction != widget.panelsAction) {
      final open = widget.panelsAction == 'show' ? true : false;
      for (final key in groups.keys) {
        states.set("tx-group-active-open-$key", open);
      }
      return;
    }

    if (widget.filterMode != oldWidget.filterMode) {
      filteredTxs.clear();
      sortKeys.clear();
    }

    if (widget.filterMode != oldWidget.filterMode || widget.sortMode != oldWidget.sortMode) {
      _filterMode = widget.filterMode;
      _sortMode = widget.sortMode;
      groups = _processTx();
      groupKeys = groups.keys.toList();

      WidgetsBinding.instance.addPostFrameCallback((_) {
        _registerRates();
      });

      return;
    }

    if (_txsVersion != txController.version) {
      final oldGroups = groups;

      txs = widget.transactions;
      _txsVersion = txController.version;

      sortKeys.clear();
      filteredTxs.clear();
      groups = _processTx();
      groupKeys = groups.keys.toList();

      WidgetsBinding.instance.addPostFrameCallback((_) {
        final tx = txController.findNew(oldItems: oldWidget.transactions, newItems: widget.transactions);
        final key = (tx != null) ? "${tx.srId}-${tx.rrId}" : scrollToGroupGetDifferenceKey(groups, oldGroups) ?? "";
        if (key != "") {
          states.set("tx-group-active-open-$key", true);
          scrollToGroup(key, groups, context);
        }

        WidgetsBinding.instance.addPostFrameCallback((_) {
          _registerRates();
        });
      });
    }
  }

  @override
  double scrollToGroupGetGroupHeight(String id, List<TransactionsModel> txs, double currentWidth) {
    final isOpen = states.get("tx-group-active-open-$id", defaultValue: true);

    double height = 32.0;
    if (currentWidth > 1035) {
      height += 42;
    } else {
      height += 137;
    }

    if (isOpen) {
      height += 20;
      height += (txs.length * AppTheme.tableWidgetsTableRowMinHeight) + AppTheme.tableHeadingRowHeight + 12;
    }

    return height;
  }

  @override
  double scrollToGroupGetSeparatorHeight() {
    return 24;
  }

  @override
  Widget build(BuildContext context) {
    if (groups.isEmpty) {
      return Center(
        child: Text(
          _filterMode == 0 ? "No active transactions available" : "No transactions available",
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500),
        ),
      );
    }

    final separatorHeight = scrollToGroupGetSeparatorHeight();
    final separator = EdgeInsets.only(bottom: separatorHeight);
    final theme = Theme.of(context);

    return Stack(
      fit: StackFit.expand,
      children: [
        WidgetsVirtualizedList(
          controller: scrollToUtil.controller,
          itemCount: groupKeys.length,
          separatorHeight: separatorHeight,
          itemHeightBuilder: (index, crossAxisExtent) {
            final key = groupKeys[index];
            return scrollToGroupGetGroupHeight(key, groups[key] ?? [], crossAxisExtent);
          },
          itemBuilder: (context, idx, cardTop, _) {
            final key = groupKeys[idx];
            final stxs = groups[key]!;
            final parts = key.split('-');

            return Padding(
              key: ValueKey(key),
              padding: separator,
              child: TransactionsWidgetsCardsActive(
                srid: int.parse(parts[0]),
                rrid: int.parse(parts[1]),
                transactions: stxs,
                txsFlags: widget.txsFlags,
                onStatusChanged: widget.onStatusChanged,
                onToggleChanged: _toggleAction,
                parentContext: context,
                theme: theme,
                isOpen: states.get("tx-group-active-open-$key", defaultValue: true),
                vController: scrollToUtil.controller,
                selectableGroup: selectableGroup,
                positionTop: cardTop,
              ),
            );
          },
        ),

        TransactionsWidgetsBalanceBar(
          key: const ValueKey("tx-active-balance-bar"),
          data: selectableGroup,
          displayMode: states.get("tx-group-active-balancebar-mode", defaultValue: TransactionsWidgetsBalanceBarDisplayType.balance),
          onToggle: (displayMode) => states.set("tx-group-active-balancebar-mode", displayMode),
        ),
      ],
    );
  }

  Map<String, List<TransactionsModel>> _processTx() {
    if (filteredTxs.isEmpty) {
      final selectedSet = selectableGroup.value.toSet();
      switch (_filterMode) {
        case 0:
          final active = TransactionStatus.active.index;
          final partial = TransactionStatus.partial.index;
          for (final t in txs) {
            final isMatch = t.status == active || t.status == partial;
            if (isMatch) filteredTxs.add(t);
            if (!isMatch) selectedSet.remove(t.uuid);
          }
          break;

        default:
          filteredTxs.addAll(txs);
      }

      if (selectedSet.length != selectableGroup.value.length) {
        selectableGroup.value = selectedSet.toList();
      }
    }

    if (sortKeys.isEmpty) {
      final groupedByPair = <(int, int), List<TransactionsModel>>{};
      for (final tx in filteredTxs) {
        (groupedByPair[(tx.srId, tx.rrId)] ??= []).add(tx);
      }

      for (final entry in groupedByPair.entries) {
        final list = entry.value;
        final srId = entry.key.$1;
        var minDate = list.first.sanitizedTimestamp;
        var maxDate = minDate;

        for (var i = 1; i < list.length; i++) {
          final ts = list[i].sanitizedTimestamp;
          if (ts < minDate) minDate = ts;
          if (ts > maxDate) maxDate = ts;
        }

        sortKeys.add((
          key: '$srId-${entry.key.$2}',
          symbol: cryptosController.getSymbol(srId) ?? '$srId',
          minDate: minDate,
          maxDate: maxDate,
          txs: list,
        ));
      }
    }

    switch (_sortMode) {
      case 0:
        sortKeys.sort((a, b) => a.symbol.compareTo(b.symbol));
        break;
      case 1:
        sortKeys.sort((a, b) => a.minDate.compareTo(b.minDate));
        break;
      case 2:
        sortKeys.sort((a, b) => b.maxDate.compareTo(a.maxDate));
        break;
    }

    return {for (final k in sortKeys) k.key: k.txs};
  }

  void _toggleAction() {
    setState(() {});
  }

  void _registerRates() {
    final seen = <int>{};
    for (final key in groupKeys) {
      final rrId = groups[key]!.first.rrId;
      if (seen.add(rrId)) {
        rateableAddToQueue(825, rrId, true);
      }
    }
  }

  void _selectableGroupOnChange() {
    states.set("tx-active-selectable-group", selectableGroup.value);
  }
}
