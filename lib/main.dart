import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'app_state.dart';
import 'data/database.dart';
import 'screens/home_shell.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final db = await AppDatabase.open();
  runApp(PosPengepulApp(state: await AppState.open(db)));
}

class PosPengepulApp extends StatefulWidget {
  /// State yang sudah dimuat dari database. Null = data contoh di memori.
  final AppState? state;

  const PosPengepulApp({super.key, this.state});

  @override
  State<PosPengepulApp> createState() => _PosPengepulAppState();
}

class _PosPengepulAppState extends State<PosPengepulApp> {
  late final _state = widget.state ?? AppState();

  @override
  void dispose() {
    _state.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AppScope(
      state: _state,
      child: Builder(
        builder: (context) => MaterialApp(
          title: 'Pengepul Kaduara Barat',
          debugShowCheckedModeBanner: false,
          // Bahasa Indonesia untuk kalender, tombol bawaan, dll.
          locale: const Locale('id', 'ID'),
          supportedLocales: const [Locale('id', 'ID')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          theme: buildTheme(Brightness.light),
          darkTheme: buildTheme(Brightness.dark),
          themeMode: AppScope.of(context).themeMode,
          home: const HomeShell(),
        ),
      ),
    );
  }
}
