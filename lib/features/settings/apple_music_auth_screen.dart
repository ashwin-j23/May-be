import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

class AppleMusicAuthScreen extends StatefulWidget {
  final String developerToken;

  const AppleMusicAuthScreen({
    super.key,
    required this.developerToken,
  });

  @override
  State<AppleMusicAuthScreen> createState() => _AppleMusicAuthScreenState();
}

class _AppleMusicAuthScreenState extends State<AppleMusicAuthScreen> {
  late final WebViewController _controller;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageStarted: (_) => setState(() => _isLoading = true),
          onPageFinished: (_) => setState(() => _isLoading = false),
          onNavigationRequest: (request) {
            final uri = Uri.parse(request.url);
            if (uri.scheme == 'applemusic-auth') {
              final token = uri.queryParameters['token'];
              if (token != null) {
                Navigator.pop(context, token);
              }
              return NavigationDecision.prevent;
            }
            return NavigationDecision.navigate;
          },
        ),
      )
      ..loadHtmlString(_buildMusicKitHtml());
  }

  String _buildMusicKitHtml() {
    return '''
<!DOCTYPE html>
<html>
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1.0">
  <script src="https://cdn.jsdelivr.net/npm/apple-music-js@1.0.0/dist/apple-music-js.min.js"></script>
</head>
<body style="font-family: -apple-system, BlinkMacSystemFont, sans-serif; display: flex; justify-content: center; align-items: center; min-height: 100vh; margin: 0; background: #f5f5f7;">
  <div style="text-align: center; padding: 40px;">
    <div style="width: 80px; height: 80px; background: #fa233b; border-radius: 20px; margin: 0 auto 24px; display: flex; align-items: center; justify-content: center;">
      <svg width="40" height="40" viewBox="0 0 24 24" fill="white">
        <path d="M12 2C6.48 2 2 6.48 2 12s4.48 10 10 10 10-4.48 10-10S17.52 2 12 2zm-2 15l-5-5 1.41-1.41L10 14.17l7.59-7.59L19 8l-9 9z"/>
      </svg>
    </div>
    <h2 style="color: #1d1d1f; margin-bottom: 12px;">Connect Apple Music</h2>
    <p style="color: #86868b; margin-bottom: 32px;">Sign in with your Apple ID to access your library</p>
    <button id="authorize" style="background: #fa233b; color: white; border: none; padding: 14px 32px; border-radius: 20px; font-size: 16px; font-weight: 600; cursor: pointer;">
      Sign in with Apple
    </button>
    <div id="status" style="margin-top: 24px; color: #86868b;"></div>
  </div>

  <script>
    const developerToken = '${widget.developerToken}';
    
    document.getElementById('authorize').addEventListener('click', async () => {
      try {
        const music = MusicKit.configure({
          developerToken: developerToken,
          app: {
            name: 'May~be',
            build: '1.0.0',
          },
        });

        const configuration = {
          scopes: ['library.read', 'playback.read'],
        };

        const userToken = await music.authorize(configuration);
        document.getElementById('status').textContent = 'Authorization successful!';
        
        setTimeout(() => {
          window.location.href = 'applemusic-auth://auth?token=' + userToken;
        }, 1000);
      } catch (error) {
        document.getElementById('status').textContent = 'Authorization failed: ' + error.message;
      }
    });
  </script>
</body>
</html>
''';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Connect Apple Music'),
      ),
      body: Stack(
        children: [
          WebViewWidget(controller: _controller),
          if (_isLoading)
            const Center(child: CircularProgressIndicator()),
        ],
      ),
    );
  }
}
