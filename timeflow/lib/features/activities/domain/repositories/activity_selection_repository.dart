abstract interface class ActivitySelectionRepository {
  Future<String?> loadSelectedActivityId();

  Future<void> saveSelectedActivityId(String activityId);

  Future<void> clearSelectedActivityId();
}
