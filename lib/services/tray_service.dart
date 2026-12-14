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
        onClicked: (menuItem) {
          _toggleWindowVisibility();
        },
      ),
      MenuSeparator(),
      MenuItemLabel(
        label: 'Exit',
        onClicked: (menuItem) {
          _exitApp();
        },
      ),
    ]);

    await _systemTray.setContextMenu(menu);

    _systemTray.registerSystemTrayEventHandler((eventName) {
      if (eventName == kSystemTrayEventClick) {
        windowManager.show();
        windowManager.focus();
      }
    });
  }

  void _toggleWindowVisibility() async {
    final isVisible = await windowManager.isVisible();
    if (isVisible) {
      windowManager.hide();
    } else {
      windowManager.show();
      windowManager.focus();
    }
  }

  void _exitApp() {
    _systemTray.destroy();
    windowManager.setPreventClose(false);
    windowManager.destroy();
    exit(0);
  }
}