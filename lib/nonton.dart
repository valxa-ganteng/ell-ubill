import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

class NontonPage extends StatefulWidget {
  const NontonPage({super.key});

  @override
  State<NontonPage> createState() => _NontonPageState();
}

class _NontonPageState extends State<NontonPage> {
  late final WebViewController _controller;

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(const Color(0xFF0A0A0A))
      ..loadFlutterAsset('assets/nonton/screens/beranda/Beranda.html');
  }

  @override
  Widget build(BuildContext context) {
    return WebViewWidget(controller: _controller);
  }
}
