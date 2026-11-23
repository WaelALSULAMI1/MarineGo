import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';

import '../models/listing_document.dart';

/// Limits for listing documents. The server checks the same rules again (backend/app/routers/documents.py).
abstract final class DocumentLimits {
  /// Matches the server default `MAX_DOCUMENT_BYTES` (5 MB).
  static const maxBytes = 5 * 1024 * 1024;
  static const extensions = ['pdf', 'jpg', 'jpeg', 'png'];
}

enum DocumentFileError { empty, tooLarge, unsupportedType, contentMismatch }

const _extensionTypes = {
  'pdf': 'application/pdf',
  'jpg': 'image/jpeg',
  'jpeg': 'image/jpeg',
  'png': 'image/png',
};

bool _startsWith(Uint8List bytes, List<int> prefix) {
  if (bytes.length < prefix.length) {
    return false;
  }
  for (var index = 0; index < prefix.length; index++) {
    if (bytes[index] != prefix[index]) {
      return false;
    }
  }
  return true;
}

bool _endsWith(List<int> bytes, List<int> suffix) =>
    bytes.length >= suffix.length && _startsWith(Uint8List.fromList(bytes.sublist(bytes.length - suffix.length)), suffix);

/// Recognises PDF, JPEG and PNG from the file's own start and end markers, as the server does.
String? detectDocumentContentType(Uint8List bytes) {
  final tail = bytes.length > 1024 ? bytes.sublist(bytes.length - 1024) : bytes;
  if (_startsWith(bytes, '%PDF-'.codeUnits) && String.fromCharCodes(tail).contains('%%EOF')) {
    return 'application/pdf';
  }
  var end = tail.length;
  while (end > 0 && tail[end - 1] == 0) {
    end--;
  }
  if (_startsWith(bytes, const [0xFF, 0xD8, 0xFF]) && _endsWith(tail.sublist(0, end), const [0xFF, 0xD9])) {
    return 'image/jpeg';
  }
  const pngSignature = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A];
  const pngEnd = [0x49, 0x45, 0x4E, 0x44, 0xAE, 0x42, 0x60, 0x82];
  final hasHeader = bytes.length >= 16 && String.fromCharCodes(bytes.sublist(12, 16)) == 'IHDR';
  if (_startsWith(bytes, pngSignature) && hasHeader && _endsWith(tail, pngEnd)) {
    return 'image/png';
  }
  return null;
}

String _extensionOf(String name) {
  final dot = name.lastIndexOf('.');
  return dot < 0 ? '' : name.substring(dot + 1).toLowerCase();
}

/// Checks a chosen file before it is uploaded. Returns the ready file, or the reason it cannot be sent.
(PickedDocument?, DocumentFileError?) checkDocumentFile(String name, Uint8List bytes) {
  if (bytes.isEmpty) {
    return (null, DocumentFileError.empty);
  }
  if (bytes.length > DocumentLimits.maxBytes) {
    return (null, DocumentFileError.tooLarge);
  }
  final expected = _extensionTypes[_extensionOf(name)];
  if (expected == null) {
    return (null, DocumentFileError.unsupportedType);
  }
  if (detectDocumentContentType(bytes) != expected) {
    return (null, DocumentFileError.contentMismatch);
  }
  return (PickedDocument(name: name, bytes: bytes, contentType: expected), null);
}

/// A file chosen on the device. [size] is read first so a huge file is refused without loading it.
class ChosenFile {
  const ChosenFile({required this.name, required this.size, required this.readBytes});

  final String name;
  final int? size;
  final Future<Uint8List> Function() readBytes;
}

/// Access to the device's files. Tests replace [pick] and [save].
abstract final class DocumentFiles {
  static Future<ChosenFile?> Function() pick = _pick;

  /// Lets the user save a downloaded document; returns false if they cancelled.
  static Future<bool> Function(String fileName, Uint8List bytes, String mimeType) save = _save;

  static Future<ChosenFile?> _pick() async {
    final file = await FilePicker.pickFile(type: FileType.custom, allowedExtensions: DocumentLimits.extensions);
    if (file == null) {
      return null;
    }
    return ChosenFile(name: file.name, size: await file.length(), readBytes: file.readAsBytes);
  }

  static Future<bool> _save(String fileName, Uint8List bytes, String mimeType) async {
    final saved = await FilePicker.saveFile(fileName: fileName, bytes: bytes, mimeType: mimeType);
    return saved != null;
  }
}
