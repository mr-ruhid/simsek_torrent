import 'dart:io';
import 'package:system_tray/system_tray.dart';
import 'package:window_manager/window_manager.dart';
import 'package:flutter/foundation.dart';

class TrayService {
  static final TrayService _instance = TrayService._internal();
  factory TrayService() => _instance;
  TrayService._internal();

  late final SystemTray _systemTray;

  Future<void> init() async {
    _systemTray = SystemTray();

    // İkonun mövcud olub-olmadığını yoxla
    final iconPath = 'assets/logo/app_logo.png';
    final iconFile = File(iconPath);
    final actualIconPath = iconFile.existsSync() ? iconPath : '';

    try {
      await _systemTray.initSystemTray(
        title: 'Simsek Torrent',
        iconPath: actualIconPath,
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
    } catch (e) {
      debugPrint('SystemTray xətası (proqram yenə də işləyəcək): $e');
    }
  }

  void _toggleWindowVisibility() async {
    final isVisible = await windowManager.isVisible();
    if (isVisible) {
      await windowManager.hide();
    } else {
      await windowManager.show();
      await windowManager.focus();
    }
  }

  void _exitApp() {
    try {
      _systemTray.destroy();
    } catch (_) {}
    windowManager.setPreventClose(false);
    windowManager.destroy();
    exit(0);
  }
}