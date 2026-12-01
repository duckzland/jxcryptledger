import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:jxledger/core/scrollto.dart';
import 'package:jxledger/system/settings/states.dart';

import '../../faker/controllers.dart';

void main() {
  final locator = GetIt.instance;

  setUp(() async {
    await locator.reset();
    locator.registerSingleton<StateController>(
      StateControllerFaker(initialValues: {'scroll-key': 125.0}),
    );
  });

  tearDown(() async => locator.reset());

  test('ScrollTo restores and stores offsets', () {
    final scroll = ScrollTo('scroll-key');
    expect(scroll.controller.initialScrollOffset, 125.0);

    scroll.controller.dispose();
  });

  test('ScrollTo can boot without state persistence', () {
    final scroll = ScrollTo('unused-key', false);
    expect(scroll.controller.initialScrollOffset, 0.0);

    scroll.dispose();
  });
}
