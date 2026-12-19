import 'package:material_ui/material_ui.dart';

import '../../../app/content.dart';
import '../../../app/theme.dart';
import '../../../core/locator.dart';
import '../../../core/scrollto.dart';
import '../../../mixins/action_bar.dart';
import '../../../mixins/scrollto_table.dart';
import '../../../mixins/sortable_table.dart';
import '../../../mixins/state.dart';
import '../../../mixins/table.dart';
import '../../../widgets/table/row.dart';
import '../../../widgets/table/table.dart';
import '../../../widgets/virtualized/table.dart';
import '../../../widgets/text/balance.dart';
import '../../../widgets/header.dart';
import '../../../widgets/panel.dart';
import '../../../widgets/separator.dart';
import '../../../widgets/table/column.dart';
import '../../../widgets/text/selectable.dart';
import '../markets/controller.dart';
import '../markets/mixins/filterable.dart';
import '../markets/model.dart';
import '../markets/widgets/notice.dart';

class WatchboardScreensMarket extends StatefulWidget {
  final Widget screenNavigation;
  const WatchboardScreensMarket({super.key, required this.screenNavigation});

  @override
  State<WatchboardScreensMarket> createState() => _WatchboardScreensMarketState();
}

class _WatchboardScreensMarketState extends State<WatchboardScreensMarket>
    with
        MixinsState,
        MixinsTable<WatchboardScreensMarket, MarketsModel>,
        MixinsSortableTable<WatchboardScreensMarket, MarketsModel>,
        MixinsScrollToTable<WatchboardScreensMarket, MarketsModel>,
        MixinsActionBar<WatchboardScreensMarket>,
        WatchboardMarketsMixinsFilterable<WatchboardScreensMarket> {
  late List<MarketsModel> txs;
  MarketsController get _controller => CoreLocator.getit<MarketsController>();

  @override
  double get tableRowHeight => AppTheme.tableWidgetsTableRowMinHeight * 1.2;

  @override
  String get sortableKey => "px-group-market";

  @override
  final scrollToUtil = CoreScrollTo('px-group-offset-market');

  @override
  String get marketFilterableKey => "px-group-market";

  @override
  String get sortableDefaultKey => "rank";

  @override
  void initState() {
    super.initState();

    _controller.addListener(onMarketChange);

    sortableSorters = {
      "rank": (col, asc) => sortableOnSort((tx) => tx.rank, "rank", col, asc),
      "symbol": (col, asc) => sortableOnSort((tx) => tx.symbol, "symbol", col, asc),
      "price": (col, asc) => sortableOnSort((tx) => tx.price ?? 0, "price", col, asc),
      "percent1h": (col, asc) => sortableOnSort((tx) => tx.percent1h ?? 0, "percent1h", col, asc),
      "percent24h": (col, asc) => sortableOnSort((tx) => tx.percent24h ?? 0, "percent24h", col, asc),
      "percent7d": (col, asc) => sortableOnSort((tx) => tx.percent7d ?? 0, "percent7d", col, asc),
      "percent30d": (col, asc) => sortableOnSort((tx) => tx.percent30d ?? 0, "percent30d", col, asc),
      "marketCap": (col, asc) => sortableOnSort((tx) => tx.marketCap ?? 0, "marketCap", col, asc),
    };

    sortableAscending = states.get("[np]-$sortableKey-sortable-ascending", defaultValue: true);
    tableBuildColumns();
    _processTxs();
  }

  @override
  void dispose() {
    scrollToUtil.dispose();
    _controller.removeListener(onMarketChange);
    super.dispose();
  }

  @override
  void marketFilterableOnPriceFiltering(int value) => onMarketChange();

  @override
  void marketFilterableOnPercentFiltering(int value) => onMarketChange();

  @override
  Widget actionbarLeftAction() {
    List<Widget> navigation = [widget.screenNavigation];
    if (_controller.isNotEmpty()) {
      navigation = [widget.screenNavigation, const WidgetsSeparator(), marketFilterableRankFilters()];
    }
    return Row(mainAxisSize: MainAxisSize.min, spacing: 10, children: navigation);
  }

  List<MarketsModel> tablePopulateData() {
    tableData = txs;
    return tableData;
  }

  List<WidgetsTableColumn> tableBuildColumns() {
    if (tableColumns.isEmpty) {
      tableColumns = [
        WidgetsTableColumn(label: const Text('# '), fixedWidth: 50, onSort: sortableSorters["rank"]),
        WidgetsTableColumn(label: const Text('Name '), fixedWidth: 300, onSort: sortableSorters["name"]),
        WidgetsTableColumn(label: const Text('Price '), onSort: sortableSorters["price"]),
        WidgetsTableColumn(label: const Text('1h % '), onSort: sortableSorters["percent1h"]),
        WidgetsTableColumn(label: const Text('24h % '), onSort: sortableSorters["percent24h"]),
        WidgetsTableColumn(label: const Text('7d % '), onSort: sortableSorters["percent7d"]),
        WidgetsTableColumn(label: const Text('30d % '), onSort: sortableSorters["percent30d"]),
        WidgetsTableColumn(label: const Text('M.Cap '), fixedWidth: 100, onSort: sortableSorters["marketCap"]),
      ];
    }
    return tableColumns;
  }

  WidgetsTableRow tableBuildRow(MarketsModel tx) {
    return WidgetsTableRow(
      key: ValueKey(tx.uuid),
      cells: [
        WidgetsTextSelectable(tx.rankText),
        WidgetsHeader(
          title: tx.name,
          subtitle: tx.symbol,
          spacing: 1,
          reversed: true,
          titleFontSize: 13,
          titleFontWeight: FontWeight.w500,
          subtitleFontSize: 10,
        ),
        WidgetsTextSelectable(tx.priceText),
        WidgetsTextBalance(text: tx.percent1hText, value: tx.percent1h?.toDouble() ?? 0),
        WidgetsTextBalance(text: tx.percent24hText, value: tx.percent24h?.toDouble() ?? 0),
        WidgetsTextBalance(text: tx.percent7dText, value: tx.percent7d?.toDouble() ?? 0),
        WidgetsTextBalance(text: tx.percent30dText, value: tx.percent30d?.toDouble() ?? 0),
        WidgetsTextSelectable(tx.marketCapText),
      ],
    );
  }

  Widget tableBuild() {
    return WidgetsVirtualizedTable<MarketsModel>(
      vController: scrollToUtil.controller,
      headerHeight: tableHeadingHeight,
      rowHeight: tableRowHeight,
      data: tableData,
      rowBuilder: tableBuildRow,
      columnCount: tableColumns.length,
      lateRefresh: true,
      childBuilder: (rows, hController) => WidgetsTable(
        vController: scrollToUtil.controller,
        hController: hController,
        headingRowHeight: tableHeadingHeight,
        rowHeight: tableRowHeight,
        showCheckbox: false,
        sortColumnIndex: sortableColumnIndex,
        sortAscending: sortableAscending,
        empty: Center(
          child: Text("No market data available", style: TextStyle(fontSize: 16, fontWeight: FontWeight.w500)),
        ),
        columns: tableColumns,
        rows: rows,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    actionbarRegister("Crypto Market");

    if (_controller.isEmpty()) {
      return WatchboardsMarketsWidgetsNotice(callback: () => setState(() {}));
    }

    return AppContent(
      padding: const EdgeInsets.only(left: 16, right: 16, bottom: 12),
      children: [WidgetsPanel(child: tableBuild())],
    );
  }

  void onMarketChange() {
    setState(() {
      _processTxs();
    });
  }

  void _processTxs() {
    txs = List.of(_controller.items);
    txs = marketFilterableFilter(txs);
    tablePopulateData();
    sortableApplySorting(pauseRefresh: true);
  }
}
