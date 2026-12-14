import 'package:flutter/material.dart';
import '../models/torrent_model.dart';
import '../theme/app_theme.dart';

class DownloadDetailsDialog extends StatelessWidget {
  final TorrentModel download;

  const DownloadDetailsDialog({super.key, required this.download});

  String _formatBytes(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    if (bytes < 1024 * 1024 * 1024) return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
  }

  String _formatEta() {
    if (download.downloadSpeed <= 0 || download.totalSize <= 0) return 'Naməlum';
    final remaining = download.totalSize - download.downloadedSize;
    final seconds = remaining ~/ download.downloadSpeed;
    if (seconds < 60) return '$seconds san';
    if (seconds < 3600) return '${seconds ~/ 60} dəq $seconds san';
    return '${seconds ~/ 3600} saat ${seconds % 3600 ~/ 60} dəq';
  }

  String _statusText() {
    switch (download.status) {
      case TorrentStatus.downloading: return 'Yüklənir';
      case TorrentStatus.paused: return 'Dayandırılıb';
      case TorrentStatus.completed: return 'Tamamlanıb';
      case TorrentStatus.error: return 'Xəta';
    }
  }

  Color _statusColor() {
    switch (download.status) {
      case TorrentStatus.downloading: return AppColors.accentBlue;
      case TorrentStatus.paused: return AppColors.textSecondary;
      case TorrentStatus.completed: return AppColors.accentGreen;
      case TorrentStatus.error: return AppColors.accentRed;
    }
  }

  IconData _typeIcon() {
    return download.type == DownloadType.torrent ? Icons.cloud_download : Icons.http;
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Row(
        children: [
          Icon(_typeIcon(), color: AppColors.accentGold),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              download.name,
              style: const TextStyle(fontSize: 16),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Progress bar
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: download.progress,
                  minHeight: 6,
                  backgroundColor: AppColors.hairlineBorder,
                  valueColor: AlwaysStoppedAnimation<Color>(
                    download.status == TorrentStatus.completed
                        ? AppColors.accentGreen
                        : AppColors.accentBlue,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                '${(download.progress * 100).toStringAsFixed(1)}%',
                style: const TextStyle(color: AppColors.textSecondary, fontSize: 12),
              ),
              const SizedBox(height: 16),
              _buildDetailRow('Status:', _statusText(), color: _statusColor()),
              _buildDetailRow('Növ:', download.type == DownloadType.torrent ? 'Torrent' : 'HTTP'),
              _buildDetailRow('Ümumi ölçü:', _formatBytes(download.totalSize)),
              _buildDetailRow('Yüklənib:', _formatBytes(download.downloadedSize)),
              _buildDetailRow('Sürət:', '${_formatBytes(download.downloadSpeed)}/s'),
              _buildDetailRow('Qalan vaxt:', _formatEta()),
              _buildDetailRow('Əlavə edilib:', '${download.addedAt.day}.${download.addedAt.month}.${download.addedAt.year} ${download.addedAt.hour}:${download.addedAt.minute.toString().padLeft(2, '0')}'),
              if (download.savePath.isNotEmpty)
                _buildDetailRow('Yerləşmə:', download.savePath),
              if (download.magnetLink.isNotEmpty)
                _buildDetailRow('Link:', download.magnetLink.length > 80 ? '${download.magnetLink.substring(0, 80)}...' : download.magnetLink),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Bağla'),
        ),
      ],
    );
  }

  Widget _buildDetailRow(String label, String value, {Color? color}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(
              label,
              style: const TextStyle(color: AppColors.textSecondary, fontSize: 13),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                color: color ?? AppColors.textPrimary,
                fontWeight: FontWeight.w500,
                fontSize: 13,
              ),
            ),
          ),
        ],
      ),
    );
  }
}