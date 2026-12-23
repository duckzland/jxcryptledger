import 'package:flutter_test/flutter_test.dart';
import 'package:jxledger/core/locator.dart';
import 'package:jxledger/core/scrollto.dart';
import 'package:jxledger/system/settings/states.dart';

import '../../faker/controllers.dart';

void main() {
  final locator = CoreLocator.getit;

  setUp(() {
    locator.reset();
    locator.registerSingleton<StateController>(StateControllerFaker(initialValues: {'scroll-key': 125.0}));
  });

  tearDown(() => locator.reset());

  test('ScrollTo restores and stores offsets', () {
    final scroll = CoreScrollTo('scroll-key');
    expect(scroll.controller.initialScrollOffset, 125.0);

    scroll.controller.dispose();
  });

  test('ScrollTo can boot without state persistence', () {
    final scroll = CoreScrollTo('unused-key', false);
    expect(scroll.controller.initialScrollOffset, 0.0);

    scroll.dispose();
  });
}
