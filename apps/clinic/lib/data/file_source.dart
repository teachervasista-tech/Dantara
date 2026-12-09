import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

class PickedFile {
  const PickedFile({required this.name, required this.bytes});
  final String name;
  final Uint8List bytes;
}

enum FileSourceKind { files, camera }

/// Picks a file or takes a photo. Overridden in tests.
typedef PickFile = Future<PickedFile?> Function(FileSourceKind source);

final pickFileProvider = Provider<PickFile>((ref) => _pick);

/// The camera is offered on phones and tablets; the web console uses files.
bool get cameraAvailable => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

Future<PickedFile?> _pick(FileSourceKind source) async {
  if (source == FileSourceKind.camera) {
    final photo = await ImagePicker().pickImage(source: ImageSource.camera, imageQuality: 85, maxWidth: 3000);
    if (photo == null) return null;
    return PickedFile(name: photo.name, bytes: await photo.readAsBytes());
  }
  final files = await FilePicker.pickFiles(
    type: FileType.custom,
    allowedExtensions: const ['jpg', 'jpeg', 'png', 'webp', 'heic', 'pdf', 'dcm', 'stl', 'zip'],
  );
  final f = files.firstOrNull;
  if (f == null) return null;
  return PickedFile(name: f.name, bytes: await f.xFile.readAsBytes());
}
