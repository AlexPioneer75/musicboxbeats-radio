import 'package:flutter/material.dart';

import '../app_state.dart';
import '../config.dart';
import 'theme.dart';
import 'widgets.dart';

/// Главный экран. Узкое окно (телефон) — список,
/// широкое (Windows) — боковое меню + сетка станций.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([state, state.player]),
      builder: (context, _) {
        final wide = MediaQuery.sizeOf(context).width >= 900;
        return Scaffold(
          body: Column(
            children: [
              const _FlagStripe(),
              Expanded(
                child: SafeArea(
                  top: true,
                  bottom: false,
                  child: wide ? _DesktopLayout(state: state) : _PhoneLayout(state: state),
                ),
              ),
              const _FlagStripe(),
            ],
          ),
        );
      },
    );
  }
}

/// Синяя полоса, как на флаге.
class _FlagStripe extends StatelessWidget {
  const _FlagStripe();

  @override
  Widget build(BuildContext context) =>
      Container(height: 8, color: AppColors.blue);
}

// ─────────────────────────── Телефон ───────────────────────────

class _PhoneLayout extends StatefulWidget {
  const _PhoneLayout({required this.state});

  final AppState state;

  @override
  State<_PhoneLayout> createState() => _PhoneLayoutState();
}

class _PhoneLayoutState extends State<_PhoneLayout> {
  final _search = TextEditingController();
  bool _searching = false;

  AppState get state => widget.state;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _closeSearch() {
    _search.clear();
    state.setQuery('');
    setState(() => _searching = false);
  }

  @override
  Widget build(BuildContext context) {
    final stations = state.visibleStations;
    final showTop = !state.favoritesOnly && state.query.isEmpty;

    // Список станций с рекламой через каждые N штук.
    final rows = <Widget>[];
    for (var i = 0; i < stations.length; i++) {
      rows.add(StationRow(state: state, station: stations[i]));
      if ((i + 1) % AppConfig.adEveryNStations == 0 && i != stations.length - 1) {
        rows.add(Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: AdSlot(state: state, index: i ~/ AppConfig.adEveryNStations),
        ));
      }
    }

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Row(
            children: [
              const AppLogo(size: 40),
              const SizedBox(width: 10),
              Expanded(
                child: _searching
                    ? TextField(
                        controller: _search,
                        autofocus: true,
                        onChanged: state.setQuery,
                        decoration: InputDecoration(
                          hintText: state.s('search'),
                          isDense: true,
                          border: InputBorder.none,
                        ),
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: AlignmentDirectional.centerStart,
                            child: Text(state.s('appTitle'),
                                maxLines: 1,
                                style: const TextStyle(
                                    fontSize: 20, fontWeight: FontWeight.w800)),
                          ),
                          Text(state.s('subtitle'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  fontSize: 11, color: AppColors.muted)),
                        ],
                      ),
              ),
              IconButton(
                tooltip: state.s('search'),
                onPressed: _searching
                    ? _closeSearch
                    : () => setState(() => _searching = true),
                icon: Icon(_searching ? Icons.close : Icons.search),
              ),
              LangSwitch(state: state),
            ],
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
            children: [
              if (showTop) ...[
                FeaturedCard(state: state),
                const SizedBox(height: 12),
                CategoryChips(state: state),
                const SizedBox(height: 8),
              ],
              if (state.favoritesOnly)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(state.s('favorites'),
                      style: const TextStyle(
                          fontSize: 18, fontWeight: FontWeight.w700)),
                ),
              if (stations.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(32),
                  child: Text(
                    state.favoritesOnly
                        ? state.s('noFavorites')
                        : state.s('nothingFound'),
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: AppColors.muted),
                  ),
                ),
              ...rows,
            ],
          ),
        ),
        MiniPlayer(state: state),
        NavigationBar(
          height: 64,
          backgroundColor: Colors.white,
          indicatorColor: AppColors.surface2,
          selectedIndex: state.favoritesOnly ? 1 : 0,
          onDestinationSelected: (i) => state.setFavoritesOnly(i == 1),
          destinations: [
            NavigationDestination(
                icon: const Icon(Icons.home_outlined),
                selectedIcon: const Icon(Icons.home, color: AppColors.blue),
                label: state.s('home')),
            NavigationDestination(
                icon: const Icon(Icons.favorite_border),
                selectedIcon: const Icon(Icons.favorite, color: AppColors.blue),
                label: state.s('favorites')),
          ],
        ),
      ],
    );
  }
}

// ─────────────────────────── Windows ───────────────────────────

class _DesktopLayout extends StatelessWidget {
  const _DesktopLayout({required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    final stations = state.visibleStations;
    final showFeatured = !state.favoritesOnly && state.query.isEmpty;
    final title = state.favoritesOnly
        ? state.s('favorites')
        : state.categoryLabel(state.category);

    return Column(
      children: [
        Expanded(
          child: Row(
            children: [
              _Sidebar(state: state),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(32, 24, 32, 24),
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            onChanged: state.setQuery,
                            decoration: InputDecoration(
                              hintText: state.s('search'),
                              prefixIcon: const Icon(Icons.search),
                              filled: true,
                              fillColor: AppColors.surface,
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: const BorderSide(color: AppColors.border),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: const BorderSide(color: AppColors.border),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 16),
                        SizedBox(width: 468, child: AdSlot(state: state)),
                      ],
                    ),
                    const SizedBox(height: 22),
                    if (showFeatured) ...[
                      FeaturedCard(state: state, large: true),
                      const SizedBox(height: 22),
                    ],
                    Text(title,
                        style: const TextStyle(
                            fontSize: 18, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 12),
                    if (stations.isEmpty)
                      Padding(
                        padding: const EdgeInsets.all(32),
                        child: Text(
                          state.favoritesOnly
                              ? state.s('noFavorites')
                              : state.s('nothingFound'),
                          style: const TextStyle(color: AppColors.muted),
                        ),
                      ),
                    GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: stations.length,
                      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                        maxCrossAxisExtent: 320,
                        mainAxisExtent: 76,
                        crossAxisSpacing: 14,
                        mainAxisSpacing: 14,
                      ),
                      itemBuilder: (_, i) =>
                          StationCard(state: state, station: stations[i]),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        PlayerBar(state: state),
      ],
    );
  }
}

class _Sidebar extends StatelessWidget {
  const _Sidebar({required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    Widget item(String label, bool selected, VoidCallback onTap, {IconData? icon}) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Material(
          color: selected ? AppColors.surface2 : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
          child: InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: onTap,
            child: Container(
              height: 42,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                children: [
                  if (icon != null) ...[
                    Icon(icon, size: 20, color: selected ? AppColors.blue : AppColors.muted),
                    const SizedBox(width: 10),
                  ],
                  Expanded(
                    child: Text(label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: 14,
                            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                            color: selected ? AppColors.blue : AppColors.navy)),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    final cats = state.categories.where((c) => c != 'all').toList();
    return Container(
      width: 250,
      decoration: const BoxDecoration(
        color: Color(0xFFF5F8FE),
        border: BorderDirectional(end: BorderSide(color: AppColors.border)),
      ),
      padding: const EdgeInsets.fromLTRB(14, 22, 14, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 0, 8, 18),
            child: Row(
              children: [
                const AppLogo(size: 44),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(state.s('appTitle'),
                      style: const TextStyle(
                          fontSize: 20, fontWeight: FontWeight.w800)),
                ),
              ],
            ),
          ),
          item(state.categoryLabel('all'),
              !state.favoritesOnly && state.category == 'all',
              () => state.setCategory('all'),
              icon: Icons.radio),
          item(state.s('favorites'), state.favoritesOnly,
              () => state.setFavoritesOnly(true),
              icon: Icons.favorite_border),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 16, 12, 6),
            child: Text(state.s('categories').toUpperCase(),
                style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.8,
                    color: AppColors.muted)),
          ),
          Expanded(
            child: ListView(
              children: cats
                  .map((c) => item(state.categoryLabel(c),
                      !state.favoritesOnly && state.category == c,
                      () => state.setCategory(c)))
                  .toList(),
            ),
          ),
          const SizedBox(height: 12),
          Center(child: LangSwitch(state: state)),
        ],
      ),
    );
  }
}
