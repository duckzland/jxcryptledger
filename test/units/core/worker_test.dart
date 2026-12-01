import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:jxledger/app/exceptions.dart';
import 'package:jxledger/core/worker/job.dart';
import 'package:jxledger/core/worker/processor.dart';

void main() {
  test('worker processor runs jobs and tracks fetch state', () async {
    final processor = CoreWorkerProcessor(maxWorkers: 2);
    final ids = <int>[];

    await processor.run([
      CoreWorkerJob(
        id: 1,
        payload: const [10, 20],
        isFreePlan: false,
        callback: (id, payload, {fetcher}) async {
          ids.add(id);
        },
      ),
      CoreWorkerJob(
        id: 2,
        payload: const [30],
        isFreePlan: false,
        callback: (id, payload, {fetcher}) async {
          ids.add(id);
        },
      ),
    ]);

    expect(ids, containsAll([1, 2]));
    expect(processor.isFetching, isFalse);
    processor.dispose();
  });

  test('worker processor watchdog detaches hanging execution', () async {
    final processor = CoreWorkerProcessor(
      maxWorkers: 1,
      watchdogTimeout: const Duration(milliseconds: 20),
    );
    final hanging = Completer<void>();

    await processor.run([
      CoreWorkerJob(
        id: 1,
        payload: const [],
        isFreePlan: false,
        callback: (id, payload, {fetcher}) => hanging.future,
      ),
    ]);

    expect(processor.isFetching, isFalse);
    processor.dispose();
  });

  test('worker processor pauses after HTTP 429', () async {
    final processor = CoreWorkerProcessor(maxWorkers: 1);
    var calls = 0;

    await processor.run([
      CoreWorkerJob(
        id: 1,
        payload: const [],
        isFreePlan: false,
        callback: (id, payload, {fetcher}) async {
          calls++;
          throw NetworkingException(
            AppErrorCode.netHttpFailure,
            'Rate limited',
            'Rate limited',
            details: 429,
          );
        },
      ),
    ]);

    expect(calls, 1);
    expect(processor.isPaused, isTrue);
    processor.dispose();
  });
}
