import 'package:material_ui/material_ui.dart';

import '../../app/constants.dart';
import '../../app/theme.dart';
import '../../core/locator.dart';
import '../../widgets/backgrounds/gridorbs.dart';
import '../../widgets/panel.dart';
import 'controller.dart';

class SystemErrorPage extends StatefulWidget {
  const SystemErrorPage({super.key});

  @override
  State<SystemErrorPage> createState() => _SystemErrorPageState();
}

class _SystemErrorPageState extends State<SystemErrorPage> {
  SystemErrorController get controller => CoreLocator.getit<SystemErrorController>();

  @override
  void initState() {
    super.initState();
    controller.init();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: WidgetsBackgroundsGridOrbs(
        child: Stack(
          children: [
            Center(
              child: WidgetsPanel(child: SizedBox(width: 320, child: _buildErrorUI())),
            ),
            Align(
              alignment: Alignment.bottomRight,
              child: Padding(
                padding: const EdgeInsets.all(8.0),
                child: Text('v$appVersion', style: const TextStyle(fontSize: 12, color: AppTheme.textInactive)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildErrorUI() {
    return Column(
      spacing: 20,
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Icons.error_outline, size: 64, color: Colors.redAccent),
        Text(
          "Critical Error",
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.redAccent),
        ),
        Text(
          "Oops, something went wrong.\n"
          "The app has paused to keep your data safe.\n\n"
          "Please restart the app.\n"
          "If the problem continues, close any leftover app windows using Task Manager.",
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 16, color: AppTheme.textMuted),
        ),
      ],
    );
  }
}
