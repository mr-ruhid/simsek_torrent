import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:webview_windows/webview_windows.dart';
import 'package:hive_flutter/hive_flutter.dart';
import '../theme/app_theme.dart';
import '../widgets/download_dialog.dart';

class BrowserScreen extends StatefulWidget {
  const BrowserScreen({super.key});

  @override
  State<BrowserScreen> createState() => _BrowserScreenState();
}

class _BrowserScreenState extends State<BrowserScreen> {
  final _webviewController = WebviewController();
  final _urlController = TextEditingController();
  String _currentUrl = '';
  bool _isLoading = false;
  bool _isCheckingLink = false;

  String _searchEngine = 'google';
  String _homepage = 'google';
  bool _blockPopups = true;

  final List<String> _downloadableExtensions = [
    '.mp4', '.mkv', '.avi', '.mov', '.wmv',
    '.mp3', '.wav', '.flac', '.aac',
    '.zip', '.rar', '.7z', '.tar', '.gz',
    '.exe', '.msi', '.dmg',
    '.pdf', '.doc', '.docx', '.xls', '.ppt',
    '.iso', '.img', '.apk',
  ];

  @override
  void initState() {
    super.initState();
    _loadSettings();
    _initWebView();
  }

  void _loadSettings() {
    final box = Hive.box('settings_box');
    _searchEngine = box.get('search_engine', defaultValue: 'google') as String;
    _homepage = box.get('homepage', defaultValue: 'google') as String;
    _blockPopups = box.get('block_popups', defaultValue: true) as bool;
  }

  String _getHomepageUrl() {
    switch (_homepage) {
      case 'bing': return 'https://www.bing.com';
      case 'duckduckgo': return 'https://duckduckgo.com';
      case 'yandex': return 'https://yandex.com';
      case 'baidu': return 'https://www.baidu.com';
      default: return 'https://www.google.com';
    }
  }

  Future<void> _initWebView() async {
    try {
      await _webviewController.initialize();
      await _webviewController.setBackgroundColor(Colors.white);

      try {
        if (_blockPopups) {
          await _webviewController.setPopupWindowPolicy(WebviewPopupWindowPolicy.sameWindow);
        }
      } catch (e) {
        debugPrint('setPopupWindowPolicy dəstəklənmir: $e');
      }

      // BÜTÜN link kliklərini intercept edən JavaScript
      await _webviewController.addScriptToExecuteOnDocumentCreated('''
        document.addEventListener('click', function(e) {
          const link = e.target.closest('a');
          if (link && link.href && link.href.startsWith('http')) {
            e.preventDefault();
            e.stopPropagation();
            
            let fileName = '';
            if (link.hasAttribute('download')) {
              fileName = link.getAttribute('download');
            }
            
            window.chrome.webview.postMessage(JSON.stringify({
              type: 'linkClicked',
              url: link.href,
              fileName: fileName
            }));
            return false;
          }
        }, true);
      ''');

      // WebMessage dinləyicisi
      _webviewController.webMessage.listen((message) async {
        if (message is Map) {
          final type = message['type'] as String?;

          if (type == 'download') {
            final url = message['url'] as String;
            final fileName = message['fileName'] as String? ?? url.split('/').last;
            _handleDownload(url, 0, fileName);
          }
          else if (type == 'linkClicked') {
            final url = message['url'] as String;
            final fileName = message['fileName'] as String? ?? '';
            await _checkIfFile(url, fileName);
          }
        }
      });

      await _webviewController.loadUrl(_getHomepageUrl());

      _webviewController.url.listen((url) {
        if (mounted) {
          setState(() {
            _currentUrl = url;
            _urlController.text = url;
          });
        }
      });

      _webviewController.loadingState.listen((state) {
        if (mounted) {
          setState(() {
            _isLoading = state == LoadingState.loading;
          });
        }
      });
    } catch (e) {
      debugPrint('WebView xətası: $e');
    }
  }

  // HEAD request ilə serverin cavabını yoxla
  Future<void> _checkIfFile(String url, String suggestedFileName) async {
    if (_isCheckingLink) return;
    _isCheckingLink = true;

    try {
      final client = HttpClient();
      final request = await client.openUrl('HEAD', Uri.parse(url));
      request.followRedirects = true;
      request.maxRedirects = 5;

      final response = await request.close();

      // Xətanın düzəldildiyi yer: 'content-disposition' sətri istifadə edildi
      final contentDisposition = response.headers.value('content-disposition');
      final contentType = response.headers.value(HttpHeaders.contentTypeHeader);
      final contentLength = response.contentLength;

      debugPrint('HEAD Response: $contentDisposition | $contentType | $contentLength');

      bool isFile = false;
      String fileName = suggestedFileName;

      // 1. Content-Disposition: attachment varsa → fayldır
      if (contentDisposition != null && contentDisposition.toLowerCase().contains('attachment')) {
        isFile = true;
        // Fayl adını Content-Disposition-dan çıxar (Xətanın düzəldildiyi RegExp)
        final filenameMatch = RegExp(r"filename\*?=(?:UTF-8'')?[\"']?([^\"';]+)", caseSensitive: false).firstMatch(contentDisposition);
        if (filenameMatch != null) {
          fileName = Uri.decodeComponent(filenameMatch.group(1) ?? '');
        }
      }

      // 2. Content-Type fayl tipidirsə (html/text deyilsə) → fayldır
      if (!isFile && contentType != null) {
        final lowerType = contentType.toLowerCase();
        if (!lowerType.contains('text/html') &&
            !lowerType.contains('text/plain') &&
            !lowerType.contains('application/json') &&
            !lowerType.contains('application/xml') &&
            !lowerType.contains('text/javascript')) {
          isFile = true;
          if (fileName.isEmpty) {
            fileName = url.split('/').last.split('?').first;
          }
        }
      }

      // 3. URL fayl uzantısı ilə bitirsə → fayldır
      if (!isFile) {
        final lowerUrl = url.toLowerCase();
        for (final ext in _downloadableExtensions) {
          if (lowerUrl.endsWith(ext) || lowerUrl.contains('$ext?')) {
            isFile = true;
            if (fileName.isEmpty) {
              fileName = url.split('/').last.split('?').first;
            }
            break;
          }
        }
      }

      // 4. Content-Length çox böyükdürsə (>1MB) və HTML deyilsə → fayl ola bilər
      if (!isFile && contentLength > 1048576 && contentType != null && !contentType.contains('text/html')) {
        isFile = true;
        if (fileName.isEmpty) {
          fileName = url.split('/').last.split('?').first;
        }
      }

      client.close();

      if (isFile) {
        if (mounted) {
          _handleDownload(url, contentLength > 0 ? contentLength : 0, fileName);
        }
      } else {
        // Fayl deyilsə, brauzeri həmin URL-ə yönləndir
        if (mounted) {
          _webviewController.loadUrl(url);
        }
      }
    } catch (e) {
      debugPrint('HEAD request xətası: $e');
      // Xəta olduqda, brauzeri yönləndir
      if (mounted) {
        _webviewController.loadUrl(url);
      }
    } finally {
      _isCheckingLink = false;
    }
  }

  void _handleDownload(String url, int totalBytes, String? fileName) {
    if (!mounted) return;

    final name = fileName ?? url.split('/').last.split('?').first;
    if (name.isEmpty) return;

    showDialog(
      context: context,
      builder: (_) => DownloadDialog(
        url: url,
        fileName: name,
        totalBytes: totalBytes,
      ),
    );
  }

  Future<void> _scanPageForFiles() async {
    if (_isLoading) return;

    final extList = _downloadableExtensions.map((e) => "'$e'").join(',');
    final script = '''
      (function() {
        const links = document.querySelectorAll('a[href]');
        const results = [];
        const extensions = [$extList];
        const seen = new Set();
        
        links.forEach(el => {
          const href = el.href || '';
          if (!href) return;
          const lower = href.toLowerCase();
          for (const ext of extensions) {
            if (lower.endsWith(ext) || lower.includes(ext + '?') || lower.includes(ext + '&')) {
              if (!seen.has(href)) {
                seen.add(href);
                results.push({
                  url: href,
                  text: (el.innerText || el.title || href.split('/').pop()).trim().substring(0, 100)
                });
              }
              break;
            }
          }
        });
        
        return JSON.stringify(results);
      })();
    ''';

    try {
      final result = await _webviewController.executeScript(script);
      if (result != null && result is String) {
        final List<dynamic> files = json.decode(result);
        if (files.isEmpty) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Bu səhifədə endiriləcək fayl tapılmadı')),
            );
          }
          return;
        }
        _showFileListDialog(files.cast<Map<String, dynamic>>());
      }
    } catch (e) {
      debugPrint('JavaScript xətası: $e');
    }
  }

  void _showFileListDialog(List<Map<String, dynamic>> files) {
    if (!mounted) return;

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: [
            const Icon(Icons.find_in_page, color: AppColors.accentGold),
            const SizedBox(width: 10),
            const Text('Tapılan Fayllar'),
          ],
        ),
        content: SizedBox(
          width: 560,
          height: 400,
          child: ListView.builder(
            itemCount: files.length,
            itemBuilder: (context, index) {
              final file = files[index];
              final url = file['url'] as String;
              final text = file['text'] as String? ?? url.split('/').last;
              return ListTile(
                leading: Icon(
                  _getIconForExtension(url),
                  color: AppColors.accentGold,
                ),
                title: Text(
                  text.length > 50 ? '${text.substring(0, 50)}...' : text,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text(
                  url.length > 60 ? '${url.substring(0, 60)}...' : url,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 11),
                ),
                onTap: () async {
                  Navigator.pop(ctx);
                  await _checkIfFile(url, text);
                },
              );
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Bağla'),
          ),
        ],
      ),
    );
  }

  IconData _getIconForExtension(String url) {
    final lower = url.toLowerCase();
    if (lower.contains('.mp4') || lower.contains('.mkv') || lower.contains('.avi')) return Icons.movie;
    if (lower.contains('.mp3') || lower.contains('.wav') || lower.contains('.flac')) return Icons.music_note;
    if (lower.contains('.zip') || lower.contains('.rar') || lower.contains('.7z')) return Icons.folder_zip;
    if (lower.contains('.exe') || lower.contains('.msi')) return Icons.apps;
    if (lower.contains('.pdf')) return Icons.picture_as_pdf;
    if (lower.contains('.doc') || lower.contains('.xls')) return Icons.description;
    if (lower.contains('.apk')) return Icons.android;
    return Icons.insert_drive_file;
  }

  @override
  void dispose() {
    _webviewController.dispose();
    _urlController.dispose();
    super.dispose();
  }

  void _handleUrlSubmission(String input) {
    input = input.trim();
    if (input.isEmpty) return;

    bool isUrl = input.startsWith('http://') ||
        input.startsWith('https://') ||
        (input.contains('.') && !input.contains(' '));

    String finalUrl;
    if (isUrl) {
      finalUrl = input.startsWith('http') ? input : 'https://$input';
    } else {
      final query = Uri.encodeComponent(input);
      switch (_searchEngine) {
        case 'bing':
          finalUrl = 'https://www.bing.com/search?q=$query';
          break;
        case 'duckduckgo':
          finalUrl = 'https://duckduckgo.com/?q=$query';
          break;
        case 'yandex':
          finalUrl = 'https://yandex.com/search/?text=$query';
          break;
        case 'baidu':
          finalUrl = 'https://www.baidu.com/s?wd=$query';
          break;
        default:
          finalUrl = 'https://www.google.com/search?q=$query';
      }
    }

    _webviewController.loadUrl(finalUrl);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          color: AppColors.bgSurface,
          child: Row(
            children: [
              IconButton(
                icon: const Icon(Icons.arrow_back, size: 20),
                color: AppColors.textSecondary,
                onPressed: () => _webviewController.goBack(),
                tooltip: 'Geri',
                constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                padding: EdgeInsets.zero,
              ),
              IconButton(
                icon: const Icon(Icons.arrow_forward, size: 20),
                color: AppColors.textSecondary,
                onPressed: () => _webviewController.goForward(),
                tooltip: 'İrəli',
                constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                padding: EdgeInsets.zero,
              ),
              IconButton(
                icon: const Icon(Icons.refresh, size: 20),
                color: AppColors.textSecondary,
                onPressed: () => _webviewController.reload(),
                tooltip: 'Yenilə',
                constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                padding: EdgeInsets.zero,
              ),
              IconButton(
                icon: const Icon(Icons.home, size: 20),
                color: AppColors.textSecondary,
                onPressed: () => _webviewController.loadUrl(_getHomepageUrl()),
                tooltip: 'Ana Səhifə',
                constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                padding: EdgeInsets.zero,
              ),
              IconButton(
                icon: const Icon(Icons.find_in_page, size: 20),
                color: AppColors.accentGold,
                onPressed: _scanPageForFiles,
                tooltip: 'Faylları Tap',
                constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                padding: EdgeInsets.zero,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: _urlController,
                  decoration: InputDecoration(
                    hintText: 'URL daxil edin və ya axtarın...',
                    hintStyle: TextStyle(color: AppColors.textSecondary),
                    filled: true,
                    fillColor: AppColors.bgCard,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: BorderSide(color: AppColors.hairlineBorder),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: BorderSide(color: AppColors.hairlineBorder),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: BorderSide(color: AppColors.accentGold),
                    ),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    isDense: true,
                  ),
                  onSubmitted: _handleUrlSubmission,
                ),
              ),
            ],
          ),
        ),
        if (_isLoading)
          const LinearProgressIndicator(
            minHeight: 2,
            color: AppColors.accentGold,
            backgroundColor: AppColors.bgSurface,
          ),
        Expanded(
          child: Webview(_webviewController),
        ),
      ],
    );
  }
}