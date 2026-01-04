import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:webview_flutter/webview_flutter.dart';
import '../domain/exercises.dart';

class NotationWebView extends StatefulWidget {
  final Exercise exercise;

  const NotationWebView({super.key, required this.exercise});

  @override
  State<NotationWebView> createState() => _NotationWebViewState();
}

class _NotationWebViewState extends State<NotationWebView> {
  late final WebViewController _c;
  String? _html;

  @override
  void initState() {
    super.initState();
    _c = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(const Color(0xFF0B0F14));

    _load();
  }

  Future<void> _load() async {
    final html = await rootBundle.loadString('assets/notation/notation.html');
    setState(() => _html = html);
    await _c.loadHtmlString(html, baseUrl: 'assets/notation/');
    await _render();
  }

  Future<void> _render() async {
    final w = MediaQuery.of(context).size.width;
    final payload = widget.exercise.toNotationPayload(width: w);
    final js = 'renderNotation(${jsonEncode(payload)});';
    await _c.runJavaScript(js);
  }

  @override
  void didUpdateWidget(covariant NotationWebView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.exercise.id != widget.exercise.id) {
      _render();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_html == null) return const SizedBox(height: 220);
    return SizedBox(
      height: 220,
      child: WebViewWidget(controller: _c),
    );
  }
}
