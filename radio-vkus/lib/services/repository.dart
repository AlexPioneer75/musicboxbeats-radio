import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../config.dart';
import '../models.dart';

/// Откуда берётся список станций:
/// 1) сразу при запуске — из сохранённой копии или из встроенного файла (быстро);
/// 2) потом в фоне — свежий файл с вашего сайта (если есть).
class StationRepository {
  static const _cacheKey = 'catalog_cache';

  Future<StationCatalog> loadLocal() async {
    final prefs = await SharedPreferences.getInstance();
    final cached = prefs.getString(_cacheKey);
    if (cached != null) {
      try {
        return StationCatalog.fromJsonString(cached);
      } catch (_) {
        // испорченная копия — берём встроенный список
      }
    }
    return StationCatalog.fromJsonString(
        await rootBundle.loadString('assets/stations.json'));
  }

  /// Возвращает null, если сайт недоступен или файл с ошибкой.
  Future<StationCatalog?> fetchRemote() async {
    try {
      final r = await http
          .get(Uri.parse(AppConfig.remoteCatalogUrl))
          .timeout(const Duration(seconds: 8));
      if (r.statusCode != 200) return null;
      final body = utf8.decode(r.bodyBytes);
      final catalog = StationCatalog.fromJsonString(body); // проверка формата
      if (catalog.stations.isEmpty) return null;
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_cacheKey, body);
      return catalog;
    } catch (_) {
      return null;
    }
  }
}
