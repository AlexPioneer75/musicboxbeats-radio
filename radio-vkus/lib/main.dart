import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:media_kit/media_kit.dart';

import 'app_state.dart';
import 'l10n.dart';
import 'services/ads.dart';
import 'ui/home.dart';
import 'ui/theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // Экран показываем сразу, а всё остальное запускаем уже внутри него:
  // так приложение не «висит» на запуске, а при ошибке пишет её на экране.
  runApp(const BootApp());
}

/// Заставка + безопасный запуск.
class BootApp extends StatefulWidget {
  const BootApp({super.key});

  @override
  State<BootApp> createState() => _BootAppState();
}

class _BootAppState extends State<BootApp> {
  AppState? _state;
  String? _error;

  @override
  void initState() {
    super.initState();
    _boot();
  }

  Future<void> _boot() async {
    try {
      MediaKit.ensureInitialized(); // аудиодвижок
      final state = AppState();
      await state.init().timeout(const Duration(seconds: 15));
      if (!mounted) return;
      setState(() => _state = state);
      // Рекламу включаем в фоне — она не должна задерживать запуск.
      unawaited(AdsService.init());
    } catch (e, st) {
      if (!mounted) return;
      setState(() => _error = '$e\n\n$st');
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = _state;
    if (state != null) return RadioVkusApp(state: state);
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      home: Scaffold(
        body: SafeArea(
          child: _error == null
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(24),
                        child: Image.asset('assets/icon.png', width: 120, height: 120),
                      ),
                      const SizedBox(height: 24),
                      const CircularProgressIndicator(),
                    ],
                  ),
                )
              : Padding(
                  padding: const EdgeInsets.all(20),
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Ошибка запуска. Сделайте скриншот и пришлите разработчику:',
                            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                        const SizedBox(height: 12),
                        SelectableText(_error!, style: const TextStyle(fontSize: 12)),
                      ],
                    ),
                  ),
                ),
        ),
      ),
    );
  }
}

class RadioVkusApp extends StatelessWidget {
  const RadioVkusApp({super.key, required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    // Перестраиваемся при смене языка, чтобы иврит включал письмо справа налево.
    return ListenableBuilder(
      listenable: state,
      builder: (context, _) => MaterialApp(
        title: 'Радио Вкус',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(),
        locale: Locale(state.lang),
        supportedLocales: Strings.supported.map(Locale.new).toList(),
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: HomeScreen(state: state),
      ),
    );
  }
}
