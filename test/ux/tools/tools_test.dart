import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:jxledger/app/layout.dart';
import 'package:jxledger/app/router.dart';
import 'package:jxledger/features/cryptos/controller.dart';
import 'package:jxledger/features/rates/controller.dart';
import 'package:jxledger/features/tools/page.dart';
import 'package:jxledger/features/tools/screens/calculator.dart';
import 'package:jxledger/features/tools/screens/converter.dart';
import 'package:jxledger/features/tools/screens/qrcode.dart';
import 'package:jxledger/system/settings/states.dart';
import 'package:jxledger/widgets/numbers/flow.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../faker/controllers.dart';
import '../../faker/runtime.dart';
import '../../support/units.dart';
import '../../support/ux.dart';

class _ToolsTestHost extends StatefulWidget {
  final Widget child;

  const _ToolsTestHost({required this.child});

  @override
  State<_ToolsTestHost> createState() => _ToolsTestHostState();
}

class _ToolsTestHostState extends State<_ToolsTestHost> {
  Widget? _actions;

  @override
  void initState() {
    super.initState();
    AppLayout.setTitle = (_) {};
    AppLayout.setActions = _setActions;
  }

  void _setActions(Widget? actions) {
    if (mounted && _actions != actions) {
      setState(() => _actions = actions);
    }
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: rootNavigatorKey,
      home: Scaffold(
        body: Column(
          children: [
            _actions ?? const SizedBox.shrink(),
            Expanded(
              child: Center(child: SizedBox(width: 1400, child: widget.child)),
            ),
          ],
        ),
      ),
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final locator = GetIt.instance;
  late TestRuntime runtime;
  late CryptosControllerFaker cryptos;
  late RatesControllerFaker rates;
  late StateControllerFaker states;

  setUp(() async {
    runtime = await bootTestRuntime();
    cryptos = CryptosControllerFaker(fetchResult: testCryptos);
    rates = RatesControllerFaker(storedRates: {(1, 2): d('2.5')});
    states = StateControllerFaker();
    locator.registerSingleton<CryptosController>(cryptos);
    locator.registerSingleton<RatesController>(rates);
    locator.registerSingleton<StateController>(states);
  });

  tearDown(() async {
    AppLayout.setActions = null;
    AppLayout.setTitle = null;
    await runtime.dispose();
    await locator.reset();
  });

  Future<void> pumpTool(
    WidgetTester tester,
    Widget child, {
    bool withActions = false,
  }) async {
    await tester.binding.setSurfaceSize(const Size(1500, 1100));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      withActions
          ? _ToolsTestHost(child: child)
          : MaterialApp(
              navigatorKey: rootNavigatorKey,
              home: Scaffold(
                body: Center(child: SizedBox(width: 1400, child: child)),
              ),
            ),
    );
    await settleWidgets(tester);
  }

  Future<void> pumpDebounces(WidgetTester tester) async {
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 150));
    await settleWidgets(tester);
  }

  void captureClipboard(
    WidgetTester tester,
    void Function(String value) onCopied,
  ) {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          final arguments = call.arguments as Map<Object?, Object?>;
          onCopied(arguments['text'] as String);
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
  }

  testWidgets('tools page switches tools and persists the selected mode', (
    tester,
  ) async {
    await pumpTool(tester, const ToolsPage(), withActions: true);

    expect(find.byType(ToolsCalculatorView), findsOneWidget);

    await tester.tap(find.byTooltip('Converter'));
    await settleWidgets(tester);
    expect(find.byType(ToolsConverterView), findsOneWidget);
    expect(states.values['to-view-mode'], 'converter');

    await tester.tap(find.byTooltip('QR Generator'));
    await settleWidgets(tester);
    expect(find.byType(ToolsQRGeneratorView), findsOneWidget);
    expect(states.values['to-view-mode'], 'qrcode');

    await tester.tap(find.byTooltip('Calculator'));
    await settleWidgets(tester);
    expect(find.byType(ToolsCalculatorView), findsOneWidget);
    expect(states.values['to-view-mode'], 'calculator');
  });

  testWidgets('tools page restores the previously selected mode', (
    tester,
  ) async {
    states.values['to-view-mode'] = 'qrcode';

    await pumpTool(tester, const ToolsPage(), withActions: true);

    expect(find.byType(ToolsQRGeneratorView), findsOneWidget);
    expect(find.text('Source Text'), findsOneWidget);
  });

  testWidgets(
    'tools page prompts for crypto data and opens tools after fetch',
    (tester) async {
      cryptos.setCryptos([]);

      await pumpTool(tester, const ToolsPage(), withActions: true);

      expect(find.text('Cryptocurrency data not available'), findsOneWidget);
      expect(
        find.text(
          'You need to fetch the latest crypto list before using tools.',
        ),
        findsOneWidget,
      );
      expect(find.byType(ToolsCalculatorView), findsNothing);

      await tester.tap(find.text('Download'));
      await settleWidgets(tester);

      expect(cryptos.fetchCount, 1);
      expect(find.byType(ToolsCalculatorView), findsOneWidget);
    },
  );

  testWidgets('calculator retrieves and reverses a stored rate', (
    tester,
  ) async {
    await pumpTool(tester, const ToolsCalculatorView());

    await selectUxCrypto(tester, 'BTC', 1);
    await selectUxCrypto(tester, 'USD', 2, index: 1);
    await tester.tap(find.byTooltip('Retrieve current rate'));
    await settleWidgets(tester);

    final sellRateField = uxTextField(tester, 'Rate');
    expect(tester.widget<TextField>(sellRateField).controller!.text, '2.5');

    await tester.tap(find.byTooltip('Reverse amount'));
    await pumpDebounces(tester);

    expect(tester.widget<TextField>(sellRateField).controller!.text, '0.4');
    expect(states.values['tool-calculator-is-reversed'], isTrue);
  });

  testWidgets('calculator computes buyback return and copies the summary', (
    tester,
  ) async {
    String? copied;
    captureClipboard(tester, (value) => copied = value);
    await pumpTool(tester, const ToolsCalculatorView());

    await tester.enterText(uxTextField(tester, 'Amount'), '100');
    await selectUxCrypto(tester, 'BTC', 1);
    await selectUxCrypto(tester, 'USD', 2, index: 1);
    await tester.enterText(uxTextField(tester, 'Rate'), '2');
    await pumpDebounces(tester);
    await tester.enterText(uxTextField(tester, 'Rate', index: 1), '4');
    await pumpDebounces(tester);

    expect(find.text('Returned Amount'), findsOneWidget);
    expect(find.text('Net Profit/Loss:'), findsOneWidget);
    final result = tester
        .widgetList<WidgetsNumbersFlow>(find.byType(WidgetsNumbersFlow))
        .firstWhere((flow) => flow.suffix == ' BTC');
    expect(result.end, '50');

    await tester.tap(find.byTooltip('Copy calculation summary'));
    await settleWidgets(tester);
    expect(copied, contains('Converted 100 BTC to 200 USD'));
    expect(copied, contains('50 BTC was returned'));
  });

  testWidgets('calculator reset clears entered values and saved state', (
    tester,
  ) async {
    await pumpTool(tester, const ToolsCalculatorView());

    await tester.enterText(uxTextField(tester, 'Amount'), '100');
    await pumpDebounces(tester);
    expect(states.values['tool-calculator-source-amount'], '100');
    expect(find.text('Reset'), findsOneWidget);

    await tester.tap(find.text('Reset'));
    await settleWidgets(tester);

    expect(states.values['tool-calculator-source-amount'], isEmpty);
    expect(states.values['tool-calculator-sell-rate'], isEmpty);
    expect(states.values['tool-calculator-buyback-rate'], isEmpty);
    expect(states.values.containsKey('tool-calculator-source-crypto'), isFalse);
    expect(states.values.containsKey('tool-calculator-target-crypto'), isFalse);
    expect(find.text('Reset'), findsNothing);
    expect(
      tester.widget<TextField>(uxTextField(tester, 'Amount')).controller!.text,
      isEmpty,
    );
  });

  testWidgets('converter uses a stored rate and reset clears its state', (
    tester,
  ) async {
    String? copied;
    captureClipboard(tester, (value) => copied = value);
    await pumpTool(tester, const ToolsConverterView());

    await tester.enterText(uxTextField(tester, 'Amount'), '10');
    await selectUxCrypto(tester, 'BTC', 1);
    await selectUxCrypto(tester, 'USD', 2, index: 1);
    await pumpDebounces(tester);

    final result = tester
        .widgetList<WidgetsNumbersFlow>(find.byType(WidgetsNumbersFlow))
        .singleWhere((flow) => flow.suffix == ' USD');
    expect(result.end, '25');
    await tester.tap(find.byTooltip('Copy conversion summary'));
    await settleWidgets(tester);
    expect(copied, contains('Converted 10 BTC to 25 USD'));

    await tester.tap(find.text('Reset'));
    await settleWidgets(tester);
    expect(
      states.values.values.whereType<String>().where(
        (value) => value.isNotEmpty,
      ),
      isEmpty,
    );
    expect(find.byType(WidgetsNumbersFlow), findsNothing);
  });

  testWidgets('converter queues a rate and hides results when it is missing', (
    tester,
  ) async {
    rates.storedRates.clear();
    await pumpTool(tester, const ToolsConverterView());

    await tester.enterText(uxTextField(tester, 'Amount'), '10');
    await selectUxCrypto(tester, 'BTC', 1);
    await selectUxCrypto(tester, 'USD', 2, index: 1);
    await pumpDebounces(tester);

    expect(rates.queueRequests, greaterThan(0));
    expect(find.byType(WidgetsNumbersFlow), findsNothing);
  });

  testWidgets('QR generator only generates for nonblank input', (tester) async {
    await pumpTool(tester, const ToolsQRGeneratorView());

    expect(
      find.text('Enter text above to generate the QRCode'),
      findsOneWidget,
    );
    expect(find.byType(QrImageView), findsNothing);

    await tester.enterText(uxTextField(tester, 'Source Text'), '  \n ');
    await pumpDebounces(tester);
    expect(find.byType(QrImageView), findsNothing);

    await tester.enterText(
      uxTextField(tester, 'Source Text'),
      '  bitcoin:wallet-address  ',
    );
    await pumpDebounces(tester);

    expect(find.text('Generated QRCode'), findsOneWidget);
    expect(find.byType(QrImageView), findsOneWidget);
  });
}
