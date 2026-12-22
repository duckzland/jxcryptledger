import 'package:material_ui/material_ui.dart';

import '../core/locator.dart';
import '../features/cryptos/controller.dart';
import '../features/rates/controller.dart';
import '../features/transactions/controller.dart';
import '../features/watchboard/panels/controller.dart';
import '../features/watchers/controller.dart';
import '../ipc/client.dart';
import '../ipc/mixins/broadcaster.dart';
import '../ipc/protocol/event.dart';
import '../ipc/server.dart';
import '../ipc/status/op.dart';
import '../widgets/notify.dart';
import 'drawer.dart';
import 'exceptions.dart';
import 'router.dart';
import 'topbar.dart';

class AppLayout extends StatefulWidget {
  static void Function(String)? setTitle;
  static void Function(Widget?)? setActions;

  final String title;
  final Widget child;

  const AppLayout({super.key, required this.title, required this.child});

  @override
  State<AppLayout> createState() => _AppLayoutState();
}

class _AppLayoutState extends State<AppLayout> with IpcMixinsBroadcaster {
  CryptosController get _cryptos => CoreLocator.getit<CryptosController>();
  RatesController get _rates => CoreLocator.getit<RatesController>();
  TransactionsController get _tx => CoreLocator.getit<TransactionsController>();
  PanelsController get _px => CoreLocator.getit<PanelsController>();
  WatchersController get _wx => CoreLocator.getit<WatchersController>();

  @override
  IpcClient get ipcClient => CoreLocator.getit<IpcClient>();

  @override
  IpcServer get ipcServer => CoreLocator.getit<IpcServer>();

  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  final ValueNotifier<Widget?> _actions = ValueNotifier(null);
  final ValueNotifier<String> _title = ValueNotifier("");

  @override
  void initState() {
    super.initState();
    _title.value = widget.title;

    AppLayout.setTitle = (t) => _title.value = t;
    AppLayout.setActions = (a) => _actions.value = a;

    _rates.checkIfNeedRates = _checkIfNeedRates;

    broadcasterListen();
  }

  @override
  void dispose() {
    _actions.dispose();
    _title.dispose();
    broadcasterDispose();
    super.dispose();
  }

  @override
  void broadcasterAction(IpcBroadcastEvent event) {
    if (event.op == IpcStatusOp.getCode("broadcast") && event.action == "notify") {
      switch (event.key) {
        case "success":
          widgetsNotifySuccess(event.payload);
        case "error":
          widgetsNotifyError(event.payload);
        case "warning":
          widgetsNotifyWarning(event.payload);
      }
    }
  }

  bool _checkIfNeedRates() => _cryptos.isNotEmpty() || _tx.isNotEmpty() || _px.isNotEmpty() || _wx.isNotEmpty();

  Future<void> _fetchCryptos() async {
    try {
      await _cryptos.fetch();
      widgetsNotifySuccess("Cryptocurrency list successfully retrieved.");
    } on NetworkingException catch (e) {
      widgetsNotifyError(e.userMessage);
    }
  }

  Future<void> _refreshRates() async {
    try {
      await _rates.refreshRates();
      widgetsNotifySuccess("Refreshed rates from exchange.");
    } on NetworkingException catch (e) {
      widgetsNotifyError(e.userMessage);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<String>(
      valueListenable: AppRouter.location,
      builder: (context, location, _) {
        return LayoutBuilder(
          builder: (context, constraints) {
            final isCompact = constraints.maxWidth < 800;

            return Scaffold(
              key: _scaffoldKey,
              drawer: isCompact
                  ? AppDrawer(
                      location: location,
                      titleListenable: _title,
                      hasRates: _rates.hasRates,
                      onFetchCryptos: _fetchCryptos,
                      onRefreshRates: _refreshRates,
                    )
                  : null,
              body: Column(
                children: [
                  AppTopBar(
                    location: location,
                    isCompact: isCompact,
                    titleListenable: _title,
                    actionsListenable: _actions,
                    onOpenDrawer: () => _scaffoldKey.currentState?.openDrawer(),
                    onFetchCryptos: _fetchCryptos,
                    onRefreshRates: _refreshRates,
                    checkIfNeedRates: _checkIfNeedRates,
                  ),
                  Expanded(
                    child: Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: widget.child),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}
