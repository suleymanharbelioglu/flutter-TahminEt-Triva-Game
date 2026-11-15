import 'package:bloc/bloc.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Oyun süresi (sn). Seçilen değer kalıcıdır.
class TimerCubit extends Cubit<int> {
  TimerCubit() : super(defaultSeconds) {
    _restore();
  }

  static const int defaultSeconds = 60;
  static const int _min = 30;
  static const int _max = 120;
  static const int _step = 15;
  static const String _prefsKey = 'game_timer_seconds';

  Future<void> _restore() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getInt(_prefsKey);
      if (saved != null && saved >= _min && saved <= _max && !isClosed) {
        emit(saved);
      }
    } catch (_) {}
  }

  Future<void> _persist(int value) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_prefsKey, value);
    } catch (_) {}
  }

  /// 15 saniye artır. Maksimum 120
  void increase() {
    if (state + _step <= _max) {
      emit(state + _step);
      _persist(state);
    }
  }

  /// 15 saniye azalt. Minimum 30
  void decrease() {
    if (state - _step >= _min) {
      emit(state - _step);
      _persist(state);
    }
  }

  /// Timer sıfırlama veya defaulta döndürme
  void reset() {
    emit(defaultSeconds);
    _persist(defaultSeconds);
  }
}
