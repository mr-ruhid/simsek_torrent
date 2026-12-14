import 'package:flutter/material.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:window_manager/window_manager.dart';

import 'theme/app_theme.dart';
import 'screens/home_screen.dart';
import 'services/tray_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await EasyLocalization.ensureInitialized();
  await Hive.initFlutter();
  await Hive.openBox('torrents_box');
  await Hive.openBox('settings_box');

  await windowManager.ensureInitialized();

  const windowOptions = WindowOptions(
    size: Size(400, 300),
    minimumSize: Size(900, 600),
    center: true,
    backgroundColor: Color(0xFF0F1115),
    skipTaskbar: false,
    titleBarStyle: TitleBarStyle.hidden,
    title: 'Simsek Torrent',
  );

  await windowManager.waitUntilReadyToShow(windowOptions, () async {
    await windowManager.show();
    await windowManager.focus();
    await Future.delayed(const Duration(milliseconds: 100));
    await windowManager.setSize(const Size(1200, 750));
    windowManager.setPreventClose(true);
  });

  runApp(
    EasyLocalization(
      supportedLocales: const [Locale('az'), Locale('en')],
      path: 'assets/translations',
      fallbackLocale: const Locale('az'),
      child: const MyApp(),
    ),
  );
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> with WindowListener {
  @override
  void initState() {
    super.initState();
    windowManager.addListener(this);
    // Tray-i async olaraq, proqram render olunduqdan sonra qururuq
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _initTray();
    });
  }

  Future<void> _initTray() async {
    try {
      await TrayService().init();
    } catch (e) {
      debugPrint('Tray init xətası: $e');
    }
  }

  @override
  void dispose() {
    windowManager.removeListener(this);
    super.dispose();
  }

  @override
  void onWindowClose() async {
    final isPreventClose = await windowManager.isPreventClose();
    if (isPreventClose) {
      await windowManager.hide();
    }
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Simsek Torrent',
      debugShowCheckedModeBanner: false,
      localizationsDelegates: context.localizationDelegates,
      supportedLocales: context.supportedLocales,
      locale: context.locale,
      theme: buildSimsekTheme(),
      home: const HomeScreen(),
    );
  }
}