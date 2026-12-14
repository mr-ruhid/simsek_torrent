import 'dart:io';
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:desktop_drop/desktop_drop.dart';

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
            const Text('Şimşək Torrent'),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.add_link),
            tooltip: 'Magnet link əlavə et',
            onPressed: () => _openMagnetDialog(context),
          ),
          IconButton(
            icon: const Icon(Icons.folder_open),
            tooltip: '.torrent faylı seç',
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
          if (details.files.first.path.endsWith('.torrent')) {
            _torrentService.addTorrentFile(details.files.first.path);
          }
        },
        child: Row(
          children: [
            NavigationRail(
              selectedIndex: _selectedIndex,
              onDestinationSelected: (i) => setState(() => _selectedIndex = i),
              labelType: NavigationRailLabelType.none,
              destinations: const [
                NavigationRailDestination(
                  icon: Tooltip(message: 'Yükləmələr', child: Icon(Icons.download_outlined)),
                  label: Text('Yükləmələr'),
                ),
                NavigationRailDestination(
                  icon: Tooltip(message: 'Tənzimləmələr', child: Icon(Icons.settings_outlined)),
                  label: Text('Tənzimləmələr'),
                ),
              ],
            ),
            const VerticalDivider(thickness: 1, width: 1),
            Expanded(
              child: Stack(
                children: [
                  _selectedIndex == 0 ? _buildDownloadsView() : _buildSettingsView(),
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
            );
          },
        );
      },
    );
  }

  Widget _buildSettingsView() {
    return Center(
      child: Text('Tənzimləmələr', style: Theme.of(context).textTheme.titleLarge),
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

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.bolt_outlined, size: 56, color: AppColors.accentGold.withValues(alpha: 0.4)),
          const SizedBox(height: 20),
          const Text('Aktiv yükləmə yoxdur', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          Text('Magnet link və ya .torrent faylı əlavə edin', style: TextStyle(color: AppColors.textSecondary)),
          const SizedBox(height: 28),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              FilledButton.icon(
                icon: const Icon(Icons.add_link, size: 18),
                label: const Text('Magnet Link'),
                onPressed: () => _openMagnetDialog(context),
              ),
              const SizedBox(width: 12),
              OutlinedButton.icon(
                icon: const Icon(Icons.folder_open, size: 18),
                label: const Text('.torrent Faylı'),
                onPressed: _pickTorrentFile,
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _openMagnetDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) {
        final controller = TextEditingController();
        return AlertDialog(
          title: const Text('Magnet link əlavə et'),
          content: SizedBox(
            width: 480,
            child: TextField(
              controller: controller,
              autofocus: true,
              maxLines: 4,
              decoration: const InputDecoration(hintText: 'Magnet linkini bura yapışdırın...'),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Ləğv et')),
            FilledButton(
              onPressed: () {
                if (controller.text.trim().isNotEmpty) {
                  _torrentService.addMagnet(controller.text.trim());
                  Navigator.pop(ctx);
                }
              },
              child: const Text('Yüklə'),
            ),
          ],
        );
      },
    );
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
}