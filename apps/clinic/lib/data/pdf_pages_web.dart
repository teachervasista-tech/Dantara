import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:flutter/painting.dart';
import 'package:web/web.dart' as web;

import 'pdf_pages.dart';

// `printing` can draw pages on the web too, but it uses eval() and a script
// from unpkg.com, and web/_headers allows neither.

Future<_PdfJs>? _library;

Uri _asset(String path) => Uri.parse(web.document.baseURI).resolve('pdfjs/$path');

Future<_PdfJs> _load() async {
  final lib = _PdfJs._(await importModule('${_asset('pdf.min.mjs')}'.toJS).toDart);
  lib.workerOptions.workerSrc = '${_asset('pdf.worker.min.mjs')}';
  return lib;
}

/// The browser: our own copy of pdf.js, loaded with the first PDF.
Future<PdfPages> openPdf(Uint8List bytes) async {
  final _PdfJs lib;
  try {
    lib = await (_library ??= _load());
  } catch (_) {
    _library = null; // Offline just now: try again with the next PDF.
    rethrow;
  }
  final task = lib.getDocument(
    _DocumentSource(
      // pdf.js takes the buffer over, and the caller still needs its bytes.
      data: Uint8List.fromList(bytes).toJS,
      wasmUrl: '${_asset('wasm/')}',
      standardFontDataUrl: '${_asset('standard_fonts/')}',
    ),
  );
  try {
    final doc = await task.promise.toDart;
    final sizes = <Size>[];
    for (var i = 1; i <= doc.numPages; i++) {
      final view = (await doc.getPage(i).toDart).getViewport(_ViewportOptions(scale: 1));
      sizes.add(Size(view.width, view.height));
    }
    return _WebPdf(task, doc, sizes);
  } catch (_) {
    task.destroy();
    rethrow;
  }
}

class _WebPdf implements PdfPages {
  _WebPdf(this._task, this._doc, this.sizes);
  final _LoadingTask _task;
  final _Document _doc;

  @override
  final List<Size> sizes;

  @override
  Future<Uint8List> page(int index, {required int width}) async {
    final page = await _doc.getPage(index + 1).toDart;
    final viewport = page.getViewport(_ViewportOptions(scale: width / sizes[index].width));
    final canvas = web.HTMLCanvasElement()
      ..width = viewport.width.ceil()
      ..height = viewport.height.ceil();
    await page.render(_RenderOptions(canvas: canvas, viewport: viewport, background: '#ffffff')).promise.toDart;
    final blob = Completer<web.Blob?>();
    canvas.toBlob(((web.Blob? b) => blob.complete(b)).toJS, 'image/png');
    final png = await blob.future;
    if (png == null) throw StateError('The page could not be drawn');
    return (await png.arrayBuffer().toDart).toDart.asUint8List();
  }

  @override
  void close() => _task.destroy();
}

extension type _PdfJs._(JSObject _) implements JSObject {
  @JS('GlobalWorkerOptions')
  external _WorkerOptions get workerOptions;
  external _LoadingTask getDocument(_DocumentSource source);
}

extension type _WorkerOptions._(JSObject _) implements JSObject {
  external set workerSrc(String url);
}

extension type _DocumentSource._(JSObject _) implements JSObject {
  external factory _DocumentSource({JSUint8Array data, String wasmUrl, String standardFontDataUrl});
}

extension type _LoadingTask._(JSObject _) implements JSObject {
  external JSPromise<_Document> get promise;
  external JSPromise<JSAny?> destroy();
}

extension type _Document._(JSObject _) implements JSObject {
  external int get numPages;
  external JSPromise<_Page> getPage(int number);
}

extension type _Page._(JSObject _) implements JSObject {
  external _Viewport getViewport(_ViewportOptions options);
  external _RenderTask render(_RenderOptions options);
}

extension type _ViewportOptions._(JSObject _) implements JSObject {
  external factory _ViewportOptions({double scale});
}

extension type _Viewport._(JSObject _) implements JSObject {
  external double get width;
  external double get height;
}

extension type _RenderOptions._(JSObject _) implements JSObject {
  external factory _RenderOptions({web.HTMLCanvasElement canvas, _Viewport viewport, String background});
}

extension type _RenderTask._(JSObject _) implements JSObject {
  external JSPromise<JSAny?> get promise;
}
