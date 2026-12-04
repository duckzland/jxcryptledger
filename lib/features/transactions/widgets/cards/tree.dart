import 'package:animated_tree_view/animated_tree_view.dart';
import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../../../../app/theme.dart';
import '../../../../core/locator.dart';
import '../../../../widgets/header.dart';
import '../../../../widgets/layouts/wrapped_two_columns.dart';
import '../../../../widgets/with_tooltip.dart';
import '../../../cryptos/controller.dart';
import '../../model.dart';
import '../../controller.dart';
import '../buttons/action.dart';
import '../status_text.dart';

class TransactionsWidgetsCardsTree extends StatefulWidget {
  final TransactionsModel tx;
  final IndexedTreeNode<TransactionsModel> node;
  final VoidCallback onAction;
  final VoidCallback? onExit;

  final bool isTradable;
  final bool isClosable;
  final bool isDeletable;
  final bool isUpdatable;
  final bool isRefundable;
  final bool isFinalizable;

  final bool hasLeaf;
  final bool hasTradeableLeaf;

  const TransactionsWidgetsCardsTree({
    super.key,
    required this.tx,
    required this.node,
    required this.isTradable,
    required this.isClosable,
    required this.isDeletable,
    required this.isUpdatable,
    required this.isRefundable,
    required this.isFinalizable,
    required this.hasLeaf,
    required this.hasTradeableLeaf,
    required this.onAction,
    this.onExit,
  });

  @override
  State<TransactionsWidgetsCardsTree> createState() => _TransactionsWidgetsCardsTreeState();
}

class _TransactionsWidgetsCardsTreeState extends State<TransactionsWidgetsCardsTree> {
  CryptosController get _cryptosController => CoreLocator.getit<CryptosController>();
  TransactionsController get _txController => CoreLocator.getit<TransactionsController>();

  late TransactionsModel _tx;

  Color _bgColor = AppTheme.tableRowBg;
  Color _fgColor = AppTheme.text;

  double _panelHeight = 37;

  bool get isCapital => (widget.tx.isCapital);

  @override
  void initState() {
    super.initState();

    _tx = widget.tx;
    _calculateColor();
  }

  @override
  void didUpdateWidget(covariant TransactionsWidgetsCardsTree oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (!mounted) {
      return;
    }

    if (_txController.isBothEqual(oldWidget.tx, widget.tx)) {
      return;
    }

    setState(() {
      _tx = widget.tx;
      _calculateColor();
    });
  }

  void _calculateColor() {
    switch (_tx.statusEnum) {
      case TransactionStatus.inactive:
        _bgColor = AppTheme.treeBgInactive;
        _fgColor = AppTheme.treeFgInactive;
        break;

      case TransactionStatus.closed:
        _bgColor = AppTheme.treeBgClosed;
        _fgColor = AppTheme.treeFgClosed;
        break;

      case TransactionStatus.finalized:
        _bgColor = AppTheme.treeBgFinalized;
        _fgColor = AppTheme.treeFgFinalized;
        break;

      default:
        _bgColor = AppTheme.treeBgNormal;
        _fgColor = AppTheme.treeFgNormal;
    }
  }

  void _onAction() {
    widget.onAction();
  }

  void _onExit() async {
    widget.onExit?.call();
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.only(top: _tx.isRoot ? 30 : 18, bottom: 2, left: 0, right: 0),
      color: _bgColor,
      child: Padding(
        padding: EdgeInsets.only(top: 12, bottom: 12, left: 12, right: 4),
        child: CustomMultiChildLayout(
          key: ValueKey(_tx.statusEnum),
          delegate: WidgetsLayoutsWrappedTwoColumns(
            onWrapChanged: (int totalRows, double currentHeight) {
              if (_panelHeight == currentHeight) return;

              SchedulerBinding.instance.addPostFrameCallback((_) {
                if (!mounted) return;
                setState(() => _panelHeight = currentHeight);
              });
            },

            currentHeight: _panelHeight,
          ),
          children: [
            LayoutId(id: 'left', child: _buildLeftGroup()),
            LayoutId(
              id: 'trailing',
              child: Padding(
                padding: EdgeInsets.only(right: widget.hasLeaf ? 30 : 0, top: 6, left: 8),
                child: TransactionsWidgetsButtonsAction(
                  parentContext: context,
                  key: Key("action-${_tx.uuid}"),
                  tx: _tx,
                  cryptosController: _cryptosController,
                  txController: _txController,
                  isTradable: widget.isTradable,
                  isClosable: widget.isClosable,
                  isDeletable: widget.isDeletable,
                  isUpdatable: widget.isUpdatable,
                  isRefundable: widget.isRefundable,
                  isFinalizable: widget.isFinalizable,
                  hasLeaf: widget.hasLeaf,
                  hasTradeableLeaf: widget.hasTradeableLeaf,
                  onAction: _onAction,
                  onExit: _onExit,
                  allowBalanceSnapshot: true,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLeftGroup() {
    final srSymbol = _cryptosController.getSymbol(_tx.srId) ?? '';
    final rrSymbol = _cryptosController.getSymbol(_tx.rrId) ?? '';

    final controller = ScrollController();
    double dragStartX = 0.0;
    double scrollStartX = 0.0;

    return Listener(
      onPointerDown: (event) {
        dragStartX = event.position.dx;
        scrollStartX = controller.offset;
      },
      onPointerMove: (event) {
        final delta = dragStartX - event.position.dx;
        final newOffset = (scrollStartX + delta).clamp(0.0, controller.position.maxScrollExtent);
        controller.jumpTo(newOffset);
      },
      child: SingleChildScrollView(
        controller: controller,
        scrollDirection: Axis.horizontal,
        physics: NeverScrollableScrollPhysics(),
        child: Row(
          spacing: 20,
          mainAxisSize: MainAxisSize.min,
          children: [
            WidgetsWithTooltip(TransactionsWidgetsStatusText(_tx.statusEnum, iconMode: true), _tx.noteText, _tx.meta['accent_color']),

            WidgetsHeader(
              titleColor: _fgColor,
              title: _tx.isCapital ? "${_tx.srAmountText} $srSymbol" : "${_tx.srAmountText} $srSymbol → ${_tx.rrAmountText} $rrSymbol",
              subtitle: _tx.isCapital ? "${_tx.timestampAsFormattedDate} | Capital" : _tx.timestampAsFormattedDate,
              reversed: true,
              selectable: true,
            ),

            if (_tx.balance > Decimal.zero)
              WidgetsHeader(
                titleColor: _fgColor,
                title: "${_tx.balanceText} $rrSymbol",
                subtitle: _tx.isFinalized ? "Finalized" : "Balance",
                reversed: true,
                selectable: true,
              ),
          ],
        ),
      ),
    );
  }
}
