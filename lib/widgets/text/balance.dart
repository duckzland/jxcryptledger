import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../numbers/flow.dart';
import 'selectable.dart';

class WidgetsTextBalance extends StatelessWidget {
  final String text;
  final double value;
  final double comparator;
  final double? fontSize;
  final bool? hidePrefix;
  final bool? animated;
  final bool? selectable;
  final FontWeight? fontWeight;

  const WidgetsTextBalance({
    super.key,
    required this.text,
    this.value = 0.0,
    this.comparator = 0.0,
    this.fontSize,
    this.hidePrefix,
    this.animated = false,
    this.selectable = true,
    this.fontWeight,
  });

  int _mode() {
    if (value == comparator) return 0;
    if (value > comparator) return 1;
    return -1;
  }

  Color _colorForMode(int mode) {
    switch (mode) {
      case 1:
        return AppTheme.profit;
      case -1:
        return AppTheme.loss;
      default:
        return AppTheme.text;
    }
  }

  String _prefixForMode(int mode) {
    if (hidePrefix == true) {
      return "";
    }
    switch (mode) {
      case 1:
        return "+";
      case -1:
        return value > 0 ? "-" : "";
      default:
        return "";
    }
  }

  @override
  Widget build(BuildContext context) {
    final mode = _mode();
    final prefix = _prefixForMode(mode);

    String cleanText = text;
    if (hidePrefix == true) {
      cleanText = text.replaceFirst(RegExp(r'-(?=\d)'), '');
    }

    final color = _colorForMode(cleanText == "-" ? 0 : mode);

    if (animated == null || !animated!) {
      return selectable == true
          ? WidgetsTextSelectable(
              "$prefix$cleanText",
              style: TextStyle(color: color, fontSize: fontSize, fontWeight: fontWeight),
            )
          : Text(
              "$prefix$cleanText",
              style: TextStyle(color: color, fontSize: fontSize, fontWeight: fontWeight),
            );
    }

    return WidgetsNumbersFlow(
      begin: "",
      end: cleanText,
      prefix: prefix,
      selectable: selectable!,
      style: TextStyle(color: color, fontSize: fontSize, fontWeight: fontWeight),
    );
  }
}
