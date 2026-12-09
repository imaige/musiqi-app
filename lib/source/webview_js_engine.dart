import 'dart:async';

import 'package:flutter_inappwebview/flutter_inappwebview.dart';

import 'ejs_solver.dart';

/// [JsEngine] on a hidden WebView: WKWebView on iOS (JIT, unlike an
/// in-process JSContext), WebView2 on Windows. Started on first use.
class WebViewJsEngine implements JsEngine {
  WebViewJsEngine({this.timeout = const Duration(seconds: 40)});

  final Duration timeout;
  HeadlessInAppWebView? _view;
  InAppWebViewController? _controller;
  Future<void>? _ready;

  Future<void> _start() async {
    final loaded = Completer<void>();
    _view = HeadlessInAppWebView(
      initialData: InAppWebViewInitialData(
        data: '<!DOCTYPE html><html><head><meta charset="utf-8"></head><body></body></html>',
      ),
      initialSettings: InAppWebViewSettings(javaScriptEnabled: true, mediaPlaybackRequiresUserGesture: true),
      onWebViewCreated: (c) => _controller = c,
      onLoadStop: (c, _) {
        _controller = c;
        if (!loaded.isCompleted) loaded.complete();
      },
    );
    await _view!.run();
    await loaded.future.timeout(const Duration(seconds: 20));
  }

  @override
  Future<String> run(String js) async {
    try {
      await (_ready ??= _start());
    } catch (e) {
      _ready = null;
      await dispose();
      rethrow;
    }
    final r = await _controller!.evaluateJavascript(source: js).timeout(timeout);
    return r == null ? 'undefined' : r.toString();
  }

  Future<void> dispose() async {
    await _view?.dispose();
    _view = null;
    _controller = null;
  }
}
