import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';

import '../../../../app/theme.dart';
import '../../../../core/locator.dart';
import '../../../../widgets/buttons/action.dart';
import '../../../../widgets/header.dart';
import '../../../../widgets/with_tooltip.dart';
import '../../../cryptos/controller.dart';
import '../../model.dart';
import '../../controller.dart';
import '../buttons/action.dart';
import '../status_text.dart';

class TransactionsWidgetsCardsTree extends StatefulWidget {
  final TransactionsModel tx;
  final VoidCallback? onAction;
  final VoidCallback? onToggleExpand;
  final bool isExpanded;
  final bool isActive;
  final bool simpleMode;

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
    this.isTradable = false,
    this.isClosable = false,
    this.isDeletable = false,
    this.isUpdatable = false,
    this.isRefundable = false,
    this.isFinalizable = false,
    this.hasLeaf = false,
    this.hasTradeableLeaf = false,
    this.onAction,
    this.onToggleExpand,
    this.isExpanded = true,
    this.isActive = false,
    this.simpleMode = false,
  });

  @override
  State<TransactionsWidgetsCardsTree> createState() => _TransactionsWidgetsCardsTreeState();
}

class _TransactionsWidgetsCardsTreeState extends State<TransactionsWidgetsCardsTree> {
  CryptosController get _cryptosController => CoreLocator.getit<CryptosController>();
  TransactionsController get _txController => CoreLocator.getit<TransactionsController>();

  final ScrollController _leftScrollController = ScrollController();

  late TransactionsModel _tx;
  late bool _expanded;

  Color _bgColor = AppTheme.tableRowBg;
  Color _fgColor = AppTheme.text;

  @override
  void initState() {
    super.initState();

    _tx = widget.tx;
    _expanded = widget.isExpanded;
    _calculateColor();
  }

  @override
  void didUpdateWidget(covariant TransactionsWidgetsCardsTree oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (!mounted) return;

    final txChanged = !_txController.isBothEqual(oldWidget.tx, widget.tx);
    final expandChanged = oldWidget.isExpanded != widget.isExpanded;
    final activeChanged = oldWidget.isActive != widget.isActive;

    if (!txChanged && !expandChanged && !activeChanged) return;

    setState(() {
      if (txChanged) {
        _tx = widget.tx;
      }
      if (txChanged || activeChanged) {
        _calculateColor();
      }
      if (expandChanged) {
        _expanded = widget.isExpanded;
      }
    });
  }

  @override
  void dispose() {
    _leftScrollController.dispose();
    super.dispose();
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

    if (widget.isActive) {
      _bgColor = AppTheme.treeBgCurrent;
      _fgColor = AppTheme.treeFgCurrent;
    }
  }

  void _handleToggleChevron(WidgetsButtonsActionState s) {
    setState(() => _expanded = !_expanded);
    widget.onToggleExpand?.call();
  }

  @override
  Widget build(BuildContext context) {
    final srSymbol = _cryptosController.getSymbol(_tx.srId) ?? '';
    final rrSymbol = _cryptosController.getSymbol(_tx.rrId) ?? '';
    final btnSize = const Size(34, 34);
    final btnPadding = EdgeInsets.only(left: 4, right: 4, top: 4, bottom: 4);
    final iconSize = 16.0;

    final statusWidget = WidgetsWithTooltip(
      TransactionsWidgetsStatusText(_tx.statusEnum, iconMode: true),
      _tx.noteText,
      _tx.meta['accent_color'],
    );

    final titleWidget = WidgetsHeader(
      titleColor: _fgColor,
      title: _tx.isCapital ? "${_tx.srAmountText} $srSymbol" : "${_tx.srAmountText} $srSymbol → ${_tx.rrAmountText} $rrSymbol",
      subtitle: _tx.isCapital ? "${_tx.timestampAsFormattedDate} | Capital" : _tx.timestampAsFormattedDate,
      reversed: true,
      selectable: true,
    );

    final balanceWidget = (_tx.balance > Decimal.zero)
        ? WidgetsHeader(
            titleColor: _fgColor,
            title: "${_tx.balanceText} $rrSymbol",
            subtitle: _tx.isFinalized ? "Finalized" : "Balance",
            reversed: true,
            selectable: true,
          )
        : null;

    final trailing = (!widget.simpleMode || widget.hasLeaf)
        ? Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 8,
            children: [
              if (!widget.simpleMode)
                TransactionsWidgetsButtonsAction(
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
                  onAction: widget.onAction ?? () {},
                  allowBalanceSnapshot: true,
                ),
              if (widget.hasLeaf)
                WidgetsButtonsAction(
                  key: const Key("toggle-show-button"),
                  icon: _expanded ? Icons.expand_less : Icons.expand_more,
                  padding: btnPadding,
                  iconSize: iconSize,
                  minimumSize: btnSize,
                  tooltip: _expanded ? "Hide table" : "Show table",
                  onPressed: _handleToggleChevron,
                ),
            ],
          )
        : null;

    return Card(
      color: _bgColor,
      elevation: 0,
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.only(top: 6, bottom: 6, left: 12, right: 12),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final isNarrow = constraints.maxWidth < 260;

            if (isNarrow) {
              return Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 8,
                children: [
                  Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [statusWidget, ?trailing]),
                  _wrapHorizScroll(
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 8,
                      children: [titleWidget, ?balanceWidget],
                    ),
                  ),
                ],
              );
            }

            return Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: _wrapHorizScroll(
                    Row(spacing: 20, mainAxisSize: MainAxisSize.min, children: [statusWidget, titleWidget, ?balanceWidget]),
                  ),
                ),
                if (trailing != null) ...[const SizedBox(width: 8), trailing],
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _wrapHorizScroll(Widget child) {
    double dragStartX = 0.0;
    double scrollStartX = 0.0;

    return Listener(
      onPointerDown: (event) {
        dragStartX = event.position.dx;
        scrollStartX = _leftScrollController.offset;
      },
      onPointerMove: (event) {
        if (!_leftScrollController.hasClients) return;
        final delta = dragStartX - event.position.dx;
        final newOffset = (scrollStartX + delta).clamp(0.0, _leftScrollController.position.maxScrollExtent);
        _leftScrollController.jumpTo(newOffset);
      },
      child: SingleChildScrollView(
        controller: _leftScrollController,
        scrollDirection: Axis.horizontal,
        physics: const NeverScrollableScrollPhysics(),
        child: child,
      ),
    );
  }
}
