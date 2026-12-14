enum TorrentStatus {
  downloading,
  paused,
  completed,
  error,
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
  };

  factory TorrentModel.fromJson(Map<String, dynamic> json) => TorrentModel(
    id: json['id'] as String,
    name: json['name'] as String,
    magnetLink: json['magnetLink'] as String,
    status: TorrentStatus.values[json['status'] as int],
    progress: json['progress'] as double,
    downloadSpeed: json['downloadSpeed'] as int,
    totalSize: json['totalSize'] as int,
    downloadedSize: json['downloadedSize'] as int,
    addedAt: DateTime.parse(json['addedAt'] as String),
  );
}