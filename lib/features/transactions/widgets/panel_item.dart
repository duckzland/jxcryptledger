import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../widgets/text/balance.dart';

class TransactionsWidgetsPanelItem extends StatelessWidget {
  final String title;
  final String subtitle;
  final double value;
  final double comparator;
  final bool? selectable;

  const TransactionsWidgetsPanelItem({
    super.key,
    required this.title,
    required this.subtitle,
    this.value = 0.0,
    this.comparator = 0.0,
    this.selectable = true,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      spacing: 1,
      children: [
        Text(title, style: const TextStyle(fontSize: 12, color: AppTheme.textMuted)),
        RepaintBoundary(
          child: WidgetsTextBalance(text: subtitle, value: value, comparator: comparator, fontSize: 13, selectable: selectable),
        ),
      ],
    );
  }
}
