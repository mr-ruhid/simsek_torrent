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

    // Daha ağıllı JavaScript: Həm uzantıya, həm də 'download' atributuna baxır
    final extList = _downloadableExtensions.map((e) => "'$e'").join(',');
    await _webviewController.addScriptToExecuteOnDocumentCreated('''
        document.addEventListener('click', function(e) {
          const link = e.target.closest('a');
          if (link && link.href) {
            const href = link.href.toLowerCase();
            const extensions = [$extList];
            let isDownload = false;
            
            // 1. Yoxla: Linkin özündə 'download' atributu var mı? (Ən vacib hissə)
            if (link.hasAttribute('download')) {
              isDownload = true;
            }
            
            // 2. Yoxla: URL fayl uzantısı ilə bitir mi?
            if (!isDownload) {
              for (const ext of extensions) {
                if (href.endsWith(ext) || href.includes(ext + '?') || href.includes(ext + '&')) {
                  isDownload = true;
                  break;
                }
              }
            }

            // Əgər fayldırsa, Flutter-ə xəbər ver və brauzerin özünü dayandır
            if (isDownload) {
              e.preventDefault();
              e.stopPropagation();
              
              // Fayl adını 'download' atributundan və ya URL-dən al
              let fileName = link.getAttribute('download') || link.href.split('/').pop();
              
              window.chrome.webview.postMessage(JSON.stringify({
                type: 'download',
                url: link.href,
                fileName: fileName.split('?')[0] // ? işarəsindən sonrasını təmizlə
              }));
              return false;
            }
          }
        }, true);
      ''');

    // WebMessage dinləyicisi
    _webviewController.webMessage.listen((message) {
      if (message is Map && message['type'] == 'download') {
        final url = message['url'] as String;
        final fileName = message['fileName'] as String? ?? url.split('/').last;
        _handleDownload(url, 0, fileName);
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