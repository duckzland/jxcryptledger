import 'package:material_ui/material_ui.dart';

class WidgetsScrollable extends StatefulWidget {
  final Widget Function(BuildContext context, ScrollController controller) builder;
  const WidgetsScrollable({super.key, required this.builder});

  @override
  State<WidgetsScrollable> createState() => _ScrollControllerBuilderState();
}

class _ScrollControllerBuilderState extends State<WidgetsScrollable> {
  final _controller = ScrollController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _controller);
}
