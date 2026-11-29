import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'l10n.dart';
import 'models.dart';
import 'services/player.dart';
import 'services/repository.dart';

/// Состояние приложения: язык, избранное, фильтры, каталог, плеер.
class AppState extends ChangeNotifier {
  final StationRepository _repo = StationRepository();
  final PlayerService player = PlayerService();
  late SharedPreferences _prefs;

  String lang = 'ru';
  Set<String> favorites = {};
  StationCatalog catalog = const StationCatalog();
  String category = 'all';
  String query = '';
  bool favoritesOnly = false;

  Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
    final savedLang = _prefs.getString('lang');
    if (savedLang != null && Strings.supported.contains(savedLang)) {
      lang = savedLang;
    }
    favorites = (_prefs.getStringList('favorites') ?? []).toSet();
    catalog = await _repo.loadLocal();
    // Свежий список с сайта подтягиваем в фоне, не задерживая запуск.
    _repo.fetchRemote().then((fresh) {
      if (fresh != null) {
        catalog = fresh;
        notifyListeners();
      }
    });
  }

  /// Текст интерфейса на выбранном языке.
  String s(String key) => Strings.get(lang, key);
  String categoryLabel(String key) => s('cat_$key');

  void setLang(String value) {
    lang = value;
    _prefs.setString('lang', value);
    notifyListeners();
  }

  bool isFavorite(Station st) => favorites.contains(st.id);

  void toggleFavorite(Station st) {
    if (!favorites.remove(st.id)) favorites.add(st.id);
    _prefs.setStringList('favorites', favorites.toList());
    notifyListeners();
  }

  void setCategory(String value) {
    category = value;
    favoritesOnly = false;
    notifyListeners();
  }

  void setFavoritesOnly(bool value) {
    favoritesOnly = value;
    notifyListeners();
  }

  void setQuery(String value) {
    query = value.trim().toLowerCase();
    notifyListeners();
  }

  /// Категории, в которых есть станции, в порядке из файла.
  List<String> get categories {
    final used = catalog.stations.map((e) => e.category).toSet();
    final ordered =
        catalog.categoryOrder.where((c) => c != 'own' && used.contains(c));
    final rest = used.where((c) => !catalog.categoryOrder.contains(c));
    return ['all', ...ordered, ...rest];
  }

  /// Станции с учётом вкладки, категории и поиска.
  List<Station> get visibleStations {
    Iterable<Station> list = catalog.stations;
    if (favoritesOnly) {
      list = list.where(isFavorite);
    } else if (category != 'all') {
      list = list.where((e) => e.category == category);
    }
    if (query.isNotEmpty) {
      list = list.where((e) => e.name.toLowerCase().contains(query));
    }
    return list.toList();
  }

  @override
  void dispose() {
    player.dispose();
    super.dispose();
  }
}
