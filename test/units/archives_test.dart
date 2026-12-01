import 'package:flutter_test/flutter_test.dart';
import 'package:jxledger/app/exceptions.dart';
import 'package:jxledger/features/archives/adapter.dart';
import 'package:jxledger/features/archives/model.dart';
import 'package:jxledger/features/archives/repository.dart';
import 'package:jxledger/ipc/protocol/reader.dart';
import 'package:jxledger/ipc/protocol/writer.dart';

import '../faker/runtime.dart';

ArchivesModel _archive({
  String aid = 'archive-1',
  int type = 0,
  String data = '[]',
  int? timestamp,
  Map<String, dynamic> meta = const {},
}) {
  return ArchivesModel(
    aid: aid,
    type: type,
    data: data,
    timestamp:
        timestamp ?? DateTime.now().toUtc().microsecondsSinceEpoch - 1000,
    meta: meta,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('ArchivesModel', () {
    test('validates identity, data, type, and timestamp', () {
      expect(
        () => _archive(aid: ''),
        throwsA(
          isA<ValidationException>().having(
            (error) => error.code,
            'code',
            AppErrorCode.archiveAidEmpty,
          ),
        ),
      );
      expect(
        () => _archive(data: ''),
        throwsA(
          isA<ValidationException>().having(
            (error) => error.code,
            'code',
            AppErrorCode.archiveDataEmpty,
          ),
        ),
      );
      expect(
        () => _archive(type: ArchivesDataType.values.length),
        throwsA(
          isA<ValidationException>().having(
            (error) => error.code,
            'code',
            AppErrorCode.archiveInvalidType,
          ),
        ),
      );
      expect(
        () => _archive(timestamp: 0),
        throwsA(
          isA<ValidationException>().having(
            (error) => error.code,
            'code',
            AppErrorCode.archiveInvalidTimestamp,
          ),
        ),
      );
      expect(
        () => _archive(
          timestamp: DateTime.now()
              .toUtc()
              .add(const Duration(minutes: 1))
              .microsecondsSinceEpoch,
        ),
        throwsA(
          isA<ValidationException>().having(
            (error) => error.code,
            'code',
            AppErrorCode.archiveTimestampInFuture,
          ),
        ),
      );
    });

    test('round-trips each archive type and its metadata through JSON', () {
      final expectedLabels = [
        'Transactions',
        'Watchboards',
        'Watchers',
        'Settings',
      ];

      for (final type in ArchivesDataType.values) {
        final archive = _archive(
          aid: 'archive-${type.index}',
          type: type.index,
          meta: {'notes': 'fixture ${type.name}'},
        );
        final decoded = ArchivesModel.fromJson(archive.toJson());

        expect(decoded.typeEnum, type);
        expect(decoded.typeText, expectedLabels[type.index]);
        expect(decoded.data, archive.data);
        expect(decoded.meta, archive.meta);
        expect(decoded.timestampAsFormattedDate, isNotEmpty);
      }

      final copied = _archive(
        meta: {'notes': 'original'},
      ).copyWith(meta: {'notes': 'copied'});
      expect(copied.meta, {'notes': 'copied'});
    });
  });

  test('ArchivesAdapter round-trips archive fields', () {
    final adapter = ArchivesAdapter();
    final writer = IpcWriter();
    final original = _archive(
      type: ArchivesDataType.watchers.index,
      data: '[{"wid":"watcher-1"}]',
      meta: {'notes': 'before release'},
    );

    adapter.write(writer, original);

    final decoded = adapter.read(IpcReader(writer.toBytes()));
    expect(decoded.aid, original.aid);
    expect(decoded.type, original.type);
    expect(decoded.data, original.data);
    expect(decoded.timestamp, original.timestamp);
    expect(decoded.meta, original.meta);
  });

  group('ArchivesRepository', () {
    late TestRuntime runtime;
    late ArchivesRepository repository;

    setUp(() async {
      runtime = await bootTestRuntime();
      repository = ArchivesRepository()
        ..box = runtime.box<ArchivesModel>('archives_test');
    });

    tearDown(() async {
      await runtime.dispose();
    });

    test('exports and imports archived records as JSON', () async {
      final archive = _archive(meta: {'notes': 'export fixture'});
      await repository.add(archive);

      final exported = await repository.export();
      await repository.delete(archive.aid);
      await repository.import(exported);

      expect(repository.count(), 1);
      expect(repository.get(archive.aid)?.toJson(), archive.toJson());
    });
  });
}
