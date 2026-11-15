/// Reklam yükleme hatası sonrası yeniden deneme aralıkları.
/// 10 → 30 → 60 → 120 → 300 sn; 5. hatadan sonra otomatik deneme durur.
class AdLoadBackoff {
  AdLoadBackoff._();

  static const List<Duration> delays = [
    Duration(seconds: 10),
    Duration(seconds: 30),
    Duration(seconds: 60),
    Duration(seconds: 120),
    Duration(seconds: 300),
  ];

  /// [failures] art arda hata sayısı (1'den başlar). `null` → artık deneme yok.
  static Duration? delayAfter(int failures) {
    if (failures < 1 || failures > delays.length) return null;
    return delays[failures - 1];
  }

  static String errorReason(int code) => 'load_error_$code';
}
