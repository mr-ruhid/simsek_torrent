class TorrentModel {
  final String id;
  final String name;
  final String magnetLink;
  final TorrentStatus status;
  final double progress;
  final int downloadSpeed;
  final int totalSize;
  final int downloadedSize;
  final DateTime addedAt;

  const TorrentModel({
    required this.id,
    required this.name,
    required this.magnetLink,
    required this.status,
    required this.progress,
    required this.downloadSpeed,
    required this.totalSize,
    required this.downloadedSize,
    required this.addedAt,
  });

  TorrentModel copyWith({
    String? id,
    String? name,
    String? magnetLink,
    TorrentStatus? status,
    double? progress,
    int? downloadSpeed,
    int? totalSize,
    int? downloadedSize,
    DateTime? addedAt,
  }) {
    return TorrentModel(
      id: id ?? this.id,
      name: name ?? this.name,
      magnetLink: magnetLink ?? this.magnetLink,
      status: status ?? this.status,
      progress: progress ?? this.progress,
      downloadSpeed: downloadSpeed ?? this.downloadSpeed,
      totalSize: totalSize ?? this.totalSize,
      downloadedSize: downloadedSize ?? this.downloadedSize,
      addedAt: addedAt ?? this.addedAt,
    );
  }
}

enum TorrentStatus { paused, downloading, completed, error }