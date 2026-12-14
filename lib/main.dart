import 'package:flutter/material.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:window_manager/window_manager.dart';
import 'package:desktop_drop/desktop_drop.dart';
import 'package:flutter/services.dart';

import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await EasyLocalization.ensureInitialized();
  await Hive.initFlutter();
  await Hive.openBox('torrents_box');
  await Hive.openBox('settings_box');

  await windowManager.ensureInitialized();
  const windowOptions = WindowOptions(
    size: Size(1200, 750),
    minimumSize: Size(900, 600),
    center: true,
    backgroundColor: Colors.transparent,
    skipTaskbar: false,
    titleBarStyle: TitleBarStyle.normal,
  );
  await windowManager.waitUntilReadyToShow(windowOptions, () async {
    await windowManager.show();
    await windowManager.focus();
  });

  runApp(
    EasyLocalization(
      supportedLocales: const [Locale('az')],
      path: 'assets/translations',
      fallbackLocale: const Locale('az'),
      child: const MyApp(),
    ),
  );
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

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

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _selectedIndex = 0;
  bool _isDragging = false;

  final List<_NavDestination> _destinations = const [
    _NavDestination(Icons.download_outlined, 'downloads'),
    _NavDestination(Icons.settings_outlined, 'settings'),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.bolt, color: Theme.of(context).colorScheme.primary),
            const SizedBox(width: 10),
            Text('app_name'.tr()),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.add_link),
            tooltip: 'add_torrent'.tr(),
            onPressed: () => _openMagnetDialog(context),
          ),
          IconButton(
            icon: const Icon(Icons.folder_open),
            tooltip: 'torrent_file'.tr(),
            onPressed: _pickTorrentFile,
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: DropTarget(
        onDragEntered: (_) => setState(() => _isDragging = true),
        onDragExited: (_) => setState(() => _isDragging = false),
        onDragDone: (details) {
          setState(() => _isDragging = false);
          _handleDroppedFile(details.files.first);
        },
        child: Row(
          children: [
            NavigationRail(
              selectedIndex: _selectedIndex,
              onDestinationSelected: (i) => setState(() => _selectedIndex = i),
              labelType: NavigationRailLabelType.none,
              destinations: _destinations
                  .map((d) => NavigationRailDestination(
                icon: Tooltip(
                  message: d.label.tr(),
                  child: Icon(d.icon),
                ),
                label: Text(d.label.tr()),
              ))
                  .toList(),
            ),
            const VerticalDivider(thickness: 1, width: 1),
            Expanded(
              child: Stack(
                children: [
                  _selectedIndex == 0
                      ? const EmptyDownloadsView()
                      : _buildSettingsView(),
                  if (_isDragging) _buildDragOverlay(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSettingsView() {
    return Center(
      child: Text('settings'.tr(),
          style: Theme.of(context).textTheme.titleLarge),
    );
  }

  Widget _buildDragOverlay() {
    return Positioned.fill(
      child: Container(
        color: AppColors.accentGold.withValues(alpha: 0.08),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.cloud_upload_outlined,
                  size: 64, color: AppColors.accentGold),
              const SizedBox(height: 12),
              Text('Torrent faylını buraxın',
                  style: Theme.of(context).textTheme.titleMedium),
            ],
          ),
        ),
      ),
    );
  }

  void _openMagnetDialog(BuildContext context) {
    showDialog(context: context, builder: (_) => const AddMagnetDialog());
  }

  void _pickTorrentFile() {
  }

  void _handleDroppedFile(dynamic file) {
  }
}

class _NavDestination {
  final IconData icon;
  final String label;
  const _NavDestination(this.icon, this.label);
}

class EmptyDownloadsView extends StatelessWidget {
  const EmptyDownloadsView({super.key});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.bolt_outlined,
              size: 56, color: AppColors.accentGold.withValues(alpha: 0.4)),
          const SizedBox(height: 20),
          Text('no_downloads'.tr(),
              style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          Text('add_torrent'.tr(),
              style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 28),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              FilledButton.icon(
                icon: const Icon(Icons.add_link, size: 18),
                label: Text('add_torrent'.tr()),
                onPressed: () => _openMagnet(context),
              ),
              const SizedBox(width: 12),
              OutlinedButton.icon(
                icon: const Icon(Icons.folder_open, size: 18),
                label: Text('torrent_file'.tr()),
                onPressed: () {},
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _openMagnet(BuildContext context) {
    showDialog(context: context, builder: (_) => const AddMagnetDialog());
  }
}

class AddMagnetDialog extends StatefulWidget {
  const AddMagnetDialog({super.key});

  @override
  State<AddMagnetDialog> createState() => _AddMagnetDialogState();
}

class _AddMagnetDialogState extends State<AddMagnetDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('add_torrent'.tr()),
      content: SizedBox(
        width: 480,
        child: TextField(
          controller: _controller,
          autofocus: true,
          maxLines: 4,
          decoration: InputDecoration(
            hintText: 'magnet_link'.tr(),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text('cancel'.tr()),
        ),
        FilledButton(
          onPressed: () {
            if (_controller.text.trim().isNotEmpty) {
              Navigator.pop(context);
            }
          },
          child: Text('ok'.tr()),
        ),
      ],
    );
  }
}