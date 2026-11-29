import 'dart:convert';
import 'dart:math';

/// Одна радиостанция.
class Station {
  final String id;
  final String name;
  final String category;
  final String stream;
  final String? backup; // запасная ссылка, если основная не играет
  final String? note;
  final String? logo; // ссылка на картинку-логотип (необязательно)

  const Station({
    required this.id,
    required this.name,
    required this.category,
    required this.stream,
    this.backup,
    this.note,
    this.logo,
  });

  factory Station.fromJson(Map<String, dynamic> j) => Station(
        id: j['id'] as String,
        name: j['name'] as String,
        category: (j['category'] as String?) ?? 'other',
        stream: j['stream'] as String,
        backup: j['backup'] as String?,
        note: j['note'] as String?,
        logo: j['logo'] as String?,
      );

  /// Короткая надпись для значка станции: «103», «КР», «GLZ»…
  String get abbr {
    final digits = RegExp(r'\d+(\.\d+)?').firstMatch(name)?.group(0);
    final words = name
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty && !RegExp(r'^[\d·(]').hasMatch(w))
        .toList();
    if (digits != null && words.length <= 1) return digits;
    if (words.isEmpty) return digits ?? '?';
    if (words.length == 1) {
      return words.first.substring(0, min(3, words.first.length)).toUpperCase();
    }
    return (words[0][0] + words[1][0]).toUpperCase();
  }
}

/// Свой рекламный баннер (для Windows и как запасной на Android).
class HouseAd {
  final Map<String, String> text; // {'ru': ..., 'en': ..., 'he': ...}
  final String? link;
  final String? image;

  const HouseAd({required this.text, this.link, this.image});

  factory HouseAd.fromJson(Map<String, dynamic> j) => HouseAd(
        text: (j['text'] as Map<String, dynamic>? ?? {})
            .map((k, v) => MapEntry(k, v.toString())),
        link: j['link'] as String?,
        image: j['image'] as String?,
      );

  String textFor(String lang) => text[lang] ?? text['ru'] ?? '';
}

/// Весь каталог: наша станция, список станций, порядок категорий, реклама.
class StationCatalog {
  final Station? featured;
  final List<Station> stations;
  final List<String> categoryOrder;
  final List<HouseAd> houseAds;

  const StationCatalog({
    this.featured,
    this.stations = const [],
    this.categoryOrder = const [],
    this.houseAds = const [],
  });

  factory StationCatalog.fromJsonString(String source) {
    final j = jsonDecode(source) as Map<String, dynamic>;
    final cats = (j['categories'] as Map<String, dynamic>? ?? {}).keys.toList();
    return StationCatalog(
      featured: j['featured'] == null
          ? null
          : Station.fromJson(j['featured'] as Map<String, dynamic>),
      stations: (j['stations'] as List<dynamic>? ?? [])
          .map((e) => Station.fromJson(e as Map<String, dynamic>))
          .toList(),
      categoryOrder: cats,
      houseAds: (j['house_ads'] as List<dynamic>? ?? [])
          .map((e) => HouseAd.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}
