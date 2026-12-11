// ignore_for_file: avoid_print

typedef PerformanceResult = ({String name, int elapsedMicroseconds, int warmups, int repetitions, String? details});

const _maxReportWidth = 120;
const _operationColumnWidth = 28;
const _totalColumnWidth = 12;
const _usPerOperationColumnWidth = 12;
const _operationsPerSecondColumnWidth = 12;
const _detailsColumnWidth =
    _maxReportWidth - _operationColumnWidth - _totalColumnWidth - _usPerOperationColumnWidth - _operationsPerSecondColumnWidth - 2;

String _fitColumn(String value, int width, {bool alignRight = false}) {
  final bounded = _clampColumn(value, width);
  return alignRight ? bounded.padLeft(width) : bounded.padRight(width);
}

String _clampColumn(String value, int width) {
  return value.length <= width ? value : '${value.substring(0, width - 3)}...';
}

PerformanceResult measure(String name, Object? Function() operation, {int warmups = 200, int repetitions = 1000}) {
  for (var i = 0; i < warmups; i++) {
    operation();
  }

  final stopwatch = Stopwatch()..start();
  for (var iteration = 0; iteration < repetitions; iteration++) {
    operation();
  }
  stopwatch.stop();
  return (name: name, elapsedMicroseconds: stopwatch.elapsedMicroseconds, warmups: warmups, repetitions: repetitions, details: null);
}

Future<PerformanceResult> measureAsync(
  String name,
  Future<Object?> Function() operation, {
  int warmups = 200,
  int repetitions = 1000,
}) async {
  for (var i = 0; i < warmups; i++) {
    await operation();
  }

  final stopwatch = Stopwatch()..start();
  for (var iteration = 0; iteration < repetitions; iteration++) {
    await operation();
  }
  stopwatch.stop();
  return (name: name, elapsedMicroseconds: stopwatch.elapsedMicroseconds, warmups: warmups, repetitions: repetitions, details: null);
}

PerformanceResult performanceResult(String name, Duration elapsed, {int warmups = 0, int repetitions = 1, String? details}) {
  return (name: name, elapsedMicroseconds: elapsed.inMicroseconds, warmups: warmups, repetitions: repetitions, details: details);
}

void reportPerformance(String title, Iterable<PerformanceResult> results) {
  final measurements = results.toList();
  final runConfigurations = measurements.map((result) => 'warmups=${result.warmups}, iterations=${result.repetitions}').toSet().join('; ');

  print(_fitColumn('\n$title - ${runConfigurations.isEmpty ? '' : runConfigurations}', _maxReportWidth));

  print(
    '${_fitColumn('Operation', _operationColumnWidth)}'
    '${_fitColumn('Total ms', _totalColumnWidth, alignRight: true)}'
    '${_fitColumn('us/op', _usPerOperationColumnWidth, alignRight: true)}'
    '${_fitColumn('ops/s', _operationsPerSecondColumnWidth, alignRight: true)}'
    '  Details',
  );

  for (final result in measurements) {
    final totalMilliseconds = result.elapsedMicroseconds / 1000;
    final averageMicroseconds = result.repetitions == 0 ? 0 : result.elapsedMicroseconds / result.repetitions;
    final operationsPerSecond = result.elapsedMicroseconds == 0 ? 0 : result.repetitions * 1000000 / result.elapsedMicroseconds;
    print(
      '${_fitColumn(result.name, _operationColumnWidth)}'
      '${_fitColumn(totalMilliseconds.toStringAsFixed(2), _totalColumnWidth, alignRight: true)}'
      '${_fitColumn(averageMicroseconds.toStringAsFixed(2), _usPerOperationColumnWidth, alignRight: true)}'
      '${_fitColumn(operationsPerSecond.toStringAsFixed(1), _operationsPerSecondColumnWidth, alignRight: true)}'
      '  ${_clampColumn(result.details ?? '', _detailsColumnWidth)}',
    );
  }
}
