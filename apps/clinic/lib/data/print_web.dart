import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

const _frameId = 'dantara-print';

/// Prints from a hidden frame, without the inline script `printing` uses:
/// web/_headers does not allow inline scripts.
Future<void> printPdf(Uint8List bytes, String name) async {
  final url = web.URL.createObjectURL(web.Blob([bytes.toJS].toJS, web.BlobPropertyBag(type: 'application/pdf')));
  // Phone browsers cannot print a framed PDF; their viewer has its own button.
  if (web.window.navigator.userAgent.contains('Mobile')) return _openTab(url);

  web.document.getElementById(_frameId)?.remove();
  final frame = web.HTMLIFrameElement()..id = _frameId;
  // Firefox prints nothing from a frame that is not displayed.
  frame.style.cssText = 'position:fixed;left:0;top:0;width:1px;height:100px;border:0;opacity:0;pointer-events:none';
  final loaded = Completer<void>();
  void onLoad(web.Event _) {
    if (!loaded.isCompleted) loaded.complete();
  }

  frame.addEventListener('load', onLoad.toJS);
  frame.src = url;
  web.document.body!.append(frame);
  try {
    await loaded.future.timeout(const Duration(seconds: 20));
    // The browser's PDF viewer needs a moment after load.
    await Future<void>.delayed(const Duration(milliseconds: 300));
    frame.contentWindow!
      ..focus()
      ..print();
  } catch (_) {
    _openTab(url);
  }
}

void _openTab(String url) {
  final link = web.HTMLAnchorElement()
    ..href = url
    ..target = '_blank';
  web.document.body!.append(link);
  link
    ..click()
    ..remove();
}
