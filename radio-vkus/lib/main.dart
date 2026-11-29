import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:media_kit/media_kit.dart';

import 'app_state.dart';
import 'l10n.dart';
import 'services/ads.dart';
import 'ui/home.dart';
import 'ui/theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  MediaKit.ensureInitialized(); // аудиодвижок
  final state = AppState();
  await state.init();
  await AdsService.init();
  runApp(RadioVkusApp(state: state));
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
