import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart'
    show AdRequest, AdSize, AdWidget, BannerAd, BannerAdListener;
import 'package:url_launcher/url_launcher.dart';

import '../app_state.dart';
import '../config.dart';
import '../models.dart';
import '../services/ads.dart';
import 'theme.dart';

/// Значок станции: картинка-логотип, если указана, иначе синий квадрат с буквами.
class StationLogo extends StatelessWidget {
  const StationLogo({super.key, required this.station, this.size = 44});

  final Station station;
  final double size;

  @override
  Widget build(BuildContext context) {
    final fallback = Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: AppColors.tileFor(station.id),
        borderRadius: BorderRadius.circular(size * 0.24),
      ),
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: FittedBox(
          child: Text(
            station.abbr,
            style: const TextStyle(
                color: Colors.white, fontWeight: FontWeight.w800, fontSize: 15),
          ),
        ),
      ),
    );
    final logo = station.logo;
    if (logo == null || logo.isEmpty) return fallback;
    return ClipRRect(
      borderRadius: BorderRadius.circular(size * 0.24),
      child: Image.network(logo,
          width: size,
          height: size,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => fallback),
    );
  }
}

/// Логотип «Радио Вкус» (assets/icon.png).
class AppLogo extends StatelessWidget {
  const AppLogo({super.key, this.size = 40});

  final double size;

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(size * 0.24),
        child: Image.asset('assets/icon.png', width: size, height: size),
      );
}

/// Переключатель языка RU · EN · עב
class LangSwitch extends StatelessWidget {
  const LangSwitch({super.key, required this.state});

  final AppState state;

  static const _labels = {'ru': 'RU', 'en': 'EN', 'he': 'עב'};

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 44,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border.all(color: AppColors.border),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: _labels.entries.map((e) {
          final selected = state.lang == e.key;
          return Semantics(
            selected: selected,
            button: true,
            child: InkWell(
              borderRadius: BorderRadius.circular(9),
              onTap: () => state.setLang(e.key),
              child: Container(
                width: 38,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: selected ? AppColors.blue : Colors.transparent,
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Text(
                  e.value,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: selected ? Colors.white : AppColors.navy,
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}

/// Синяя карточка нашей станции.
class FeaturedCard extends StatelessWidget {
  const FeaturedCard({super.key, required this.state, this.large = false});

  final AppState state;
  final bool large;

  @override
  Widget build(BuildContext context) {
    final st = state.catalog.featured;
    if (st == null) return const SizedBox.shrink();
    final p = state.player;
    final active = p.isCurrent(st) && (p.playing || p.buffering);
    final logo = large ? 96.0 : 72.0;
    return Container(
      padding: EdgeInsets.all(large ? 22 : 16),
      decoration: BoxDecoration(
        color: AppColors.blue,
        borderRadius: BorderRadius.circular(large ? 20 : 18),
      ),
      child: Row(
        children: [
          AppLogo(size: logo),
          SizedBox(width: large ? 20 : 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(state.s('ourStation'),
                    style: const TextStyle(
                        color: AppColors.onBlueSoft,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.8)),
                const SizedBox(height: 4),
                Text(state.s('appTitle'),
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: large ? 26 : 18,
                        fontWeight: FontWeight.w800)),
                const SizedBox(height: 4),
                Text(state.s('ourStationDesc'),
                    style: const TextStyle(color: Color(0xFFE3ECFF), fontSize: 13)),
              ],
            ),
          ),
          const SizedBox(width: 12),
          large
              ? FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: AppColors.blue,
                    minimumSize: const Size(140, 52),
                  ),
                  onPressed: () => p.tapStation(st),
                  icon: Icon(active ? Icons.stop_rounded : Icons.play_arrow_rounded),
                  label: Text(active ? state.s('stop') : state.s('listen'),
                      style: const TextStyle(fontWeight: FontWeight.w700)),
                )
              : IconButton.filled(
                  style: IconButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: AppColors.blue,
                    fixedSize: const Size(52, 52),
                  ),
                  tooltip: active ? state.s('stop') : state.s('listen'),
                  onPressed: () => p.tapStation(st),
                  icon: Icon(active ? Icons.stop_rounded : Icons.play_arrow_rounded),
                ),
        ],
      ),
    );
  }
}

/// Горизонтальные кнопки категорий (телефон).
class CategoryChips extends StatelessWidget {
  const CategoryChips({super.key, required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    final cats = state.categories;
    return SizedBox(
      height: 40,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: cats.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (_, i) {
          final c = cats[i];
          final selected = state.category == c;
          return ChoiceChip(
            label: Text(state.categoryLabel(c)),
            selected: selected,
            showCheckmark: false,
            onSelected: (_) => state.setCategory(c),
            selectedColor: AppColors.navy,
            backgroundColor: Colors.white,
            side: BorderSide(color: selected ? AppColors.navy : AppColors.border),
            shape: const StadiumBorder(),
            labelStyle: TextStyle(
              color: selected ? Colors.white : AppColors.navy,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            ),
          );
        },
      ),
    );
  }
}

/// Строка станции в списке (телефон).
class StationRow extends StatelessWidget {
  const StationRow({super.key, required this.state, required this.station});

  final AppState state;
  final Station station;

  @override
  Widget build(BuildContext context) {
    final p = state.player;
    final current = p.isCurrent(station);
    final fav = state.isFavorite(station);
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => p.tapStation(station),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
        child: Row(
          children: [
            StationLogo(station: station),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(station.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: current ? AppColors.blue : AppColors.navy)),
                  Text(
                      current
                          ? _status(state)
                          : state.categoryLabel(station.category),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12, color: AppColors.muted)),
                ],
              ),
            ),
            IconButton(
              tooltip: state.s('favorites'),
              onPressed: () => state.toggleFavorite(station),
              icon: Icon(fav ? Icons.favorite : Icons.favorite_border,
                  color: fav ? AppColors.blue : AppColors.muted),
            ),
          ],
        ),
      ),
    );
  }
}

/// Карточка станции в сетке (Windows).
class StationCard extends StatelessWidget {
  const StationCard({super.key, required this.state, required this.station});

  final AppState state;
  final Station station;

  @override
  Widget build(BuildContext context) {
    final p = state.player;
    final current = p.isCurrent(station);
    final fav = state.isFavorite(station);
    return Material(
      color: current ? AppColors.surface2 : AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: current ? AppColors.blue : AppColors.border),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => p.tapStation(station),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              StationLogo(station: station, size: 48),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(station.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 15, fontWeight: FontWeight.w600)),
                    Text(
                        current
                            ? _status(state)
                            : state.categoryLabel(station.category),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 12, color: AppColors.muted)),
                  ],
                ),
              ),
              IconButton(
                tooltip: state.s('favorites'),
                onPressed: () => state.toggleFavorite(station),
                icon: Icon(fav ? Icons.favorite : Icons.favorite_border,
                    color: fav ? AppColors.blue : AppColors.muted),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

String _status(AppState state) {
  final p = state.player;
  if (p.hasError) return state.s('error');
  if (p.buffering) return state.s('loading');
  if (p.playing) return '● ${state.s('onAir')}';
  return state.s('stopped');
}

/// Мини-плеер внизу экрана телефона.
class MiniPlayer extends StatelessWidget {
  const MiniPlayer({super.key, required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    final p = state.player;
    final st = p.current;
    if (st == null) return const SizedBox.shrink();
    final active = p.playing || p.buffering;
    return Container(
      margin: const EdgeInsets.fromLTRB(10, 6, 10, 6),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.surface2,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          st.id == state.catalog.featured?.id
              ? const AppLogo(size: 44)
              : StationLogo(station: st),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(st.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                Text(_status(state),
                    style: const TextStyle(fontSize: 12, color: AppColors.blue)),
              ],
            ),
          ),
          IconButton.filled(
            style: IconButton.styleFrom(
              backgroundColor: AppColors.navy,
              foregroundColor: Colors.white,
              fixedSize: const Size(48, 48),
            ),
            tooltip: active ? state.s('stop') : state.s('listen'),
            onPressed: p.toggle,
            icon: Icon(active ? Icons.stop_rounded : Icons.play_arrow_rounded),
          ),
        ],
      ),
    );
  }
}

/// Нижняя панель плеера для Windows (с громкостью).
class PlayerBar extends StatelessWidget {
  const PlayerBar({super.key, required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    final p = state.player;
    final st = p.current;
    final active = p.playing || p.buffering;
    return Container(
      height: 84,
      padding: const EdgeInsets.symmetric(horizontal: 24),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 300,
            child: st == null
                ? const SizedBox.shrink()
                : Row(
                    children: [
                      st.id == state.catalog.featured?.id
                          ? const AppLogo(size: 52)
                          : StationLogo(station: st, size: 52),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(st.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                    fontWeight: FontWeight.w600, fontSize: 15)),
                            Text(_status(state),
                                style: const TextStyle(
                                    fontSize: 12, color: AppColors.blue)),
                          ],
                        ),
                      ),
                    ],
                  ),
          ),
          const Spacer(),
          IconButton.filled(
            style: IconButton.styleFrom(
              backgroundColor: AppColors.navy,
              foregroundColor: Colors.white,
              fixedSize: const Size(52, 52),
            ),
            tooltip: active ? state.s('stop') : state.s('listen'),
            onPressed: st == null ? null : p.toggle,
            icon: Icon(active ? Icons.stop_rounded : Icons.play_arrow_rounded),
          ),
          const Spacer(),
          SizedBox(
            width: 300,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                const Icon(Icons.volume_up_rounded, color: AppColors.muted),
                SizedBox(
                  width: 160,
                  child: Slider(
                    value: p.volume,
                    min: 0,
                    max: 100,
                    onChanged: p.setVolume,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Место под рекламу: AdMob на Android, свой баннер на Windows
/// (и на Android, пока AdMob-объявление не загрузилось).
class AdSlot extends StatelessWidget {
  const AdSlot({super.key, required this.state, this.index = 0});

  final AppState state;
  final int index; // какой из своих баннеров показать

  @override
  Widget build(BuildContext context) {
    final ads = state.catalog.houseAds;
    final house = ads.isEmpty
        ? const SizedBox.shrink()
        : HouseAdBanner(state: state, ad: ads[index % ads.length]);
    if (AdsService.admobEnabled) return AdmobBanner(fallback: house);
    return house;
  }
}

class HouseAdBanner extends StatelessWidget {
  const HouseAdBanner({super.key, required this.state, required this.ad});

  final AppState state;
  final HouseAd ad;

  @override
  Widget build(BuildContext context) {
    final link = ad.link;
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: link == null
          ? null
          : () => launchUrl(Uri.parse(link), mode: LaunchMode.externalApplication),
      child: Container(
        height: 60,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: const Color(0xFFF7F9FD),
          border: Border.all(color: const Color(0xFF9DB2DE)),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
              decoration: BoxDecoration(
                border: Border.all(color: const Color(0xFF9DB2DE)),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(state.s('ad'),
                  style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: AppColors.muted)),
            ),
            const SizedBox(width: 10),
            if (ad.image != null) ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: Image.network(ad.image!,
                    height: 44, errorBuilder: (_, __, ___) => const SizedBox.shrink()),
              ),
              const SizedBox(width: 10),
            ],
            Expanded(
              child: Text(ad.textFor(state.lang),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 13, color: AppColors.navy)),
            ),
          ],
        ),
      ),
    );
  }
}

/// Баннер Google AdMob 320×50.
class AdmobBanner extends StatefulWidget {
  const AdmobBanner({super.key, required this.fallback});

  final Widget fallback;

  @override
  State<AdmobBanner> createState() => _AdmobBannerState();
}

class _AdmobBannerState extends State<AdmobBanner> {
  BannerAd? _ad;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _ad = BannerAd(
      adUnitId: AppConfig.admobBannerId,
      size: AdSize.banner,
      request: const AdRequest(),
      listener: BannerAdListener(
        onAdLoaded: (_) {
          if (mounted) setState(() => _loaded = true);
        },
        onAdFailedToLoad: (ad, _) {
          ad.dispose();
          _ad = null;
        },
      ),
    )..load();
  }

  @override
  void dispose() {
    _ad?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ad = _ad;
    if (!_loaded || ad == null) return widget.fallback;
    return Center(
      child: SizedBox(
        width: ad.size.width.toDouble(),
        height: ad.size.height.toDouble(),
        child: AdWidget(ad: ad),
      ),
    );
  }
}
