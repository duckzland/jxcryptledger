import '../../core/abstracts/service.dart';
import 'model.dart';
import 'repository.dart';
import 'keys.dart';

class SettingsService extends CoreBaseService<SettingsModel, SettingsRepository> {
  SettingsService(super.repo);

  Future<void> save(SettingKey key, dynamic value) async {
    await repo.save(key, value);
  }
}
