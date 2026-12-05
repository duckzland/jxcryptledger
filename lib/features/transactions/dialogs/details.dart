import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';

import '../../../core/locator.dart';
import '../../../core/utils.dart';
import '../../../mixins/state.dart';
import '../../../widgets/buttons/action.dart';
import '../../../widgets/header.dart';
import '../../../widgets/scrollable.dart';
import '../../../widgets/virtualized/tree.dart';
import '../../cryptos/controller.dart';
import '../widgets/cards/tree.dart';
import '../calculations.dart';
import '../controller.dart';
import '../helper.dart';
import '../model.dart';

class TransactionsDialogsDetails extends StatelessWidget with MixinsState {
  final TransactionsModel tx;

  const TransactionsDialogsDetails({super.key, required this.tx});

  TransactionCalculation get _calc => TransactionCalculation();
  TransactionsController get _txController => CoreLocator.getit<TransactionsController>();
  CryptosController get _cryptosController => CoreLocator.getit<CryptosController>();

  @override
  Widget build(BuildContext context) {
    final notes = tx.isRoot ? tx.meta['purchase_notes'] : tx.meta['trading_notes'];
    final groupNotes = tx.meta['group_notes'];
    const divider = Divider(height: 1, thickness: 1);

    return Dialog(
      insetPadding: EdgeInsets.all(24.0),
      constraints: BoxConstraints(maxWidth: 1200),
      child: SingleChildScrollView(
        child: Padding(
          padding: EdgeInsets.all(24.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 30,
            children: [
              Text("Transaction Information", style: TextStyle(fontWeight: FontWeight.w600, fontSize: 18)),

              _buildInformation(),

              WidgetsHeader(
                title: ((notes == null || notes.isEmpty) && (groupNotes == null || groupNotes.isEmpty)) ? "No notes available" : null,
                subtitle: "Notes",
                reversed: true,
                selectable: true,
                child: Column(
                  spacing: 10,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (notes != null && notes.isNotEmpty) Text(notes),
                    if (notes != null && notes.isNotEmpty && groupNotes != null && groupNotes.isNotEmpty) divider,
                    if (groupNotes != null && groupNotes.isNotEmpty) Text(groupNotes),
                  ],
                ),
              ),

              WidgetsHeader(
                subtitle: "History",
                reversed: true,
                spacing: 5,
                child: SizedBox(width: double.infinity, height: calculateAdjustedMaxHeight(), child: _buildHistory(context)),
              ),

              Padding(
                padding: EdgeInsets.only(top: 15.0, bottom: 5),
                child: Center(
                  child: WidgetsButtonsAction(label: 'Close', onPressed: (_) => Navigator.pop(context)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildInformation() {
    final srSymbol = _cryptosController.getSymbol(tx.srId) ?? 'Unknown Coin';
    final rrSymbol = _cryptosController.getSymbol(tx.rrId) ?? 'Unknown Coin';

    final root = tx.isRoot ? tx : _txController.getRoot(tx);
    final rootSymbol = _cryptosController.getSymbol(root?.srId ?? 0);
    final txsMap = _txController.getIndexedMap();
    final capitalUsed = _calc.totalCapitalUsed(tx, txsMap: txsMap);

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth > 800) {
          return Row(
            spacing: 10,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: WidgetsHeader(title: tx.timestampAsFormattedDate, subtitle: "Date", reversed: true, selectable: true),
              ),
              Expanded(
                child: WidgetsHeader(
                  title: "${tx.srAmountText} $srSymbol",
                  subtitle: (tx.isCapital) ? "Capital" : "From",
                  reversed: true,
                  selectable: true,
                ),
              ),
              if (!tx.isCapital)
                Expanded(
                  child: WidgetsHeader(title: "${tx.rrAmountText} $rrSymbol", subtitle: "To", reversed: true, selectable: true),
                ),
              if (!tx.isCapital)
                Expanded(
                  child: WidgetsHeader(title: tx.rateText, subtitle: "Rate", reversed: true, selectable: true),
                ),
              Expanded(
                child: WidgetsHeader(title: "${tx.balanceText} $rrSymbol", subtitle: "Balance", reversed: true, selectable: true),
              ),
              if (!tx.isCapital && capitalUsed > Decimal.zero)
                Expanded(
                  child: WidgetsHeader(
                    title: "${Utils.formatSmartDecimal(capitalUsed)} $rootSymbol",
                    subtitle: "Capital Used",
                    reversed: true,
                    selectable: true,
                  ),
                ),
              Expanded(
                child: WidgetsHeader(title: tx.statusText, subtitle: "Status", reversed: true),
              ),
            ],
          );
        } else {
          return Column(
            spacing: 20,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              WidgetsHeader(title: tx.timestampAsFormattedDate, subtitle: "Date", reversed: true, selectable: true),
              WidgetsHeader(title: "${tx.srAmountText} $srSymbol", subtitle: "From", reversed: true, selectable: true),
              WidgetsHeader(title: "${tx.rrAmountText} $rrSymbol", subtitle: "To", reversed: true, selectable: true),
              WidgetsHeader(title: tx.rateText, subtitle: "Rate", reversed: true, selectable: true),
              WidgetsHeader(title: "${tx.balanceText} $rrSymbol", subtitle: "Balance", reversed: true, selectable: true),
              WidgetsHeader(title: tx.statusText, subtitle: "Status", reversed: true),
            ],
          );
        }
      },
    );
  }

  Widget _buildHistory(BuildContext context) {
    final txs = _txController.collectBranchWithTarget(tx);
    if (txs.isEmpty) return const SizedBox.shrink();

    final txsMap = {for (final item in txs) item.tid: item};
    final depthMap = {
      for (final item in txs)
        item.tid: item.isRoot ? 0 : TransactionsHelper.collectInBetweenLeaves(item, txsMap[item.rid] ?? item, txsMap: txsMap).length,
    };

    const double separatorHeight = 16.0;

    return WidgetsScrollable(
      builder: (context, controller) {
        return WidgetsVirtualizedTree(
          key: PageStorageKey('detail-tree-history-${tx.uuid}'),
          controller: controller,
          itemCount: txs.length,
          separatorHeight: separatorHeight,
          depthBuilder: (idx) => depthMap[txs[idx].tid] ?? 0,
          idBuilder: (idx) => txs[idx].tid,
          parentIdBuilder: (idx) => txs[idx].isRoot ? null : txs[idx].pid,
          pager: txs.length > 30,
          itemHeightBuilder: (index, crossAxisExtent) {
            final tx = txs[index];
            double baseHeight = 59.0;
            final depth = depthMap[tx.tid] ?? 0;
            final innerWidth = crossAxisExtent - 20.0 - (depth * 24.0);

            if (innerWidth < 260) {
              baseHeight += 32;

              final hasBalance = tx.balance > Decimal.zero;
              if (hasBalance) {
                baseHeight += 46;
              }
            }

            return baseHeight;
          },
          itemBuilder: (context, idx, cardTop, _) {
            final stx = txs[idx];

            return Padding(
              key: ValueKey(stx.uuid),
              padding: const EdgeInsets.only(bottom: separatorHeight),
              child: TransactionsWidgetsCardsTree(key: ValueKey(stx.tid), tx: stx, simpleMode: true, isActive: stx.uuid == tx.uuid),
            );
          },
        );
      },
    );
  }

  static Future<void> show(BuildContext context, TransactionsModel transaction) {
    return showDialog(
      context: context,
      builder: (_) => TransactionsDialogsDetails(tx: transaction),
    );
  }

  double calculateAdjustedMaxHeight() {
    List<TransactionsModel> txs = _txController.collectBranchWithTarget(tx);
    double maxHeight = states.get('viewport-height', defaultValue: -1.00);

    final double itemHeight = 77;
    final double topOffset = 300;
    final double screenPercentage = 0.8;
    final int maxItems = 3;

    double suggestedHeight = txs.length * itemHeight;
    double minimumHeight = 3 * itemHeight;

    if (maxHeight < minimumHeight) {
      return suggestedHeight;
    }

    maxHeight -= topOffset;
    maxHeight = maxHeight * screenPercentage;
    if (maxHeight > 0 && suggestedHeight > maxHeight) {
      final rowsFit = (maxHeight / itemHeight).floor();

      int clampedRows;
      if (txs.length >= maxItems) {
        clampedRows = rowsFit < maxItems ? maxItems : rowsFit;
      } else {
        clampedRows = rowsFit;
      }

      if (clampedRows > txs.length) {
        clampedRows = txs.length;
      }

      final maxRows = clampedRows.toDouble();

      suggestedHeight = (maxRows * itemHeight);
    }

    return suggestedHeight;
  }
}
