import 'package:material_ui/material_ui.dart';

import '../app/theme.dart';

mixin MixinsSuffix<T extends StatefulWidget> on State<T> {
  String get suffixText => "";

  void suffixOnUseMax() {}
  void suffixOnClean() {}
  void suffixOnCopy() {}
  void suffixOnReverse() {}
  void suffixOnRate() {}
  void suffixOnMode() {}

  ButtonStyle _suffixButtonStyling(Color hoverColor) {
    return ButtonStyle(
      overlayColor: WidgetStateProperty.all(Colors.transparent),
      foregroundColor: WidgetStateProperty.resolveWith<Color>((states) {
        if (states.contains(WidgetState.hovered)) {
          return hoverColor;
        }
        return AppTheme.textMuted;
      }),
      padding: WidgetStateProperty.all(EdgeInsets.only(left: 3.0, right: 3.0, top: 5.0, bottom: 5.0)),
      minimumSize: WidgetStateProperty.all(const Size(16, 16)),
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
    );
  }

  Widget suffixIconText() {
    return Text("$suffixText ", style: TextStyle(color: AppTheme.textMuted));
  }

  Widget suffixIconUseMax(String tooltip) {
    return IconButton(
      icon: Icon(Icons.keyboard_double_arrow_up),
      iconSize: 16,
      constraints: const BoxConstraints(),
      visualDensity: VisualDensity.compact,
      mouseCursor: SystemMouseCursors.click,
      tooltip: tooltip,
      style: _suffixButtonStyling(AppTheme.action),
      onPressed: suffixOnUseMax,
    );
  }

  Widget suffixIconCopy(String tooltip) {
    return IconButton(
      icon: Icon(Icons.copy),
      iconSize: 16,
      constraints: const BoxConstraints(),
      visualDensity: VisualDensity.compact,
      mouseCursor: SystemMouseCursors.click,
      tooltip: tooltip,
      style: _suffixButtonStyling(AppTheme.action),
      onPressed: suffixOnCopy,
    );
  }

  Widget suffixIconClean(String tooltip) {
    return IconButton(
      icon: Icon(Icons.close),
      iconSize: 16,
      constraints: const BoxConstraints(),
      visualDensity: VisualDensity.compact,
      mouseCursor: SystemMouseCursors.click,
      tooltip: tooltip,
      style: _suffixButtonStyling(AppTheme.error),
      onPressed: suffixOnClean,
    );
  }

  Widget suffixIconReverse(String tooltip) {
    return IconButton(
      icon: Icon(Icons.swap_horiz),
      iconSize: 16,
      constraints: const BoxConstraints(),
      visualDensity: VisualDensity.compact,
      mouseCursor: SystemMouseCursors.click,
      tooltip: tooltip,
      style: _suffixButtonStyling(AppTheme.action),
      onPressed: suffixOnReverse,
    );
  }

  Widget suffixIconRate(String tooltip) {
    return IconButton(
      icon: Icon(Icons.download),
      iconSize: 16,
      constraints: const BoxConstraints(),
      visualDensity: VisualDensity.compact,
      mouseCursor: SystemMouseCursors.click,
      tooltip: tooltip,
      style: _suffixButtonStyling(AppTheme.action),
      onPressed: suffixOnRate,
    );
  }

  Widget suffixIconMode(String tooltip) {
    return IconButton(
      icon: Icon(Icons.calculate),
      iconSize: 18,
      constraints: const BoxConstraints(),
      visualDensity: VisualDensity.compact,
      mouseCursor: SystemMouseCursors.click,
      tooltip: tooltip,
      style: _suffixButtonStyling(AppTheme.action),
      onPressed: suffixOnMode,
    );
  }
}
