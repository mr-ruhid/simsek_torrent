import 'dart:async';
import 'dart:io';
import 'package:hive_flutter/hive_flutter.dart';
import '../models/torrent_model.dart';

class HttpDownloadService {
  static final HttpDownloadService _instance = HttpDownloadService._internal();
  factory HttpDownloadService() => _instance;
  HttpDownloadService._internal();

  final List<TorrentModel> _downloads = [];
  final Map<String, HttpClient> _activeClients = {};
  final Set<String> _pausedDownloads = {};
  final StreamController<List<TorrentModel>> _controller =
  StreamController<List<TorrentModel>>.broadcast();

  Stream<List<TorrentModel>> get downloadsStream => _controller.stream;

  String get _downloadPath {
    final box = Hive.box('settings_box');
    final homeDir = 'C:\\Users\\${Platform.environment['USERNAME']}';
    return box.get('download_path', defaultValue: '$homeDir\\Downloads\\SimsekTorrent') as String;
  }

  int get _maxParts {
    return Hive.box('settings_box').get('http_max_parts', defaultValue: 8) as int;
  }

  Future<void> addUrl(String url, {String? customFileName, String? customFolder}) async {
    final folder = customFolder ?? _downloadPath;
    Directory(folder).createSync(recursive: true);

    final id = DateTime.now().millisecondsSinceEpoch.toString();
    final fileName = customFileName ?? url.split('/').last.split('?').first;
    final finalPath = '$folder\\$fileName';

    final download = TorrentModel(
      id: id,
      name: fileName,
      magnetLink: url,
      status: TorrentStatus.downloading,
      progress: 0.0,
      downloadSpeed: 0,
      totalSize: 0,
      downloadedSize: 0,
      addedAt: DateTime.now(),
      type: DownloadType.http,
      savePath: finalPath,
    );

    _downloads.add(download);
    _notify();

    _startHttpDownload(download, finalPath);
  }

  Future<void> _startHttpDownload(TorrentModel download, String finalPath) async {
    final client = HttpClient();
    _activeClients[download.id] = client;

    try {
      // 1. Faylın ölçüsünü öyrən (HEAD request)
      final headRequest = await client.openUrl('HEAD', Uri.parse(download.magnetLink));
      final headResponse = await headRequest.close();

      if (headResponse.statusCode != 200) throw Exception('Server xətası: ${headResponse.statusCode}');

      final totalSize = headResponse.contentLength;
      _updateDownload(download.id, totalSize: totalSize);

      // 2. Parçalı yükləmə və ya tək axın
      if (totalSize > 0 && headResponse.headers.value(HttpHeaders.acceptRangesHeader) == 'bytes') {
        await _downloadInChunks(download, finalPath, totalSize, client);
      } else {
        await _downloadSingleStream(download, finalPath, client);
      }

    } catch (e) {
      if (!_pausedDownloads.contains(download.id)) {
        _updateDownload(download.id, status: TorrentStatus.error);
      }
    } finally {
      _activeClients.remove(download.id);
      client.close();
    }
  }

  Future<void> _downloadInChunks(TorrentModel download, String finalPath, int totalSize, HttpClient client) async {
    final parts = _maxParts;
    final chunkSize = totalSize ~/ parts;
    final tempDir = Directory('${_downloadPath}\\temp_${download.id}');
    tempDir.createSync();

    final futures = <Future>[];
    final chunkPaths = <String>[];

    for (int i = 0; i < parts; i++) {
      final start = i * chunkSize;
      final end = (i == parts - 1) ? totalSize - 1 : (start + chunkSize - 1);
      final chunkPath = '${tempDir.path}\\part_$i';
      chunkPaths.add(chunkPath);

      futures.add(_downloadRange(download.magnetLink, chunkPath, start, end, client, parts, download.id));
    }

    await Future.wait(futures);

    if (_pausedDownloads.contains(download.id)) return;

    await _mergeChunks(finalPath, chunkPaths);
    tempDir.deleteSync(recursive: true);

    _updateDownload(download.id,
      status: TorrentStatus.completed,
      progress: 1.0,
      downloadedSize: totalSize,
    );
  }

  Future<void> _downloadRange(String url, String path, int start, int end, HttpClient client, int totalParts, String downloadId) async {
    final file = File(path);
    final sink = file.openWrite();
    final request = await client.getUrl(Uri.parse(url));
    request.headers.set(HttpHeaders.rangeHeader, 'bytes=$start-$end');

    final response = await request.close();

    int received = 0;
    await for (final chunk in response) {
      if (_pausedDownloads.contains(downloadId)) {
        await sink.close();
        return;
      }
      sink.add(chunk);
      received += chunk.length;
      _updateProgress(downloadId, received, start);
    }
    await sink.close();
  }

  void _updateProgress(String downloadId, int received, int startOffset) {
    final index = _downloads.indexWhere((d) => d.id == downloadId);
    if (index != -1) {
      final currentTotal = _downloads[index].downloadedSize + received;
      final progress = _downloads[index].totalSize > 0
          ? currentTotal / _downloads[index].totalSize
          : 0.0;
      _downloads[index] = _downloads[index].copyWith(
        downloadedSize: currentTotal,
        progress: progress.clamp(0.0, 1.0),
      );
      _notify();
    }
  }

  Future<void> _downloadSingleStream(TorrentModel download, String finalPath, HttpClient client) async {
    final file = File(finalPath);
    final sink = file.openWrite();
    final request = await client.getUrl(Uri.parse(download.magnetLink));
    final response = await request.close();

    await for (final chunk in response) {
      if (_pausedDownloads.contains(download.id)) {
        await sink.close();
        return;
      }
      sink.add(chunk);
      final index = _downloads.indexWhere((d) => d.id == download.id);
      if (index != -1) {
        final newDownloaded = _downloads[index].downloadedSize + chunk.length;
        _downloads[index] = _downloads[index].copyWith(
          downloadedSize: newDownloaded,
          progress: download.totalSize > 0 ? newDownloaded / download.totalSize : 0.0,
        );
        _notify();
      }
    }
    await sink.close();

    _updateDownload(download.id, status: TorrentStatus.completed, progress: 1.0);
  }

  Future<void> _mergeChunks(String finalPath, List<String> chunkPaths) async {
    final finalFile = File(finalPath);
    final sink = finalFile.openWrite();
    for (final path in chunkPaths) {
      final chunkFile = File(path);
      if (await chunkFile.exists()) {
        await sink.addStream(chunkFile.openRead());
      }
    }
    await sink.close();
    for (final path in chunkPaths) {
      final chunkFile = File(path);
      if (await chunkFile.exists()) await chunkFile.delete();
    }
  }

  // === İDARƏETMƏ METODLARI ===

  void pauseDownload(String id) {
    final index = _downloads.indexWhere((d) => d.id == id);
    if (index != -1 && _downloads[index].status == TorrentStatus.downloading) {
      _pausedDownloads.add(id);
      _downloads[index] = _downloads[index].copyWith(
        status: TorrentStatus.paused,
        downloadSpeed: 0,
      );
      _notify();
    }
  }

  void resumeDownload(String id) {
    final index = _downloads.indexWhere((d) => d.id == id);
    if (index != -1 && _downloads[index].status == TorrentStatus.paused) {
      _pausedDownloads.remove(id);
      _downloads[index] = _downloads[index].copyWith(
        status: TorrentStatus.downloading,
      );
      _notify();

      // Yenidən yükləməni başlat
      final download = _downloads[index];
      _startHttpDownload(download, download.savePath);
    }
  }

  void stopDownload(String id) {
    final index = _downloads.indexWhere((d) => d.id == id);
    if (index != -1) {
      _pausedDownloads.add(id); // Dayandır
      final download = _downloads[index];

      // Faylları sil
      if (download.savePath.isNotEmpty) {
        final file = File(download.savePath);
        if (file.existsSync()) file.deleteSync();

        final tempDir = Directory('${_downloadPath}\\temp_$id');
        if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
      }

      _downloads.removeAt(index);
      _notify();
    }
  }

  void _updateDownload(String id, {
    int? totalSize,
    TorrentStatus? status,
    double? progress,
    int? downloadedSize,
  }) {
    final index = _downloads.indexWhere((d) => d.id == id);
    if (index != -1) {
      _downloads[index] = _downloads[index].copyWith(
        totalSize: totalSize,
        status: status,
        progress: progress,
        downloadedSize: downloadedSize,
      );
      _notify();
    }
  }

  void _notify() {
    _controller.add(List.from(_downloads));
  }

  void dispose() {
    for (final client in _activeClients.values) {
      client.close();
    }
    _controller.close();
  }
}