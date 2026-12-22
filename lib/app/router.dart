import 'package:material_ui/material_ui.dart';

import '../app/layout.dart';
import '../core/mode.dart';
import '../features/archives/page.dart';
import '../features/tools/page.dart';
import '../features/transactions/page.dart';
import '../features/watchboard/page.dart';
import '../features/watchers/page.dart';
import '../system/error/page.dart';
import '../system/settings/page.dart';
import '../system/unlock/page.dart';
import 'page.dart';

class AppRouter {
  static final ValueNotifier<String> location = ValueNotifier(_resolveRedirect("/unlock"));

  /// Drop-in replacement for `context.go('/path')` — works with or without BuildContext!
  static void go(String path) {
    final target = _resolveRedirect(path);
    location.value = target;

    final title = _titleFor(target);
    if (title.isNotEmpty) {
      AppLayout.setTitle?.call(title);
    }
  }

  /// Exact same guard logic you had in GoRouter's `redirect`
  static String _resolveRedirect(String targetedPath) {
    final bool isAppUnlocked = CoreMode.isUnlocked;
    final bool headingToUnlock = targetedPath == "/unlock";
    final bool headingToError = targetedPath == "/error";

    if (!isAppUnlocked && !headingToUnlock && !headingToError) {
      return "/unlock";
    }

    if (isAppUnlocked && headingToUnlock) {
      return "/transactions";
    }

    return targetedPath;
  }

  static String _titleFor(String loc) {
    if (loc.startsWith("/transactions")) return "Transactions";
    if (loc.startsWith("/settings")) return "Settings";
    if (loc.startsWith("/watchers")) return "Rate Watchers";
    if (loc.startsWith("/watchboard")) return "Watchboard";
    if (loc.startsWith("/archives")) return "Data Archives";
    if (loc.startsWith("/tools")) return "Tools";
    return "";
  }

  static Widget _buildContent(String loc) {
    if (loc.startsWith("/unlock")) return SystemUnlockPage(key: const ValueKey("main-content"));
    if (loc.startsWith("/error")) return SystemErrorPage(key: const ValueKey("main-content"));
    if (loc.startsWith("/transactions")) return TransactionsPage(key: const ValueKey("main-content"));
    if (loc.startsWith("/watchboard")) return WatchboardPage(key: const ValueKey("main-content"));
    if (loc.startsWith("/watchers")) return WatchersPage(key: const ValueKey("main-content"));
    if (loc.startsWith("/archives")) return ArchivesPage(key: const ValueKey("main-content"));
    if (loc.startsWith("/tools")) return ToolsPage(key: const ValueKey("main-content"));
    if (loc.startsWith("/settings")) return SettingsPage(key: const ValueKey("main-content"));
    return SystemErrorPage(key: const ValueKey("main-content"));
  }

  /// Pass `AppRouter.view` as `home:` in `MaterialApp` inside `root.dart`
  static Widget get view => const _AppRouterView();
}

class _AppRouterView extends StatelessWidget {
  const _AppRouterView();

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<String>(
      valueListenable: AppRouter.location,
      builder: (context, loc, _) {
        final Widget page = AppPage(key: const ValueKey("main-page"), child: AppRouter._buildContent(loc));

        if (loc.startsWith("/error") || loc.startsWith("/unlock")) {
          return page;
        }

        return AppLayout(key: const ValueKey("main-layout"), title: AppRouter._titleFor(loc), child: page);
      },
    );
  }
}
