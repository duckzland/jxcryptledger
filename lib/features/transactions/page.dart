import 'package:material_ui/material_ui.dart';

import '../../app/content.dart';
import '../../core/locator.dart';
import '../../core/log.dart';
import '../../mixins/action_bar.dart';
import '../../mixins/actionable.dart';
import '../../mixins/state.dart';
import '../../widgets/buttons/dropdown.dart';
import '../../widgets/dialogs/show_form.dart';
import '../../widgets/dialogs/export.dart';
import '../../widgets/dialogs/import.dart';
import '../../widgets/dialogs/reset.dart';
import '../../widgets/buttons/action.dart';
import '../../widgets/screens/empty.dart';
import '../../widgets/screens/fetch_cryptos.dart';
import '../../widgets/separator.dart';
import '../cryptos/controller.dart';
import 'controller.dart';
import 'dialogs/batch_action.dart';
import 'model.dart';
import 'forms/create.dart';
import 'screens/active.dart';
import 'screens/finalized.dart';
import 'screens/history.dart';
import 'screens/journal.dart';
import 'screens/overview.dart';

enum TransactionsViewMode { overview, active, journal, history, finalized }

class TransactionsPage extends StatefulWidget {
  const TransactionsPage({super.key});

  @override
  State<TransactionsPage> createState() => TransactionsPageState();
}

class TransactionsPageState extends State<TransactionsPage> with MixinsActionable, MixinsState, MixinsActionBar<TransactionsPage> {
  CryptosController get crxController => CoreLocator.getit<CryptosController>();
  TransactionsController get txController => CoreLocator.getit<TransactionsController>();

  late List<TransactionsModel> txs;

  late Map<int, String> _sortableOptions;
  late Map<int, String> _filterableOptions;
  InputDecorationThemeData? inputTheme;

  TransactionsViewMode _viewMode = TransactionsViewMode.active;

  int _sortMode = 0;
  int _filterMode = 0;
  int _txsVersion = 0;

  @override
  void initState() {
    super.initState();

    txController.addListener(_onControllerChanged);
    crxController.addListener(_onCryptoControllerChanged);

    _viewMode = TransactionsViewMode.values.byName(states.get('tx-view-mode', defaultValue: "active"));

    _txsVersion = txController.version;

    txs = txController.items;

    _detectFilterAndSortOptions();
    _setFilterAndSortDefault();

    actionbarRegister("Transactions");

    WidgetsBinding.instance.addPostFrameCallback((_) {
      logln("Transaction page rendered", "UX");
    });
  }

  @override
  void dispose() {
    txController.removeListener(_onControllerChanged);
    crxController.removeListener(_onCryptoControllerChanged);
    super.dispose();
  }

  void _onCryptoControllerChanged() {
    setState(() {});
  }

  void _onControllerChanged() {
    if (_txsVersion != txController.version) {
      setState(() {
        txs = txController.items;
        _txsVersion = txController.version;
      });
    }
  }

  void _setFilterAndSortDefault() {
    switch (_viewMode) {
      case TransactionsViewMode.active:
        _sortMode = states.get('tx-sort-active', defaultValue: 2);
        _filterMode = states.get('tx-filter-active', defaultValue: 0);
        break;

      case TransactionsViewMode.overview:
        _sortMode = states.get('tx-sort-overview', defaultValue: 2);
        _filterMode = states.get('tx-filter-overview', defaultValue: 0);
        break;
      case TransactionsViewMode.journal:
        _sortMode = states.get('tx-sort-journal', defaultValue: 0);
        _filterMode = states.get('tx-filter-journal', defaultValue: 0);
        break;
      case TransactionsViewMode.history:
        _sortMode = states.get('tx-sort-history', defaultValue: 2);
        _filterMode = states.get('tx-filter-history', defaultValue: 0);
        break;
      case TransactionsViewMode.finalized:
        _filterMode = states.get('tx-filter-finalized', defaultValue: 0);
        break;
    }
  }

  void _detectFilterAndSortOptions() {
    _sortableOptions = const {};
    _filterableOptions = const {};
    switch (_viewMode) {
      case TransactionsViewMode.active:
        _sortableOptions = const {0: "Alphabetically", 1: "Oldest Trades", 2: "Latest Trades"};
        _filterableOptions = const {0: "Tradable Only", 1: "All Trades"};
        break;

      case TransactionsViewMode.overview:
        _sortableOptions = const {0: "Alphabetically", 1: "Oldest Trades", 2: "Latest Trades"};
        _filterableOptions = const {0: "Tradable Only", 1: "All Trades"};
        break;
      case TransactionsViewMode.journal:
        _sortableOptions = const {};
        _filterableOptions = const {
          0: "Show All",
          1: "Active Trades",
          2: "Partial Trades",
          3: "Inactive Trades",
          4: "Closed Trades",
          5: "Finalized Trades",
        };
        break;
      case TransactionsViewMode.history:
        _sortableOptions = const {0: "Alphabetically", 1: "Oldest Trades", 2: "Latest Trades"};
        _filterableOptions = const {};
        break;
      case TransactionsViewMode.finalized:
        _sortableOptions = const {};
        _filterableOptions = const {0: "By Result", 1: "By Capital"};
        break;
    }
  }

  @override
  Widget actionbarLeftAction() {
    if (crxController.isEmpty()) return const SizedBox.shrink();
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 10,
      children: [
        if (txController.isNotEmpty()) ...[
          Wrap(
            spacing: 4,
            children: [
              WidgetsButtonsAction(
                key: const Key("view-active"),
                icon: Icons.show_chart,
                padding: const EdgeInsets.all(8),
                iconSize: 20,
                minimumSize: const Size(40, 40),
                tooltip: "Active Trading",
                evaluator: (s) {
                  if (_viewMode == TransactionsViewMode.active) {
                    s.active();
                  } else {
                    s.normal();
                  }
                },
                onPressed: (_) {
                  setState(() {
                    _viewMode = TransactionsViewMode.active;
                    _setFilterAndSortDefault();
                    _detectFilterAndSortOptions();

                    states.set('tx-view-mode', TransactionsViewMode.active.name);
                  });
                },
              ),
              WidgetsButtonsAction(
                key: const Key("view-balance"),
                icon: Icons.account_balance_wallet_outlined,
                padding: const EdgeInsets.all(8),
                iconSize: 20,
                minimumSize: const Size(40, 40),
                tooltip: "Balance Overview",
                evaluator: (s) {
                  if (_viewMode == TransactionsViewMode.overview) {
                    s.active();
                  } else {
                    s.normal();
                  }
                },
                onPressed: (_) {
                  setState(() {
                    _viewMode = TransactionsViewMode.overview;
                    _setFilterAndSortDefault();
                    _detectFilterAndSortOptions();

                    states.set('tx-view-mode', TransactionsViewMode.overview.name);
                  });
                },
              ),
              WidgetsButtonsAction(
                key: const Key("view-journal"),
                icon: Icons.article_outlined,
                padding: const EdgeInsets.all(8),
                iconSize: 20,
                minimumSize: const Size(40, 40),
                tooltip: "Journal View",
                evaluator: (s) {
                  if (_viewMode == TransactionsViewMode.journal) {
                    s.active();
                  } else {
                    s.normal();
                  }
                },
                onPressed: (_) {
                  setState(() {
                    _viewMode = TransactionsViewMode.journal;
                    _setFilterAndSortDefault();
                    _detectFilterAndSortOptions();

                    states.set('tx-view-mode', TransactionsViewMode.journal.name);
                  });
                },
              ),
              WidgetsButtonsAction(
                key: const Key("view-finalized"),
                icon: Icons.wallet_giftcard,
                padding: const EdgeInsets.all(8),
                iconSize: 20,
                minimumSize: const Size(40, 40),
                tooltip: "Finalized view",
                evaluator: (s) {
                  if (_viewMode == TransactionsViewMode.finalized) {
                    s.active();
                  } else {
                    s.normal();
                  }
                },
                onPressed: (_) {
                  setState(() {
                    _viewMode = TransactionsViewMode.finalized;
                    _setFilterAndSortDefault();
                    _detectFilterAndSortOptions();

                    states.set('tx-view-mode', TransactionsViewMode.finalized.name);
                  });
                },
              ),
              WidgetsButtonsAction(
                key: const Key("view-history"),
                icon: Icons.history,
                padding: const EdgeInsets.all(8),
                iconSize: 20,
                minimumSize: const Size(40, 40),
                tooltip: "History View",
                evaluator: (s) {
                  if (_viewMode == TransactionsViewMode.history) {
                    s.active();
                  } else {
                    s.normal();
                  }
                },
                onPressed: (_) {
                  setState(() {
                    _viewMode = TransactionsViewMode.history;
                    _setFilterAndSortDefault();
                    _detectFilterAndSortOptions();

                    states.set('tx-view-mode', TransactionsViewMode.history.name);
                  });
                },
              ),
            ],
          ),

          if (_sortableOptions.isNotEmpty || _filterableOptions.isNotEmpty) const WidgetsSeparator(),

          if (_sortableOptions.isNotEmpty || _filterableOptions.isNotEmpty)
            Wrap(
              spacing: 4,
              children: [if (_sortableOptions.isNotEmpty) _buildSorter(), if (_filterableOptions.isNotEmpty) _buildFilter()],
            ),

          if (_viewMode == TransactionsViewMode.active ||
              _viewMode == TransactionsViewMode.overview ||
              _viewMode == TransactionsViewMode.history ||
              _viewMode == TransactionsViewMode.finalized)
            const WidgetsSeparator(),

          if (_viewMode == TransactionsViewMode.active ||
              _viewMode == TransactionsViewMode.overview ||
              _viewMode == TransactionsViewMode.history ||
              _viewMode == TransactionsViewMode.finalized)
            Wrap(
              spacing: 4,
              children: [
                WidgetsButtonsAction(
                  key: const Key("toggle-hide-button"),
                  icon: Icons.expand_less,
                  padding: const EdgeInsets.all(0),
                  iconSize: 18,
                  minimumSize: const Size(40, 40),
                  tooltip: "Hide content",
                  onPressed: (_) {
                    states.set("tx-toggle-panels", 'close');
                    setState(() {});
                  },
                ),
                WidgetsButtonsAction(
                  key: const Key("toggle-show-button"),
                  icon: Icons.expand_more,
                  padding: const EdgeInsets.all(0),
                  iconSize: 18,
                  minimumSize: const Size(40, 40),
                  tooltip: "Show content",
                  onPressed: (_) {
                    states.set("tx-toggle-panels", 'show');
                    setState(() {});
                  },
                ),
              ],
            ),
          if (_viewMode == TransactionsViewMode.active ||
              _viewMode == TransactionsViewMode.overview ||
              _viewMode == TransactionsViewMode.history)
            const WidgetsSeparator(),
        ],

        WidgetsButtonsDropdown(
          maxVisible: 1,
          iconWidth: 34,
          iconHeight: 34,
          menuWidth: 120,
          menuAlignRight: true,
          listener: txController,
          dotEvaluator: (menuController) {
            return [
              WidgetsButtonActionState.action,
              if (txController.hasDeletableRoot()) WidgetsButtonActionState.error,
              if (txController.hasClosableLeaf()) WidgetsButtonActionState.warning,
              if (txController.hasFinalizable()) WidgetsButtonActionState.warning,
              WidgetsButtonActionState.primary,
              if (txController.isNotEmpty()) WidgetsButtonActionState.action,
              if (txController.isNotEmpty()) WidgetsButtonActionState.error,
            ];
          },
          children: [
            WidgetsDialogsShowForm(
              key: const Key("add-button"),
              tooltip: "Add new transaction",
              label: "Create New",
              buildForm: _buildForm,
              evaluator: (s) {
                if (crxController.isEmpty()) {
                  s.disable();
                } else {
                  s.action();
                }
              },
            ),

            if (txController.hasDeletableRoot())
              WidgetsDialogsShowForm(
                key: const Key("delete-multiple-button"),
                icon: Icons.delete,
                tooltip: "Delete all transactions",
                label: "Delete",
                initialState: WidgetsButtonActionState.error,
                buildForm: (dialogContext) {
                  return TransactionsDialogsBatchAction(
                    transactions: txs,
                    mode: TransactionsBatchActionMode.delete,
                    onSave: (e) => actionableFormSave<TransactionsModel>(
                      context,
                      dialogContext: dialogContext,
                      successMessage: "All transactions deleted.",
                      error: e,
                    ),
                  );
                },
              ),

            if (txController.hasClosableLeaf())
              WidgetsDialogsShowForm(
                key: const Key("close-multiple-button"),
                icon: Icons.close,
                tooltip: "Close all closable transactions",
                label: "Close",
                initialState: WidgetsButtonActionState.warning,
                buildForm: (dialogContext) {
                  return TransactionsDialogsBatchAction(
                    transactions: txs,
                    mode: TransactionsBatchActionMode.close,
                    onSave: (e) => actionableFormSave<TransactionsModel>(
                      context,
                      dialogContext: dialogContext,
                      successMessage: "Transactions closed successfully.",
                      error: e,
                    ),
                  );
                },
              ),

            if (txController.hasFinalizable())
              WidgetsDialogsShowForm(
                key: const Key("finalize-multiple-button"),
                icon: Icons.close_fullscreen,
                tooltip: "Finalize all finalizable transactions",
                label: "Finalize",
                initialState: WidgetsButtonActionState.warning,
                buildForm: (dialogContext) {
                  return TransactionsDialogsBatchAction(
                    transactions: txs,
                    mode: TransactionsBatchActionMode.finalize,
                    onSave: (e) => actionableFormSave<TransactionsModel>(
                      context,
                      dialogContext: dialogContext,
                      successMessage: "All transactions finalized.",
                      error: e,
                    ),
                  );
                },
              ),

            WidgetsDialogsImport(
              key: const Key("import-button-batch"),
              tooltip: "Import transactions to database",
              label: "Import DB",
              iconSize: 20,
              minimumSize: const Size(40, 40),
              padding: const EdgeInsets.all(8),
              showDialogBeforeImport: true,
              onImport: (String json) async {
                await txController.importDatabase(json);
                setState(() {});
                states.removeByPrefix('tx-group');
              },
            ),

            if (txController.isNotEmpty())
              WidgetsDialogsExport(
                key: const Key("export-button-batch"),
                tooltip: "Export transactions from database",
                label: "Export DB",
                suggestedPrefix: "transactions_",
                onExport: txController.exportDatabase,
                isEmpty: txController.isEmpty,
              ),

            if (txController.isNotEmpty())
              WidgetsDialogsReset(
                key: const Key("reset-button-batch"),
                tooltip: "Reset transactions database",
                label: "Reset DB",
                dialogTitle: "Delete All Transactions",
                dialogMessage:
                    "This will delete all transactions and all of its history.\n"
                    "This action cannot be undone.",
                onWipe: () {
                  states.removeByPrefix('tx-group');
                  return txController.wipe();
                },
                isEmpty: txController.isEmpty,
              ),
          ],
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    if (crxController.isEmpty()) {
      actionbarRemove();
      actionbarRegister("Transactions");

      return WidgetsScreensFetchCryptos(description: 'You need to fetch the latest crypto list before adding transactions.');
    }

    if (txs.isEmpty) {
      actionbarRemove();
      actionbarRegister("Transactions");

      return WidgetsScreensEmpty(
        title: "Add Transaction",
        addTitle: "Add New",
        addTooltip: "Create new transaction entry",
        addEvaluator: crxController.isNotEmpty,
        importTitle: "Import",
        importTooltip: "Import transactions to database",
        importEvaluator: () => true,
        importCallback: (json) async => await txController.importDatabase(json),
        addForm: _buildForm,
      );
    }

    actionbarRegister("Trading View");

    inputTheme ??= Theme.of(context).inputDecorationTheme.copyWith(isDense: true, constraints: const BoxConstraints(maxHeight: 38));

    return AppContent(children: [_buildScreen()]);
  }

  Widget _buildForm(BuildContext dialogContext) {
    return Center(
      child: TransactionFormCreate(
        onSave: (e, stx) => actionableFormSave<TransactionsModel>(
          context,
          dialogContext: dialogContext,
          successMessage: "Transaction saved",
          broadcastMessage: "New Transaction created",
          broadcast: true,
          error: e,
        ),
      ),
    );
  }

  Widget _buildSorter() {
    return DropdownMenu<int>(
      key: ValueKey("sorter-$_viewMode"),
      initialSelection: _sortMode,
      alignmentOffset: const Offset(0, 3),
      requestFocusOnTap: false,
      inputDecorationTheme: inputTheme,
      showTrailingIcon: false,
      dropdownMenuEntries: _sortableOptions.entries.map((e) {
        return DropdownMenuEntry<int>(value: e.key, label: e.value);
      }).toList(),
      onSelected: (value) {
        if (value == null) return;
        setState(() => _sortMode = value);

        switch (_viewMode) {
          case TransactionsViewMode.active:
            states.set('tx-sort-active', value);
            break;
          case TransactionsViewMode.overview:
            states.set('tx-sort-overview', value);
            break;
          case TransactionsViewMode.journal:
            states.set('tx-sort-journal', value);
            break;
          case TransactionsViewMode.history:
            states.set('tx-sort-history', value);
            break;
          case TransactionsViewMode.finalized:
            break;
        }
      },
    );
  }

  Widget _buildFilter() {
    return DropdownMenu<int>(
      key: ValueKey("filter-$_viewMode"),
      initialSelection: _filterableOptions.containsKey(_filterMode) ? _filterMode : _filterableOptions.keys.first,
      requestFocusOnTap: false,
      alignmentOffset: const Offset(0, 3),
      showTrailingIcon: false,
      inputDecorationTheme: inputTheme,
      dropdownMenuEntries: _filterableOptions.entries.map((e) {
        return DropdownMenuEntry<int>(value: e.key, label: e.value);
      }).toList(),
      onSelected: (value) {
        if (value == null) return;
        setState(() => _filterMode = value);

        switch (_viewMode) {
          case TransactionsViewMode.active:
            states.set('tx-filter-active', value);
            break;
          case TransactionsViewMode.overview:
            states.set('tx-filter-overview', value);
            break;
          case TransactionsViewMode.journal:
            states.set('tx-filter-journal', value);
            break;
          case TransactionsViewMode.history:
            states.set('tx-filter-history', value);
            break;
          case TransactionsViewMode.finalized:
            states.set('tx-filter-finalized', value);
            break;
        }
      },
    );
  }

  void _handleStatusChange() {}

  Widget _buildScreen() {
    switch (_viewMode) {
      case TransactionsViewMode.overview:
        actionbarRegister("Transaction Balance");

        return Padding(
          key: const ValueKey('tx-screen-overview'),
          padding: const EdgeInsets.only(left: 16, right: 16),
          child: TransactionsOverviewView(
            transactions: txs,
            filterMode: _filterMode,
            sortMode: _sortMode,
            onStatusChanged: _handleStatusChange,
          ),
        );

      case TransactionsViewMode.active:
        actionbarRegister("Trading View");

        return Padding(
          key: const ValueKey('tx-screen-active'),
          padding: const EdgeInsets.only(left: 16, right: 16),
          child: TransactionsActiveView(
            transactions: txs,
            filterMode: _filterMode,
            sortMode: _sortMode,
            onStatusChanged: _handleStatusChange,
          ),
        );

      case TransactionsViewMode.journal:
        actionbarRegister("Transaction Overview");

        return Padding(
          key: const ValueKey('tx-screen-journal'),
          padding: const EdgeInsets.only(left: 16, right: 16, bottom: 12),
          child: TransactionsJournalView(filterMode: _filterMode, transactions: txs, onStatusChanged: _handleStatusChange),
        );

      case TransactionsViewMode.history:
        actionbarRegister("Transaction History");

        return Padding(
          key: const ValueKey('tx-screen-history'),
          padding: const EdgeInsets.only(left: 16, right: 16, bottom: 12),
          child: TransactionHistory(sortMode: _sortMode, transactions: txs, onStatusChanged: _handleStatusChange),
        );

      case TransactionsViewMode.finalized:
        actionbarRegister("Finalized Transactions");

        return Padding(
          key: const ValueKey('tx-screen-finalized'),
          padding: const EdgeInsets.only(left: 16, right: 16),
          child: TransactionsFinalizedView(transactions: txs, filterMode: _filterMode, onStatusChanged: _handleStatusChange),
        );
    }
  }
}
