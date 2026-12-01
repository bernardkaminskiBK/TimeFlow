import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/repositories/activity_selection_repository.dart';

class SharedPreferencesActivitySelectionRepository
    implements ActivitySelectionRepository {
  SharedPreferencesActivitySelectionRepository(this._preferences);

  static const _selectedActivityKey = 'selected_activity_id_v1';

  final SharedPreferences _preferences;

  @override
  Future<String?> loadSelectedActivityId() async =>
      _preferences.getString(_selectedActivityKey);

  @override
  Future<void> saveSelectedActivityId(String activityId) async {
    await _preferences.setString(_selectedActivityKey, activityId);
  }

  @override
  Future<void> clearSelectedActivityId() async {
    await _preferences.remove(_selectedActivityKey);
  }
}
