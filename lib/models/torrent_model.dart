enum TorrentStatus {
  downloading,
  paused,
  completed,
  error,
}

enum DownloadType {
  torrent,
  http,
}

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
  final DownloadType type;
  final String savePath;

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
    this.type = DownloadType.torrent,
    this.savePath = '',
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
    DownloadType? type,
    String? savePath,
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
      type: type ?? this.type,
      savePath: savePath ?? this.savePath,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'magnetLink': magnetLink,
    'status': status.index,
    'progress': progress,
    'downloadSpeed': downloadSpeed,
    'totalSize': totalSize,
    'downloadedSize': downloadedSize,
    'addedAt': addedAt.toIso8601String(),
    'type': type.index,
    'savePath': savePath,
  };

  factory TorrentModel.fromJson(Map<String, dynamic> json) => TorrentModel(
    id: json['id'] as String,
    name: json['name'] as String,
    magnetLink: json['magnetLink'] as String,
    status: TorrentStatus.values[json['status'] as int],
    progress: (json['progress'] as num).toDouble(),
    downloadSpeed: json['downloadSpeed'] as int,
    totalSize: json['totalSize'] as int,
    downloadedSize: json['downloadedSize'] as int,
    addedAt: DateTime.parse(json['addedAt'] as String),
    type: DownloadType.values[json['type'] as int? ?? 0],
    savePath: json['savePath'] as String? ?? '',
  );
}