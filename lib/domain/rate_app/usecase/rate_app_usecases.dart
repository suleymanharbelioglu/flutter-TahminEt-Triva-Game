import 'package:ben_kimim/core/usecase/usecase.dart';
import 'package:ben_kimim/domain/rate_app/rate_prompt_policy.dart';
import 'package:ben_kimim/domain/rate_app/repository/rate_app_repository.dart';
import 'package:ben_kimim/service_locator.dart';

class RecordGameCompletedUseCase implements UseCase<void, int> {
  /// [params] = son turdaki doğru sayısı
  @override
  Future<void> call({int? params}) async {
    final repo = sl<RateAppRepository>();
    await repo.setLastCorrectCount(params ?? 0);
    await repo.incrementGamesCompleted();
  }
}

class ShouldShowRatePromptUseCase implements UseCase<bool, bool> {
  /// [params] = force
  @override
  Future<bool> call({bool? params}) async {
    final force = params ?? false;
    final repo = sl<RateAppRepository>();
    final didRate = await repo.hasRated();
    final games = await repo.getGamesCompleted();
    final lastPrompt = await repo.getLastPromptAt();
    final lastCorrect = await repo.getLastCorrectCount();
    return RatePromptPolicy.shouldShow(
      didRate: didRate,
      gamesCompleted: games,
      lastRoundCorrect: lastCorrect,
      lastPromptAt: lastPrompt,
      now: DateTime.now(),
      force: force,
    );
  }
}

class MarkRatePromptDismissedUseCase implements UseCase<void, void> {
  @override
  Future<void> call({void params}) {
    return sl<RateAppRepository>().markPromptDismissed(DateTime.now());
  }
}

class MarkAppRatedUseCase implements UseCase<void, void> {
  @override
  Future<void> call({void params}) {
    return sl<RateAppRepository>().markRated();
  }
}
