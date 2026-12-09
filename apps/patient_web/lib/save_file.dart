import 'dart:typed_data';

import 'save_file_stub.dart' if (dart.library.js_interop) 'save_file_web.dart' as impl;

/// Hands a finished file to the patient: a download in the browser.
typedef SaveFile = Future<void> Function(String fileName, Uint8List bytes, {String mimeType});

/// The browser download, or an error where there is no browser (tests pass their own).
Future<void> saveFile(String fileName, Uint8List bytes, {String mimeType = 'application/pdf'}) =>
    impl.saveFile(fileName, bytes, mimeType: mimeType);

/// A file name the patient's phone will accept: letters, digits, dots, dashes.
String safeFileName(String name) => name.replaceAll(RegExp(r'[^A-Za-z0-9._-]+'), '-').replaceAll(RegExp('-+'), '-');
