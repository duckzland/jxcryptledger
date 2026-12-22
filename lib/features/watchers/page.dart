import 'package:material_ui/material_ui.dart';

import '../../app/content.dart';
import '../../app/exceptions.dart';
import '../../core/locator.dart';
import '../../core/scrollto.dart';
import '../../mixins/action_bar.dart';
import '../../mixins/scrollto_table.dart';
import '../../mixins/sortable_table.dart';
import '../../mixins/state.dart';
import '../../mixins/table.dart';
import '../../widgets/buttons/action.dart';
import '../../widgets/dialogs/alert.dart';
import '../../widgets/dialogs/show_form.dart';
import '../../widgets/dialogs/export.dart';
import '../../widgets/dialogs/import.dart';
import '../../widgets/dialogs/reset.dart';
import '../../widgets/notify.dart';
import '../../widgets/panel.dart';
import '../../widgets/screens/empty.dart';
import '../../widgets/screens/fetch_cryptos.dart';
import '../../widgets/separator.dart';
import '../../widgets/table/column.dart';
import '../../widgets/table/row.dart';
import '../../widgets/table/table.dart';
import '../../widgets/virtualized/table.dart';
import '../../widgets/text/selectable.dart';
import '../cryptos/controller.dart';
import 'buttons.dart';
import 'controller.dart';
import 'form.dart';
import 'model.dart';

class WatchersPage extends StatefulWidget {
  const WatchersPage({super.key});

  @override
  State<WatchersPage> createState() => _WatchersPageState();
}

class _WatchersPageState extends State<WatchersPage>
    with
        MixinsState,
        MixinsTable<WatchersPage, WatchersModel>,
        MixinsSortableTable<WatchersPage, WatchersModel>,
        MixinsActionBar<WatchersPage>,
        MixinsScrollToTable<WatchersPage, WatchersModel> {
  final CryptosController _cryptosController = CoreLocator.getit<CryptosController>();

  late final WatchersController _wxController;

  late List<WatchersModel> txs;

  @override
  String get sortableKey => "wx-group";

  @override
  String get sortableDefaultKey => "srId";

  @override
  final scrollToUtil = CoreScrollTo('wx-group-offset');

  @override
  void initState() {
    super.initState();
    _wxController = CoreLocator.getit<WatchersController>();
    _wxController.addListener(_onControllerChanged);
    _cryptosController.addListener(_onControllerChanged);

    txs = List.of(_wxController.items);
    sortableSorters = {
      "srId": (col, asc) => sortableOnSort((tx) => tx.srId, "srId", col, asc),
      "rrId": (col, asc) => sortableOnSort((tx) => tx.rrId, "rrId", col, asc),
      "ops": (col, asc) => sortableOnSort((tx) => tx.operatorText, "ops", col, asc),
      "rate": (col, asc) => sortableOnSort((tx) => tx.rates, "rate", col, asc),
      "sent": (col, asc) => sortableOnSort((tx) => tx.sent, "sent", col, asc),
      "limit": (col, asc) => sortableOnSort((tx) => tx.limit, "limit", col, asc),
      "duration": (col, asc) => sortableOnSort((tx) => tx.duration, "duration", col, asc),
    };

    tableBuildColumns();
    tablePopulateData();
    sortableApplySorting(pauseRefresh: true);

    actionbarRegister("Rate Watchers");
  }

  @override
  void dispose() {
    scrollToUtil.dispose();

    _wxController.removeListener(_onControllerChanged);
    _cryptosController.removeListener(_onControllerChanged);

    super.dispose();
  }

  @override
  Widget actionbarLeftAction() {
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 10,
      children: [
        Wrap(
          spacing: 4,
          children: [
            if (_wxController.isNotEmpty())
              WidgetsDialogsAlert<WatchersModel>(
                key: const Key("restart-button-batch"),
                icon: Icons.refresh,
                initialState: WidgetsButtonActionState.warning,
                tooltip: "Restart all rate watchers",
                evaluator: (s) {
                  if (!_wxController.hasRestartable()) {
                    s.disable();
                  } else {
                    s.warning();
                  }
                },
                dialogTitle: "Restart Rate Watchers",
                dialogMessage:
                    "This will restart all rate watchers by setting sent to 0.\n"
                    "This action cannot be undone.",
                dialogConfirmLabel: "Restart",
                actionStartCallback: _wxController.restart,
                actionSuccessMessage: "All watchers restarted.",
                actionErrorMessage: "Failed to restart watchers.",
              ),
            WidgetsDialogsShowForm(
              key: const Key("add-button"),
              initialState: WidgetsButtonActionState.action,
              tooltip: "Add new rate watcher",
              buildForm: _buildForm,
            ),
          ],
        ),
        if (_wxController.isNotEmpty()) const WidgetsSeparator(),
        Wrap(
          spacing: 4,
          children: [
            WidgetsDialogsImport(
              key: const Key("import-button-batch"),
              tooltip: "Import rate watchers to database",
              showDialogBeforeImport: true,
              onImport: (String json) async {
                await _wxController.importDatabase(json);
                states.removeByPrefix('wx-group');
              },
              evaluator: (s) {},
            ),
            if (_wxController.isNotEmpty())
              WidgetsDialogsExport(
                key: const Key("export-button-batch"),
                tooltip: "Export rate watchers from database",
                suggestedPrefix: "watchers_",
                onExport: _wxController.exportDatabase,
                isEmpty: _wxController.isEmpty,
              ),
            if (_wxController.isNotEmpty())
              WidgetsDialogsReset(
                key: const Key("reset-button-batch"),
                tooltip: "Delete all rate watcher",
                dialogTitle: "Delete All Rate Watchers",
                dialogMessage:
                    "This will delete all rate watcher.\n"
                    "This action cannot be undone.",
                onWipe: () {
                  states.removeByPrefix('wx-group');
                  return _wxController.clear();
                },
                isEmpty: _wxController.isEmpty,
              ),
          ],
        ),
      ],
    );
  }

  List<WatchersModel> tablePopulateData() {
    tableData = txs;

    return tableData;
  }

  List<WidgetsTableColumn> tableBuildColumns() {
    if (tableColumns.isEmpty) {
      tableColumns = [
        WidgetsTableColumn(label: const Text("From "), onSort: sortableSorters["srId"]),
        WidgetsTableColumn(label: const Text("To "), onSort: sortableSorters["rrId"]),
        WidgetsTableColumn(label: const Text("Ops "), onSort: sortableSorters["ops"]),
        WidgetsTableColumn(label: const Text("Rate "), onSort: sortableSorters["rate"]),
        WidgetsTableColumn(label: const Text("Sent "), onSort: sortableSorters["sent"]),
        WidgetsTableColumn(label: const Text("Limit "), onSort: sortableSorters["limit"]),
        WidgetsTableColumn(label: const Text("Duration "), onSort: sortableSorters["duration"]),
        WidgetsTableColumn(label: const Text("Action "), fixedWidth: 110),
      ];
    }
    return tableColumns;
  }

  WidgetsTableRow tableBuildRow(WatchersModel tx) {
    return WidgetsTableRow(
      cells: [
        WidgetsTextSelectable(_cryptosController.getSymbol(tx.srId) ?? 'Unknown Coin'),
        WidgetsTextSelectable(_cryptosController.getSymbol(tx.rrId) ?? 'Unknown Coin'),
        WidgetsTextSelectable(tx.operatorText),
        WidgetsTextSelectable(tx.rates.toStringFormatted()),
        WidgetsTextSelectable(tx.sent.toString()),
        WidgetsTextSelectable(tx.limit.toString()),
        WidgetsTextSelectable("${tx.duration}m"),
        WatchersButtons(
          tx: tx,
          wxController: _wxController,
          onAction: () {
            setState(() {});
          },
        ),
      ],
    );
  }

  Widget tableBuild() {
    return WidgetsVirtualizedTable<WatchersModel>(
      vController: scrollToUtil.controller,
      data: tableData,
      rowBuilder: tableBuildRow,
      columnCount: tableColumns.length,
      lateRefresh: true,
      childBuilder: (rows, hController) => WidgetsTable(
        vController: scrollToUtil.controller,
        hController: hController,
        minWidth: 1200,
        showCheckbox: false,
        sortColumnIndex: sortableColumnIndex,
        sortAscending: sortableAscending,
        columns: tableColumns,
        rows: rows,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    actionbarRemove();
    if (_cryptosController.isEmpty()) {
      return WidgetsScreensFetchCryptos(description: 'You need to fetch the latest crypto list before adding rate watcher.');
    }

    actionbarRegister("Rate Watchers");

    if (_wxController.items.isEmpty) {
      return WidgetsScreensEmpty(
        title: "Add Rate Watcher",
        addTitle: "Add New",
        addTooltip: "Create new rate watcher entry",
        addEvaluator: _cryptosController.isNotEmpty,
        importTitle: "Import",
        importTooltip: "Import rate watchers to database",
        importEvaluator: () => true,
        importCallback: (json) async => await _wxController.importDatabase(json),
        addForm: _buildForm,
      );
    }

    return AppContent(
      padding: const EdgeInsets.only(left: 16, right: 16, bottom: 12),
      children: [WidgetsPanel(child: tableBuild())],
    );
  }

  Widget _buildForm(BuildContext dialogContext) {
    return Center(
      child: WatchersForm(
        onSave: (e) async {
          if (e == null) {
            widgetsNotifySuccess("Created new rate watcher entry");
            Navigator.pop(dialogContext);
            return;
          }

          if (e is ValidationException) {
            widgetsNotifyError(e.userMessage, ctx: context);
            return;
          }

          widgetsNotifyError(e.toString(), ctx: context);
        },
      ),
    );
  }

  void _onControllerChanged() {
    setState(() {
      final ntx = _wxController.findNew(oldItems: txs, newItems: _wxController.items);
      txs = List.of(_wxController.items);

      tablePopulateData();
      sortableApplySorting(pauseRefresh: true);

      if (ntx != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          scrollToTableNewRow(ntx);
        });
      }
    });
  }
}
