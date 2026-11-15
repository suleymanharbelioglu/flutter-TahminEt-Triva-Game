abstract class RateAppRepository {
  Future<int> getGamesCompleted();
  Future<void> incrementGamesCompleted();
  Future<int> getLastCorrectCount();
  Future<void> setLastCorrectCount(int count);
  Future<bool> hasRated();
  Future<void> markRated();
  Future<DateTime?> getLastPromptAt();
  Future<void> markPromptDismissed(DateTime at);
}
