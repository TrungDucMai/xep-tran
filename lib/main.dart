import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'config.dart';
import 'store.dart';
import 'ui/home_page.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (supabaseUrl.isNotEmpty && supabaseAnonKey.isNotEmpty) {
    await Supabase.initialize(url: supabaseUrl, anonKey: supabaseAnonKey);
  }
  final ctrl = AppController();
  await ctrl.init();
  runApp(XepTranApp(ctrl: ctrl));
}

class XepTranApp extends StatelessWidget {
  const XepTranApp({super.key, required this.ctrl});
  final AppController ctrl;

  ThemeData _theme(Color seed, Brightness b) {
    final scheme = ColorScheme.fromSeed(seedColor: seed, brightness: b);
    return ThemeData(
      colorScheme: scheme,
      useMaterial3: true,
      cardTheme: const CardThemeData(margin: EdgeInsets.zero),
      inputDecorationTheme: const InputDecorationTheme(border: OutlineInputBorder()),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: ctrl,
      builder: (context, _) {
        final seed = Color(ctrl.s.sportInfo.court);
        return MaterialApp(
          title: 'Xếp Trận',
          debugShowCheckedModeBanner: false,
          theme: _theme(seed, Brightness.light),
          darkTheme: _theme(seed, Brightness.dark),
          home: HomePage(ctrl: ctrl),
        );
      },
    );
  }
}
