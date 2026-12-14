import 'dart:io';
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:hive_flutter/hive_flutter.dart';
import '../theme/app_theme.dart';
import '../services/http_download_service.dart';

class DownloadDialog extends StatefulWidget {
  final String url;
  final String fileName;
  final int totalBytes;

  const DownloadDialog({
    super.key,
    required this.url,
    required this.fileName,
    required this.totalBytes,
  });

  @override
  State<DownloadDialog> createState() => _DownloadDialogState();
}

class _DownloadDialogState extends State<DownloadDialog> {
  late TextEditingController _fileNameController;
  late TextEditingController _folderController;
  String _selectedFolder = '';

  @override
  void initState() {
    super.initState();
    _fileNameController = TextEditingController(text: widget.fileName);
    final box = Hive.box('settings_box');
    final homeDir = 'C:\\Users\\${Platform.environment['USERNAME']}';
    _selectedFolder = box.get(
      'download_path',
      defaultValue: '$homeDir\\Downloads\\SimsekTorrent',
    ) as String;
    _folderController = TextEditingController(text: _selectedFolder);
  }

  @override
  void dispose() {
    _fileNameController.dispose();
    _folderController.dispose();
    super.dispose();
  }

  String _formatBytes(int bytes) {
    if (bytes <= 0) return 'Naməlum';
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    if (bytes < 1024 * 1024 * 1024) return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
  }

  Future<void> _selectFolder() async {
    final result = await FilePicker.platform.getDirectoryPath();
    if (result != null) {
      setState(() {
        _selectedFolder = result;
        _folderController.text = result;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Row(
        children: [
          Icon(Icons.download, color: AppColors.accentGold),
          const SizedBox(width: 10),
          const Text('Fayl Yüklə'),
        ],
      ),
      content: SizedBox(
        width: 540,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.bgSurface,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppColors.hairlineBorder),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildInfoRow('Mənbə:', widget.url.length > 60 ? '${widget.url.substring(0, 60)}...' : widget.url),
                  const SizedBox(height: 6),
                  _buildInfoRow('Ölçü:', _formatBytes(widget.totalBytes)),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Text('Fayl adı:', style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AppColors.textSecondary)),
            const SizedBox(height: 6),
            TextField(
              controller: _fileNameController,
              decoration: const InputDecoration(
                isDense: true,
                contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              ),
            ),
            const SizedBox(height: 16),
            Text('Yükləmə qovluğu:', style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AppColors.textSecondary)),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _folderController,
                    decoration: const InputDecoration(
                      isDense: true,
                      contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton.icon(
                  icon: const Icon(Icons.folder_open, size: 16),
                  label: const Text('Seç'),
                  onPressed: _selectFolder,
                ),
              ],
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Ləğv et'),
        ),
        FilledButton.icon(
          icon: const Icon(Icons.download, size: 18),
          label: const Text('Yüklə'),
          onPressed: () {
            Navigator.pop(context);
            HttpDownloadService().addUrl(
              widget.url,
              customFileName: _fileNameController.text.trim(),
              customFolder: _selectedFolder,
            );
          },
        ),
      ],
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return Row(
      children: [
        Text(label, style: const TextStyle(color: AppColors.textSecondary, fontSize: 12)),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 12),
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}