import 'dart:async';
import 'dart:io';
import 'package:hive_flutter/hive_flutter.dart';
import '../models/torrent_model.dart';

class HttpDownloadService {
  static final HttpDownloadService _instance = HttpDownloadService._internal();
  factory HttpDownloadService() => _instance;
  HttpDownloadService._internal();

  final List<TorrentModel> _downloads = [];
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

  Future<void> addUrl(String url) async {
    Directory(_downloadPath).createSync(recursive: true);

    final id = DateTime.now().millisecondsSinceEpoch.toString();
    final fileName = url.split('/').last.split('?').first;
    final finalPath = '$_downloadPath\\$fileName';

    final download = TorrentModel(
      id: id,
      name: fileName,
      magnetLink: url, // URL-ni burada saxlayırıq
      status: TorrentStatus.downloading,
      progress: 0.0,
      downloadSpeed: 0,
      totalSize: 0,
      downloadedSize: 0,
      addedAt: DateTime.now(),
    );

    _downloads.add(download);
    _notify();

    _startHttpDownload(download, finalPath);
  }

  Future<void> _startHttpDownload(TorrentModel download, String finalPath) async {
    final client = HttpClient();
    try {
      // 1. Faylın ölçüsünü öyrən (HEAD request)
      final headRequest = await client.openUrl('HEAD', Uri.parse(download.magnetLink));
      final headResponse = await headRequest.close();

      if (headResponse.statusCode != 200) throw Exception('Server xətası');

      final totalSize = headResponse.contentLength;
      final index = _downloads.indexWhere((d) => d.id == download.id);
      if (index != -1) {
        _downloads[index] = _downloads[index].copyWith(totalSize: totalSize);
        _notify();
      }

      // 2. Parçalı yükləmə və ya tək axın
      if (totalSize > 0 && headResponse.headers.value(HttpHeaders.acceptRangesHeader) == 'bytes') {
        await _downloadInChunks(download, finalPath, totalSize, client);
      } else {
        await _downloadSingleStream(download, finalPath, client);
      }

    } catch (e) {
      final index = _downloads.indexWhere((d) => d.id == download.id);
      if (index != -1) {
        _downloads[index] = _downloads[index].copyWith(status: TorrentStatus.error);
        _notify();
      }
    } finally {
      client.close();
    }
  }

  Future<void> _downloadInChunks(TorrentModel download, String finalPath, int totalSize, HttpClient client) async {
    final parts = _maxParts;
    final chunkSize = totalSize ~/ parts;
    final tempDir = Directory('${_downloadPath}\\temp_$download.id');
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
    await _mergeChunks(finalPath, chunkPaths);
    tempDir.deleteSync(recursive: true);

    final index = _downloads.indexWhere((d) => d.id == download.id);
    if (index != -1) {
      _downloads[index] = _downloads[index].copyWith(
        status: TorrentStatus.completed,
        progress: 1.0,
        downloadedSize: totalSize,
      );
      _notify();
    }
  }

  Future<void> _downloadRange(String url, String path, int start, int end, HttpClient client, int totalParts, String downloadId) async {
    final file = File(path);
    final sink = file.openWrite();
    final request = await client.getUrl(Uri.parse(url));
    request.headers.set(HttpHeaders.rangeHeader, 'bytes=$start-$end');

    final response = await request.close();

    int received = 0;
    await for (final chunk in response) {
      sink.add(chunk);
      received += chunk.length;
      _updateProgress(downloadId, totalParts, received, start);
    }
    await sink.close();
  }

  void _updateProgress(String downloadId, int totalParts, int received, int startOffset) {
    final index = _downloads.indexWhere((d) => d.id == downloadId);
    if (index != -1) {
      // Sadələşdirilmiş progress hesablaması
      final currentTotal = _downloads[index].downloadedSize + received;
      final progress = currentTotal / _downloads[index].totalSize;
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

    final index = _downloads.indexWhere((d) => d.id == download.id);
    if (index != -1) {
      _downloads[index] = _downloads[index].copyWith(status: TorrentStatus.completed, progress: 1.0);
      _notify();
    }
  }

  Future<void> _mergeChunks(String finalPath, List<String> chunkPaths) async {
    final finalFile = File(finalPath);
    final sink = finalFile.openWrite();
    for (final path in chunkPaths) {
      final chunkFile = File(path);
      if (await chunkFile.exists()) {
        await sink.addStream(chunkFile.openRead());
        await chunkFile.delete();
      }
    }
    await sink.close();
  }

  void _notify() {
    _controller.add(List.from(_downloads));
  }

  void dispose() {
    _controller.close();
  }
}