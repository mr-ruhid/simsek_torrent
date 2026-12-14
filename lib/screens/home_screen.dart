import 'dart:io';
import 'package:flutter/material.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:desktop_drop/desktop_drop.dart';
import 'package:file_picker/file_picker.dart';
import 'package:window_manager/window_manager.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../services/torrent_service.dart';
import '../services/http_download_service.dart';
import '../models/torrent_model.dart';
import '../widgets/torrent_card.dart';
import '../widgets/custom_title_bar.dart';
import '../screens/settings_screen.dart';
import '../screens/browser_screen.dart';
import '../theme/app_theme.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with SingleTickerProviderStateMixin {
  int _selectedIndex = 0;
  bool _isDragging = false;
  final TorrentService _torrentService = TorrentService();
  final HttpDownloadService _httpService = HttpDownloadService();
  late TabController _tabController;

  // Brauzer ekranını bir dəfə yaradıb saxlayırıq ki, tab dəyişəndə sıfırlanmasın
  late final BrowserScreen _browserScreen = const BrowserScreen();

  final List<_NavDestination> _destinations = const [
    _NavDestination(Icons.download_outlined, 'downloads'),
    _NavDestination(Icons.public_outlined, 'browser'),
    _NavDestination(Icons.settings_outlined, 'settings'),
  ];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _torrentService.init();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _torrentService.dispose();
    _httpService.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(40),
        child: GestureDetector(
          onPanStart: (_) => windowManager.startDragging(),
          child: const CustomTitleBar(),
        ),
      ),
      body: DropTarget(
        onDragEntered: (_) => setState(() => _isDragging = true),
        onDragExited: (_) => setState(() => _isDragging = false),
        onDragDone: (details) {
          setState(() => _isDragging = false);
          _handleDroppedFile(details.files.first.path);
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
                  // Offstage istifadə edərək tab dəyişəndə widget-ın sıfırlanmasının qarşısını alırıq
                  Offstage(
                    offstage: _selectedIndex != 0,
                    child: _buildDownloadsView(),
                  ),
                  Offstage(
                    offstage: _selectedIndex != 1,
                    child: _browserScreen,
                  ),
                  Offstage(
                    offstage: _selectedIndex != 2,
                    child: const SettingsScreen(),
                  ),
                  if (_isDragging && _selectedIndex == 0) _buildDragOverlay(),
                ],
              ),
            ),
          ],
        ),
      ),
      floatingActionButton: _selectedIndex == 0
          ? FloatingActionButton(
        onPressed: () => _openAddDialog(context),
        backgroundColor: AppColors.accentGold,
        foregroundColor: Colors.black,
        child: const Icon(Icons.add),
      )
          : null,
    );
  }

  Widget _buildDownloadsView() {
    return Column(
      children: [
        Container(
          color: AppColors.bgSurface,
          child: TabBar(
            controller: _tabController,
            labelColor: AppColors.accentGold,
            unselectedLabelColor: AppColors.textSecondary,
            indicatorColor: AppColors.accentGold,
            tabs: const [
              Tab(text: 'Torrent', icon: Icon(Icons.cloud_download, size: 18)),
              Tab(text: 'HTTP', icon: Icon(Icons.http, size: 18)),
            ],
          ),
        ),
        Expanded(
          child: TabBarView(
            controller: _tabController,
            children: [
              _buildTorrentList(),
              _buildHttpList(),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildTorrentList() {
    return StreamBuilder<List<TorrentModel>>(
      stream: _torrentService.torrentsStream,
      builder: (context, snapshot) {
        if (!snapshot.hasData || snapshot.data!.isEmpty) {
          return _buildEmptyState();
        }
        return ListView.builder(
          padding: const EdgeInsets.symmetric(vertical: 16),
          itemCount: snapshot.data!.length,
          itemBuilder: (context, index) {
            final torrent = snapshot.data![index];
            return TorrentCard(
              torrent: torrent,
              onPause: () => _torrentService.pauseTorrent(torrent.id),
              onResume: () => _torrentService.resumeTorrent(torrent.id),
              onDelete: () => _torrentService.removeTorrent(torrent.id),
              onOpenFolder: () => _openTorrentFolder(),
            );
          },
        );
      },
    );
  }

  Widget _buildHttpList() {
    return StreamBuilder<List<TorrentModel>>(
      stream: _httpService.downloadsStream,
      builder: (context, snapshot) {
        if (!snapshot.hasData || snapshot.data!.isEmpty) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.http_outlined, size: 56, color: AppColors.accentGold.withValues(alpha: 0.4)),
                const SizedBox(height: 20),
                Text('HTTP yükləməsi yoxdur', style: Theme.of(context).textTheme.titleMedium),
              ],
            ),
          );
        }
        return ListView.builder(
          padding: const EdgeInsets.symmetric(vertical: 16),
          itemCount: snapshot.data!.length,
          itemBuilder: (context, index) {
            final download = snapshot.data![index];
            return TorrentCard(
              torrent: download,
              onPause: () => _httpService.pauseDownload(download.id),
              onResume: () => _httpService.resumeDownload(download.id),
              onDelete: () => _httpService.stopDownload(download.id),
              onOpenFolder: () => _openTorrentFolder(),
            );
          },
        );
      },
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.bolt_outlined, size: 56, color: AppColors.accentGold.withValues(alpha: 0.4)),
          const SizedBox(height: 20),
          Text('no_downloads'.tr(), style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          Text('add_torrent'.tr(), style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 28),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              FilledButton.icon(
                icon: const Icon(Icons.add_link, size: 18),
                label: Text('add_torrent'.tr()),
                onPressed: () => _openAddDialog(context),
              ),
              const SizedBox(width: 12),
              OutlinedButton.icon(
                icon: const Icon(Icons.folder_open, size: 18),
                label: Text('torrent_file'.tr()),
                onPressed: _pickTorrentFile,
              ),
            ],
          ),
        ],
      ),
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
              Icon(Icons.cloud_upload_outlined, size: 64, color: AppColors.accentGold),
              const SizedBox(height: 12),
              Text('Torrent faylını buraxın', style: Theme.of(context).textTheme.titleMedium),
            ],
          ),
        ),
      ),
    );
  }

  void _openAddDialog(BuildContext context) {
    showDialog(context: context, builder: (_) => AddDownloadDialog(
      onAddLink: (link) {
        if (link.startsWith('magnet:')) {
          _torrentService.addMagnet(link);
        } else if (link.startsWith('http://') || link.startsWith('https://')) {
          _httpService.addUrl(link);
        }
      },
    ));
  }

  Future<void> _pickTorrentFile() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['torrent'],
    );
    if (result != null && result.files.single.path != null) {
      _torrentService.addTorrentFile(result.files.single.path!);
    }
  }

  Future<void> _handleDroppedFile(String path) async {
    if (path.endsWith('.torrent')) {
      _torrentService.addTorrentFile(path);
    }
  }

  void _openTorrentFolder() {
    final box = Hive.box('settings_box');
    final homeDir = 'C:\\Users\\${Platform.environment['USERNAME']}';
    final savePath = box.get('download_path', defaultValue: '$homeDir\\Downloads\\SimsekTorrent') as String;
    Process.run('explorer.exe', [savePath]);
  }
}

class _NavDestination {
  final IconData icon;
  final String label;
  const _NavDestination(this.icon, this.label);
}

class AddDownloadDialog extends StatefulWidget {
  final Function(String) onAddLink;
  const AddDownloadDialog({super.key, required this.onAddLink});

  @override
  State<AddDownloadDialog> createState() => _AddDownloadDialogState();
}

class _AddDownloadDialogState extends State<AddDownloadDialog> {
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
            helperText: 'Magnet, HTTP və ya HTTPS linkini daxil edin',
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text('cancel'.tr())),
        FilledButton(
          onPressed: () {
            if (_controller.text.trim().isNotEmpty) {
              widget.onAddLink(_controller.text.trim());
              Navigator.pop(context);
            }
          },
          child: Text('ok'.tr()),
        ),
      ],
    );
  }
}