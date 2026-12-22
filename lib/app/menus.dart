import 'package:material_ui/material_ui.dart';

class AppMenuItem {
  final IconData icon;
  final String title;
  final String target;

  const AppMenuItem(this.icon, this.title, this.target);
}

const List<AppMenuItem> appMenus = [
  AppMenuItem(Icons.account_balance_wallet, "Manage transactions", "/transactions"),
  AppMenuItem(Icons.candlestick_chart, "Display watchboard", "/watchboard"),
  AppMenuItem(Icons.add_alarm, "Manage rate watchers", "/watchers"),
  AppMenuItem(Icons.archive, "Manage data archives", "/archives"),
  AppMenuItem(Icons.handyman, "Use crypto tools", "/tools"),
  AppMenuItem(Icons.settings, "Settings", "/settings"),
];
