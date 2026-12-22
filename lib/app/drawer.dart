import 'package:material_ui/material_ui.dart';

import 'menus.dart';
import 'router.dart';
import 'theme.dart';

class AppDrawer extends StatelessWidget {
  final String location;
  final ValueNotifier<String> titleListenable;
  final bool hasRates;
  final Future<void> Function() onFetchCryptos;
  final Future<void> Function() onRefreshRates;

  const AppDrawer({
    super.key,
    required this.location,
    required this.titleListenable,
    required this.hasRates,
    required this.onFetchCryptos,
    required this.onRefreshRates,
  });

  @override
  Widget build(BuildContext context) {
    return Drawer(
      child: ListView(
        children: [
          Container(
            height: 60,
            color: AppTheme.menuHeaderBg,
            alignment: Alignment.centerLeft,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: ValueListenableBuilder<String>(
              valueListenable: titleListenable,
              builder: (_, title, _) => Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
            ),
          ),
          for (final item in appMenus)
            ListTile(
              key: ValueKey(item.target),
              leading: Icon(item.icon),
              title: Text(item.title),
              selected: location == item.target,
              selectedColor: AppTheme.text,
              selectedTileColor: AppTheme.primary,
              onTap: () {
                Navigator.pop(context);
                AppRouter.go(item.target);
              },
            ),
          const Divider(),
          ListTile(
            key: const Key('refresh-cryptos'),
            leading: const Icon(Icons.refresh),
            title: const Text("Refresh Cryptos"),
            onTap: () {
              Navigator.pop(context);
              onFetchCryptos();
            },
          ),
          if (hasRates)
            ListTile(
              key: const Key('refresh-rates'),
              leading: const Icon(Icons.autorenew),
              title: const Text("Refresh Rates"),
              onTap: () {
                Navigator.pop(context);
                onRefreshRates();
              },
            ),
          const Divider(),
          ListTile(
            key: const Key('close-menu'),
            leading: const Icon(Icons.close),
            title: const Text("Close Menu"),
            onTap: () => Navigator.pop(context),
          ),
        ],
      ),
    );
  }
}
