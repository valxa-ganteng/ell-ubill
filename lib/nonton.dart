import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

class NontonPage extends StatefulWidget {
  const NontonPage({super.key});

  @override
  State<NontonPage> createState() => _NontonPageState();
}

class _NontonPageState extends State<NontonPage> {
  late final WebViewController _controller;

  String? _mapLocalHtml(String url) {
    final lower = url.toLowerCase();
    if (!lower.endsWith('.html')) return null;
    if (lower.contains('ruang')) return 'assets/nonton/ruang_nonton.html';
    if (lower.contains('pemilih')) return 'assets/nonton/pemilih_platform.html';
    if (lower.contains('pengaturan')) return 'assets/nonton/pengaturan.html';
    if (lower.contains('profil')) return 'assets/nonton/profil_ell_ubill.html';
    if (lower.contains('beranda')) return 'assets/nonton/beranda_ell_ubill.html';
    if (lower.contains('wishlist')) return 'assets/nonton/wishlist_tempat_kencan.html';
    return null;
  }

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(const Color(0xFF0A0A0A))
      ..setNavigationDelegate(
        NavigationDelegate(
          onNavigationRequest: (request) {
            final target = _mapLocalHtml(request.url);
            if (target != null && !request.url.endsWith(target)) {
              _controller.loadFlutterAsset(target);
              return NavigationDecision.prevent;
            }
            return NavigationDecision.navigate;
          },
        ),
      )
      ..loadFlutterAsset('assets/nonton/beranda_ell_ubill.html');
  }

  @override
  Widget build(BuildContext context) {
    return WebViewWidget(controller: _controller);
  }
}
