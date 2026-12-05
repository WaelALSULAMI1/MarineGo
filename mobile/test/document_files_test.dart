import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:marinego/l10n/listing_messages.dart';
import 'package:marinego/services/api_client.dart';
import 'package:marinego/services/document_files.dart';

import 'test_helpers.dart';

final pdf = Uint8List.fromList('%PDF-1.7\n1 0 obj << >> endobj\ntrailer << >>\n%%EOF\n'.codeUnits);
final jpeg = Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0, ...List.filled(40, 0x11), 0xFF, 0xD9]);
final png = Uint8List.fromList([
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0, 0, 0, 13, ...'IHDR'.codeUnits, ...List.filled(17, 0), //
  0, 0, 0, 0, ...'IEND'.codeUnits, 0xAE, 0x42, 0x60, 0x82,
]);

void main() {
  group('file checks before upload', () {
    test('accepts real PDF, JPEG and PNG files and detects the type from the content', () {
      expect(checkDocumentFile('licence.pdf', pdf).$1!.contentType, 'application/pdf');
      expect(checkDocumentFile('photo.JPG', jpeg).$1!.contentType, 'image/jpeg');
      expect(checkDocumentFile('scan.jpeg', jpeg).$1!.contentType, 'image/jpeg');
      expect(checkDocumentFile('scan.png', png).$1!.contentType, 'image/png');
    });

    test('rejects empty, oversized, unsupported, renamed and truncated files', () {
      expect(checkDocumentFile('a.pdf', Uint8List(0)).$2, DocumentFileError.empty);
      expect(checkDocumentFile('a.pdf', Uint8List(DocumentLimits.maxBytes + 1)).$2, DocumentFileError.tooLarge);
      expect(checkDocumentFile('setup.exe', pdf).$2, DocumentFileError.unsupportedType);
      expect(checkDocumentFile('notes', pdf).$2, DocumentFileError.unsupportedType);
      expect(checkDocumentFile('photo.pdf', png).$2, DocumentFileError.contentMismatch);
      expect(checkDocumentFile('scan.png', pdf).$2, DocumentFileError.contentMismatch);
      expect(checkDocumentFile('page.pdf', Uint8List.fromList('<html></html>'.codeUnits)).$2,
          DocumentFileError.contentMismatch);
      expect(checkDocumentFile('cut.pdf', Uint8List.sublistView(pdf, 0, pdf.length - 7)).$2,
          DocumentFileError.contentMismatch);
    });

    test('sizes and errors have Arabic and English messages', () {
      expect(formatFileSize(2048, english), '2 KB');
      expect(formatFileSize(1572864, arabic), '1.5 م.ب');
      for (final error in DocumentFileError.values) {
        expect(documentFileErrorText(error, arabic), isNot(documentFileErrorText(error, english)));
      }
      expect(documentFailureText(const ApiException('x', statusCode: 413), arabic), contains('5'));
      expect(documentFailureText(const ApiException('x', statusCode: 415), english), english.documentErrorUnsupported);
      expect(documentFailureText(const ApiException('x', statusCode: 503), english), english.documentErrorStorage);
      expect(documentFailureText(const ApiException('x'), english), english.authErrorNetwork);
    });
  });
}
