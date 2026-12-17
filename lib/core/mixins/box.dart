import '../abstracts/models/with_id.dart';
import '../abstracts/repository.dart';

mixin CoreMixinsBox<T extends CoreModelWithId> {
  CoreBaseRepository<T> get repo;

  void load() {}
  void onAction(String op, String? uuid) {}

  T? get(String tid) => repo.get(tid);

  List<T> extract() => repo.extract();

  Future<void> add(T tx) async {
    await repo.add(tx);
    onAction('add', tx.uuid);
    load();
  }

  Future<void> update(T tx) async {
    await repo.update(tx);
    onAction('update', tx.uuid);
    load();
  }

  Future<void> remove(T tx) async {
    await repo.remove(tx);
    onAction('remove', tx.uuid);
    load();
  }

  Future<void> delete(String id) async {
    await repo.delete(id);
    onAction('delete', id);
    load();
  }

  Future<void> flush() async {
    await repo.flush();
    onAction('flush', null);
    load();
  }

  Future<void> clear() async {
    await repo.clear();
    onAction('clear', null);
    load();
  }

  Future<bool> wipe() async {
    try {
      final removed = await repo.clear();
      onAction('wipe', null);
      load();
      return removed != 0;
    } catch (_) {
      return false;
    }
  }

  bool isEmpty() => repo.isEmpty();

  bool isNotEmpty() => !repo.isEmpty();
}
