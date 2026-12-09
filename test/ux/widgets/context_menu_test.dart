import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jxledger/widgets/context_menu.dart';

import '../../support/ux.dart';

void main() {
  testWidgets('context menu renders button items', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: WidgetsContextMenu(
            anchor: const Offset(20, 20),
            buttonItems: [
              ContextMenuButtonItem(onPressed: () {}, label: 'Copy'),
              ContextMenuButtonItem(onPressed: () {}, label: 'Select all'),
            ],
          ),
        ),
      ),
    );
    await settleWidgets(tester);

    expect(find.text('Copy'), findsOneWidget);
    expect(find.text('Select all'), findsOneWidget);
  });
}
