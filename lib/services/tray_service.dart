import 'dart:io';
import 'package:system_tray/system_tray.dart';
import 'package:window_manager/window_manager.dart';

class TrayService {
  static final TrayService _instance = TrayService._internal();
  factory TrayService() => _instance;
  TrayService._internal();

  late final AppWindow _appWindow;
  late final SystemTray _systemTray;

  Future<void> init() async {
    _appWindow = AppWindow();
    _systemTray = SystemTray();

    final iconPath = 'assets/logo/app_logo.png';

    await _systemTray.initSystemTray(
      title: 'Simsek Torrent',
      iconPath: iconPath,
      toolTip: 'Simsek Torrent - Fast & Lightweight',
    );

    final Menu menu = Menu();
    await menu.buildFrom([
      MenuItemLabel(
        label: 'Show / Hide',
        onClicked: (menuItem) async {
          final isVisible = await windowManager.isVisible();
          if (isVisible) {
            await windowManager.hide();
          } else {
            await windowManager.show();
            await windowManager.focus();
          }
        },
      ),
      MenuSeparator(),
      MenuItemLabel(
        label: 'Exit',
        onClicked: (menuItem) async {
          await _systemTray.destroy();
          windowManager.setPreventClose(false);
          windowManager.destroy();
          exit(0);
        },
      ),
    ]);

    await _systemTray.setContextMenu(menu);

    // Tray icon-a kliklədikdə pəncərəni göstər
    await _systemTray.registerSystemTrayEventHandler((eventName) {
      if (eventName == kSystemTrayEventClick) {
        windowManager.show();
        windowManager.focus();
      }
    });
  }
}