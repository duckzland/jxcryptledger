import 'package:material_ui/material_ui.dart';
import 'package:flutter/foundation.dart';

import '../mixins/state.dart';
import '../widgets/debug.dart';

import 'router.dart';
import 'scroll_behavior.dart';
import 'theme.dart';

final GlobalKey<NavigatorState> rootNavigatorKey = GlobalKey<NavigatorState>();

class AppRoot extends StatefulWidget {
  const AppRoot({super.key});

  @override
  State<AppRoot> createState() => _AppRootState();
}

class _AppRootState extends State<AppRoot> with MixinsState {
  static const double _minAppWidth = 360.0;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'JXLedger',
      navigatorKey: rootNavigatorKey,
      theme: AppTheme.dark,
      darkTheme: AppTheme.dark,
      themeMode: ThemeMode.system,
      home: AppRouter.view,
      builder: (context, child) {
        final mq = MediaQuery.of(context);
        final bool isTooNarrow = mq.size.width < _minAppWidth;
        final double effectiveWidth = isTooNarrow ? _minAppWidth : mq.size.width;

        states.set('viewport-width', effectiveWidth);
        states.set('viewport-height', mq.size.height);

        Widget content = child!;

        if (kDebugMode || kProfileMode) {
          content = Column(
            children: [
              Expanded(child: content),
              const WidgetsDebug(),
            ],
          );
        }

        if (isTooNarrow) {
          content = SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: SizedBox(width: _minAppWidth, height: mq.size.height, child: content),
          );
        }

        return ExcludeSemantics(
          child: MediaQuery(
            data: mq.copyWith(size: Size(effectiveWidth, mq.size.height), textScaler: TextScaler.noScaling),
            child: ScrollConfiguration(behavior: const AppScrollBehavior(), child: content),
          ),
        );
      },
    );
  }
}
