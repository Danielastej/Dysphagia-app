import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';
class HtmlPage extends StatefulWidget {
  final String title;
  final String htmlPath;

  const HtmlPage({
    super.key,
    required this.title,
    required this.htmlPath
  });

  @override
  State<HtmlPage> createState() => _HtmlPageState();
}

class _HtmlPageState extends State<HtmlPage> {
  late final WebViewController _controller;
  @override
  void initState(){
    super.initState();
    _controller = WebViewController()
    ..setJavaScriptMode(JavaScriptMode.unrestricted)
    ..setBackgroundColor(Colors.transparent)
    ..loadFlutterAsset(widget.htmlPath);
}

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title, style: TextStyle(color: Colors.white,fontSize: 28)),
        backgroundColor: Colors.teal[700],
      ),
      body: WebViewWidget(controller: _controller),
    );
  }
}
