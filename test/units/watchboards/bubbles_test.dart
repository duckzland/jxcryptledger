import 'dart:typed_data';

import 'package:flutter/scheduler.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jxledger/features/watchboard/bubbles/atlas.dart';
import 'package:jxledger/features/watchboard/bubbles/controller.dart';
import 'package:jxledger/features/watchboard/bubbles/model.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('model tracks symbol and rate transitions, formatting, and offset physics', () {
    final model = BubblesModel(index: 0, x: 100, y: 120, radius: 50, phase: 0, speed: 1);

    expect(model.isEmpty, isTrue);
    expect(model.showPercentage, isTrue);
    expect(model.textMaxWidth, 80.0);
    expect(model.horizontalPadding, 10.0);

    model.symbol = 'btc';
    model.rate = '2.5';
    expect(model.symbol, 'BTC');
    expect(model.oldSymbol, 'BTC');
    expect(model.rate, '2.5');
    expect(model.oldRate, '2.5');
    expect(model.formattedRate, '+2.5%');
    expect(model.consumeChanged(), isFalse);

    model.symbol = 'eth';
    model.rate = '4.2';
    model.isPositive = false;
    expect(model.oldSymbol, 'BTC');
    expect(model.oldRate, '2.5');
    expect(model.formattedRate, '4.2%');
    expect(model.consumeChanged(), isTrue);
    expect(model.consumeChanged(), isFalse);

    model.settle();
    expect(model.oldSymbol, 'ETH');
    expect(model.oldRate, '4.2');

    final out = Float64List(2);
    model.writeOffset(1.0, const Offset(105, 120), [1.0], out);
    expect(out[0], isNonZero);
    expect(out[1], isNonZero);

    model.writeOffset(1.0, const Offset(105, 120), [0.0], out);
    expect(out[0], 0.0);
    expect(out[1], 0.0);
  });

  test('atlas bakes text entries into an image and caches matching hashes', () async {
    var updates = 0;
    final atlas = BubblesAtlas(onUpdated: () => updates++);
    const style = TextStyle(fontSize: 14);
    final entries = <BubblesAtlasEntry>[(id: 0, text: 'BTC', style: style, maxWidth: 80)];

    atlas.sync(entries, 1.0, TextScaler.noScaling);
    await Future<void>.delayed(const Duration(milliseconds: 50));

    expect(updates, 1);
    expect(atlas.image, isNotNull);
    expect(atlas.rectFor(0), isNotNull);

    atlas.sync(entries, 1.0, TextScaler.noScaling);
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(updates, 1);

    atlas.sync(const [], 1.0, TextScaler.noScaling);
    expect(atlas.image, isNull);
    expect(atlas.rectFor(0), isNull);

    atlas.dispose();
  });

  test('controller generates slots, ranks inputs, and tracks pointer hover', () {
    final controller = BubblesController(_TestTickerProvider());

    controller.updateLayout(const Size(1200, 800));
    controller.updateInputs([
      (symbol: 'ETH', rate: '1.2', absValue: 1.2, isPositive: true),
      (symbol: 'BTC', rate: '5.4', absValue: 5.4, isPositive: false),
    ]);

    expect(controller.bubbles, hasLength(2));
    expect(controller.bubbles.first.symbol, 'BTC');
    expect(controller.bubbles.first.isPositive, isFalse);
    expect(controller.bubbles.last.symbol, 'ETH');

    final first = controller.bubbles.first;
    controller.updatePointer(Offset(first.x, first.y));
    expect(controller.hoveredNotifier.value, first.index);

    controller.clearPointer();
    expect(controller.hoveredNotifier.value, isNull);

    controller.dispose();
  });
}

class _TestTickerProvider implements TickerProvider {
  @override
  Ticker createTicker(TickerCallback onTick) => Ticker(onTick);
}
