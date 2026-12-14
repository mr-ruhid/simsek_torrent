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