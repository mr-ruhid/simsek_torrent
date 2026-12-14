import 'package:flutter/material.dart';
import 'package:easy_localization/easy_localization.dart';

import '../models/torrent_model.dart';
import '../theme/app_theme.dart';
import '../widgets/download_details_dialog.dart';

class TorrentCard extends StatefulWidget {
  final TorrentModel torrent;
  final VoidCallback onPause;
  final VoidCallback onResume;
  final VoidCallback onDelete;
  final VoidCallback onOpenFolder;

  const TorrentCard({
    super.key,
    required this.torrent,
    required this.onPause,
    required this.onResume,
    required this.onDelete,
    required this.onOpenFolder,
  });

  @override
  State<TorrentCard> createState() => _TorrentCardState();
}

class _TorrentCardState extends State<TorrentCard> {
  bool _isHovered = false;

  String _formatBytes(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    if (bytes < 1024 * 1024 * 1024) return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(1)} GB';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isCompleted = widget.torrent.status == TorrentStatus.completed;
    final progressColor = isCompleted ? AppColors.accentGreen : AppColors.accentBlue;

    return MouseRegion(
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: Card(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: AppColors.bgSurface,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: AppColors.hairlineBorder),
                ),
                child: Icon(
                  widget.torrent.type == DownloadType.http
                      ? Icons.http_outlined
                      : Icons.insert_drive_file_outlined,
                  color: AppColors.textSecondary,
                  size: 20,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.torrent.name,
                      style: theme.textTheme.titleMedium,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 10),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(2),
                      child: LinearProgressIndicator(
                        value: widget.torrent.progress,
                        minHeight: 4,
                        backgroundColor: AppColors.hairlineBorder,
                        valueColor: AlwaysStoppedAnimation<Color>(progressColor),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Expanded(
                      child: Row(
                        children: [
                          Flexible(
                            child: Text(
                              '${_formatBytes(widget.torrent.downloadedSize)} / ${_formatBytes(widget.torrent.totalSize)}',
                              style: theme.textTheme.bodySmall,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Container(width: 3, height: 3, decoration: const BoxDecoration(color: AppColors.textSecondary, shape: BoxShape.circle)),
                          const SizedBox(width: 12),
                          Flexible(
                            child: Text(
                              '${_formatBytes(widget.torrent.downloadSpeed)}/s',
                              style: theme.textTheme.bodySmall,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Container(width: 3, height: 3, decoration: const BoxDecoration(color: AppColors.textSecondary, shape: BoxShape.circle)),
                          const SizedBox(width: 12),
                          Flexible(
                            child: Text(
                              isCompleted ? 'completed'.tr() : 'downloading'.tr(),
                              style: theme.textTheme.bodySmall,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 16),
              AnimatedOpacity(
                opacity: _isHovered ? 1.0 : 0.0,
                duration: const Duration(milliseconds: 150),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      icon: const Icon(Icons.info_outline),
                      color: AppColors.textSecondary,
                      onPressed: () => showDialog(
                        context: context,
                        builder: (_) => DownloadDetailsDialog(download: widget.torrent),
                      ),
                      tooltip: 'Detallar',
                    ),
                    IconButton(
                      icon: const Icon(Icons.folder_open_outlined),
                      color: AppColors.textSecondary,
                      onPressed: widget.onOpenFolder,
                      tooltip: 'Qovluğu aç',
                    ),
                    IconButton(
                      icon: Icon(widget.torrent.status == TorrentStatus.paused ? Icons.play_arrow : Icons.pause),
                      color: AppColors.textSecondary,
                      onPressed: widget.torrent.status == TorrentStatus.paused ? widget.onResume : widget.onPause,
                      tooltip: widget.torrent.status == TorrentStatus.paused ? 'Davam et' : 'Pauza',
                    ),
                    IconButton(
                      icon: const Icon(Icons.delete_outline),
                      color: AppColors.accentRed,
                      onPressed: widget.onDelete,
                      tooltip: 'delete'.tr(),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}