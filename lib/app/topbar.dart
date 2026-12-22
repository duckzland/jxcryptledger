import 'package:material_ui/material_ui.dart';

import '../core/locator.dart';
import '../features/cryptos/controller.dart';
import '../features/rates/controller.dart';
import '../widgets/buttons/action.dart';
import '../widgets/separator.dart';
import 'menus.dart';
import 'router.dart';
import 'theme.dart';

class AppTopBar extends StatelessWidget {
  final String location;
  final bool isCompact;
  final ValueNotifier<String> titleListenable;
  final ValueNotifier<Widget?> actionsListenable;
  final VoidCallback onOpenDrawer;
  final Future<void> Function() onFetchCryptos;
  final Future<void> Function() onRefreshRates;
  final bool Function() checkIfNeedRates;

  const AppTopBar({
    super.key,
    required this.location,
    required this.isCompact,
    required this.titleListenable,
    required this.actionsListenable,
    required this.onOpenDrawer,
    required this.onFetchCryptos,
    required this.onRefreshRates,
    required this.checkIfNeedRates,
  });

  @override
  Widget build(BuildContext context) {
    final cryptos = CoreLocator.getit<CryptosController>();
    final rates = CoreLocator.getit<RatesController>();

    return Container(
      height: 52,
      decoration: BoxDecoration(color: AppTheme.appBarBg),
      child: Row(
        spacing: 8,
        children: [
          if (!isCompact) _buildTitleBadge(),
          if (isCompact) const SizedBox(width: 8),
          isCompact ? _buildMenuToggler() : _buildNavigation(),
          const WidgetsSeparator(),
          Expanded(
            child: ValueListenableBuilder<Widget?>(
              valueListenable: actionsListenable,
              builder: (_, actions, _) => actions ?? const SizedBox.shrink(),
            ),
          ),
          if (!isCompact) _buildGlobalActions(cryptos, rates),
        ],
      ),
    );
  }

  Widget _buildTitleBadge() {
    return Container(
      height: 40,
      width: 194,
      margin: const EdgeInsets.only(right: 16),
      padding: const EdgeInsets.only(left: 16),
      alignment: Alignment.centerLeft,
      decoration: const BoxDecoration(
        color: AppTheme.appBarTitleBg,
        borderRadius: BorderRadius.only(topRight: Radius.circular(4), bottomRight: Radius.circular(4)),
      ),
      child: ValueListenableBuilder<String>(
        valueListenable: titleListenable,
        builder: (_, title, _) => Text(title, style: AppTheme.text700),
      ),
    );
  }

  Widget _buildMenuToggler() {
    return WidgetsButtonsAction(
      key: const Key("menu-toggler"),
      icon: Icons.menu,
      padding: const EdgeInsets.all(8),
      iconSize: 20,
      minimumSize: const Size(40, 40),
      tooltip: "Open menu",
      evaluator: (_) {},
      onPressed: (_) => onOpenDrawer(),
    );
  }

  Widget _buildNavigation() {
    return Wrap(
      spacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        for (final item in appMenus)
          WidgetsButtonsAction(
            key: ValueKey(item.target),
            icon: item.icon,
            padding: const EdgeInsets.all(8),
            iconSize: 20,
            minimumSize: const Size(40, 40),
            tooltip: item.title,
            evaluator: (s) => location == item.target ? s.active() : s.normal(),
            onPressed: (_) => AppRouter.go(item.target),
          ),
      ],
    );
  }

  Widget _buildGlobalActions(CryptosController cryptos, RatesController rates) {
    return Padding(
      padding: const EdgeInsets.only(right: 16),
      child: Row(
        spacing: 8,
        children: [
          const WidgetsSeparator(padding: EdgeInsets.symmetric(horizontal: 8)),
          Wrap(
            spacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              ListenableBuilder(
                listenable: cryptos,
                builder: (_, _) => WidgetsButtonsAction(
                  key: const Key("refresh-crypto"),
                  icon: Icons.refresh,
                  padding: const EdgeInsets.all(8),
                  iconSize: 20,
                  minimumSize: const Size(40, 40),
                  tooltip: "Refresh Cryptos",
                  evaluator: (s) => cryptos.isFetching ? s.progress() : s.reset(),
                  onPressed: (s) async {
                    s.progress();
                    await onFetchCryptos();
                    s.reset();
                  },
                ),
              ),
              ListenableBuilder(
                listenable: rates,
                builder: (_, _) => checkIfNeedRates()
                    ? WidgetsButtonsAction(
                        key: const Key("refresh-rates"),
                        icon: Icons.autorenew,
                        padding: const EdgeInsets.all(8),
                        iconSize: 20,
                        minimumSize: const Size(40, 40),
                        tooltip: "Refresh Rates",
                        evaluator: (s) => rates.isFetching ? s.progress() : s.reset(),
                        onPressed: (s) async {
                          s.progress();
                          await onRefreshRates();
                          s.reset();
                        },
                      )
                    : const SizedBox.shrink(),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
