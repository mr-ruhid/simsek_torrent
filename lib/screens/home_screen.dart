import 'dart:io';
import 'package:flutter/material.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:desktop_drop/desktop_drop.dart';
import 'package:file_picker/file_picker.dart';

import '../services/torrent_service.dart';
import '../models/torrent_model.dart';
import '../widgets/torrent_card.dart';
import '../theme/app_theme.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _selectedIndex = 0;
  bool _isDragging = false;
  final TorrentService _torrentService = TorrentService();

  final List<_NavDestination> _destinations = const [
    _NavDestination(Icons.download_outlined, 'downloads'),
    _NavDestination(Icons.settings_outlined, 'settings'),
  ];

  @override
  void initState() {
    super.initState();
    _torrentService.init();
  }

  @override
  void dispose() {
    _torrentService.dispose();
    super.dispose();
  }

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
                  _selectedIndex == 0
                      ? _buildDownloadsView()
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

  Widget _buildDownloadsView() {
    return StreamBuilder<List<TorrentModel>>(
      stream: _torrentService.torrentsStream,
      builder: (context, snapshot) {
        if (!snapshot.hasData || snapshot.data!.isEmpty) {
          return EmptyDownloadsView(
            onAddMagnet: () => _openMagnetDialog(context),
            onPickFile: _pickTorrentFile,
          );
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
              onOpenFolder: () => _openTorrentFolder(torrent),
            );
          },
        );
      },
    );
  }

  Widget _buildSettingsView() {
    return Center(
      child: Text('settings'.tr(), style: Theme.of(context).textTheme.titleLarge),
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

  void _openMagnetDialog(BuildContext context) {
    showDialog(context: context, builder: (_) => AddMagnetDialog(onAdd: _torrentService.addMagnet));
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

  void _openTorrentFolder(TorrentModel torrent) {
    final savePath = '${Platform.environment['USERPROFILE']}\\Downloads\\SimsekTorrent';
    Process.run('explorer.exe', [savePath]);
  }
}

class _NavDestination {
  final IconData icon;
  final String label;
  const _NavDestination(this.icon, this.label);
}

class EmptyDownloadsView extends StatelessWidget {
  final VoidCallback onAddMagnet;
  final VoidCallback onPickFile;

  const EmptyDownloadsView({
    super.key,
    required this.onAddMagnet,
    required this.onPickFile,
  });

  @override
  Widget build(BuildContext context) {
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
                onPressed: onAddMagnet,
              ),
              const SizedBox(width: 12),
              OutlinedButton.icon(
                icon: const Icon(Icons.folder_open, size: 18),
                label: Text('torrent_file'.tr()),
                onPressed: onPickFile,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class AddMagnetDialog extends StatefulWidget {
  final Function(String) onAdd;
  const AddMagnetDialog({super.key, required this.onAdd});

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
          decoration: InputDecoration(hintText: 'magnet_link'.tr()),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text('cancel'.tr())),
        FilledButton(
          onPressed: () {
            if (_controller.text.trim().isNotEmpty) {
              widget.onAdd(_controller.text.trim());
              Navigator.pop(context);
            }
          },
          child: Text('ok'.tr()),
        ),
      ],
    );
  }
}