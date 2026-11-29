/// Настройки, которые вы будете менять чаще всего.
class AppConfig {
  /// Адрес файла со списком станций и рекламой на ВАШЕМ сайте.
  /// Загрузите туда assets/stations.json — и сможете менять станции
  /// и баннеры без обновления приложения.
  /// Если файла нет или нет интернета — используется встроенный список.
  static const remoteCatalogUrl = 'https://musicboxbeats.life/vkus/stations.json';

  /// AdMob: сейчас стоят ТЕСТОВЫЕ номера Google.
  /// После регистрации в AdMob замените на свои (и App ID в tool/patch_android.sh).
  static const admobBannerId = 'ca-app-pub-3940256099942544/6300978111';

  /// После какой по счёту станции в списке показывать рекламный баннер.
  static const adEveryNStations = 6;
}
