import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:marinego/l10n/listing_messages.dart';
import 'package:marinego/models/listing_document.dart';
import 'package:marinego/screens/owner_dashboard_screen.dart';
import 'package:marinego/services/api_client.dart';
import 'package:marinego/services/document_files.dart';
import 'package:marinego/widgets/language_button.dart';
import 'package:marinego/widgets/listing_documents_section.dart';
import 'package:material_ui/material_ui.dart';

import 'test_helpers.dart';

final pdf = Uint8List.fromList('%PDF-1.7\n1 0 obj << >> endobj\ntrailer << >>\n%%EOF\n'.codeUnits);
final jpeg = Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0, ...List.filled(40, 0x11), 0xFF, 0xD9]);
final png = Uint8List.fromList([
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0, 0, 0, 13, ...'IHDR'.codeUnits, ...List.filled(17, 0), //
  0, 0, 0, 0, ...'IEND'.codeUnits, 0xAE, 0x42, 0x60, 0x82,
]);

/// Replaces the device file picker and save dialog for one test.
class FakeFiles {
  FakeFiles() {
    final pick = DocumentFiles.pick;
    final save = DocumentFiles.save;
    addTearDown(() {
      DocumentFiles.pick = pick;
      DocumentFiles.save = save;
    });
    DocumentFiles.pick = () async => next;
    DocumentFiles.save = (name, bytes, type) async {
      saved.add((name, bytes, type));
      return true;
    };
  }

  ChosenFile? next;
  final saved = <(String, Uint8List, String)>[];

  void choose(String name, Uint8List bytes) {
    next = ChosenFile(name: name, size: bytes.length, readBytes: () async => bytes);
  }
}

Finder inDialog(String text) => find.descendant(of: find.byType(AlertDialog), matching: find.text(text));

Future<void> tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

/// Opens the owner listing page for [listing] through the dashboard, like a real owner would.
Future<FakeBackend> openListing(
  WidgetTester tester,
  Map<String, dynamic> listing, {
  Map<String, Map<String, dynamic>> documents = const {},
  Size size = const Size(800, 3200),
  bool english = false,
}) async {
  final backend = FakeBackend(profile: profileJson(role: 'boat_owner'))..ownerListings.add(listing);
  backend.listingDocuments[listing['id'] as int] = {...documents};
  for (final type in documents.keys) {
    backend.documentFiles['${listing['id']}/$type'] = pdf;
  }
  await pumpApp(tester, size: size, apiClient: backend.client, authService: FakeAuthService(signedIn: true));
  if (english) {
    await tap(tester, find.byType(LanguageButton).first);
  }
  final l10n = english ? englishL10n : arabic;
  await tap(tester, find.byTooltip(l10n.ownerDashboardTitle));
  await tap(tester, find.byType(OwnerListingCard).first);
  return backend;
}

final englishL10n = english;

Map<String, dynamic> draftMissing(List<String> missing) => ownerListingJson(missingDocuments: missing);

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
      const locked = ApiException('x', statusCode: 409, detail: documentsLockedDetail);
      expect(documentFailureText(locked, english), english.documentsLockedNotice);
      expect(documentFailureText(const ApiException('x', statusCode: 413), arabic), contains('5'));
      expect(documentFailureText(const ApiException('x', statusCode: 415), english), english.documentErrorUnsupported);
      expect(documentFailureText(const ApiException('x', statusCode: 503), english), english.documentErrorStorage);
      expect(documentFailureText(const ApiException('x'), english), english.authErrorNetwork);
    });
  });

  group('document API requests', () {
    test('upload the raw file with its type, encoded name, expiry date and token', () async {
      final requests = <http.Request>[];
      final client = ApiClient(
        baseUrl: testBaseUrl,
        httpClient: MockClient((request) async {
          requests.add(request);
          return jsonResponse(documentJson(type: 'captain_license'), 201);
        }),
      );
      final file = PickedDocument(name: 'رخصة القبطان.pdf', bytes: pdf, contentType: 'application/pdf');

      final document = await client.uploadDocument('token-1', 7, DocumentType.captainLicense, file,
          expiryDate: DateTime(2027, 3, 31));

      final request = requests.single;
      expect(request.method, 'PUT');
      expect(request.url.path, '/owner/listings/7/documents/captain_license');
      expect(request.url.queryParameters, {'expiry_date': '2027-03-31'});
      expect(request.headers['Authorization'], 'Bearer token-1');
      expect(request.headers['Content-Type'], 'application/pdf');
      expect(Uri.decodeComponent(request.headers['X-Document-Name']!), 'رخصة القبطان.pdf');
      expect(request.bodyBytes, pdf);
      expect(document.type, DocumentType.captainLicense);
      expect(document.status, DocumentReviewStatus.pendingReview);
    });

    test('download returns the bytes and errors keep the status and detail', () async {
      final client = ApiClient(
        baseUrl: testBaseUrl,
        httpClient: MockClient((request) async => request.url.path.endsWith('/file')
            ? http.Response.bytes(png, 200, headers: {'content-type': 'image/png'})
            : jsonResponse({'detail': documentsLockedDetail}, 409)),
      );

      expect(await client.downloadDocument('t', 1, DocumentType.boatLicense), png);
      await expectLater(
        client.deleteDocument('t', 1, DocumentType.boatLicense),
        throwsA(isA<ApiException>().having((error) => error.detail, 'detail', documentsLockedDetail)),
      );
    });
  });

  group('documents on the listing page', () {
    testWidgets('a new draft lists every required document and cannot be submitted yet', (tester) async {
      await openListing(tester, draftMissing(allDocumentTypes));

      expect(find.text(arabic.documentsTitle), findsOneWidget);
      expect(find.text(arabic.documentsReviewNote), findsOneWidget);
      for (final type in DocumentType.values) {
        expect(find.text(type.label(arabic)), findsOneWidget);
      }
      expect(find.text(arabic.documentNotUploaded), findsNWidgets(4));
      expect(find.text(arabic.actionSubmit), findsNothing);
      expect(find.textContaining(arabic.documentCaptainLicense), findsWidgets);
    });

    testWidgets('uploading the last missing document allows submitting for review', (tester) async {
      final files = FakeFiles()..choose('تسجيل القارب.png', png);
      final backend = await openListing(
        tester,
        draftMissing(['boat_registration']),
        documents: {
          for (final type in ['owner_id', 'captain_license', 'boat_license']) type: documentJson(type: type),
        },
      );
      expect(find.text(arabic.actionSubmit), findsNothing);

      await tap(tester, find.text(arabic.documentUpload));
      expect(find.text('تسجيل القارب.png'), findsOneWidget);
      await tap(tester, inDialog(arabic.documentUpload));

      final (type, headers, query) = backend.documentUploads.single;
      expect(type, 'boat_registration');
      expect(headers['Content-Type'], 'image/png');
      expect(query, isEmpty);
      expect(backend.documentFiles['1/boat_registration'], png);
      expect(find.text(arabic.documentUploaded), findsOneWidget);
      expect(find.text('تسجيل القارب.png'), findsOneWidget);
      expect(find.text(arabic.documentStatusPendingReview), findsNWidgets(4));
      expect(find.text(arabic.actionSubmit), findsOneWidget);
      expect(files.saved, isEmpty);
    });

    testWidgets('an expiry date can be added when uploading', (tester) async {
      FakeFiles().choose('licence.pdf', pdf);
      final backend = await openListing(tester, draftMissing(allDocumentTypes));

      await tap(tester, find.text(arabic.documentUpload).at(1));
      await tap(tester, find.text(arabic.documentChooseExpiry));
      final ok = MaterialLocalizations.of(tester.element(find.byType(DatePickerDialog))).okButtonLabel;
      await tap(tester, find.text(ok));
      await tap(tester, inDialog(arabic.documentUpload));

      final today = DateUtils.dateOnly(DateTime.now());
      final (type, _, query) = backend.documentUploads.single;
      expect(type, 'captain_license');
      expect(query['expiry_date'], formatApiDate(today.add(const Duration(days: 365))));
    });

    testWidgets('invalid files are explained and never sent', (tester) async {
      final files = FakeFiles();
      final backend = await openListing(tester, draftMissing(allDocumentTypes));

      files.choose('photo.pdf', png);
      await tap(tester, find.text(arabic.documentUpload).first);
      expect(find.text(arabic.documentErrorContentMismatch), findsOneWidget);

      files.choose('setup.exe', pdf);
      await tap(tester, find.text(arabic.documentUpload).first);
      expect(find.text(arabic.documentErrorUnsupported), findsOneWidget);

      files.next = ChosenFile(
        name: 'huge.pdf',
        size: DocumentLimits.maxBytes + 1,
        readBytes: () => throw StateError('a file over the limit must not be read'),
      );
      await tap(tester, find.text(arabic.documentUpload).first);
      expect(find.text(arabic.documentErrorTooLarge(5)), findsOneWidget);

      expect(backend.documentUploads, isEmpty);
      expect(find.byType(AlertDialog), findsNothing);
    });

    testWidgets('cancelling the picker or the dialog uploads nothing', (tester) async {
      final files = FakeFiles();
      final backend = await openListing(tester, draftMissing(allDocumentTypes));

      await tap(tester, find.text(arabic.documentUpload).first);
      files.choose('licence.pdf', pdf);
      await tap(tester, find.text(arabic.documentUpload).first);
      await tap(tester, inDialog(arabic.cancel));

      expect(backend.documentUploads, isEmpty);
    });

    testWidgets('a server refusal is shown in the selected language', (tester) async {
      FakeFiles().choose('licence.pdf', pdf);
      final backend = await openListing(tester, draftMissing(allDocumentTypes), english: true);
      backend.changeStatus = 413;

      await tap(tester, find.text(english.documentUpload).first);
      await tap(tester, inDialog(english.documentUpload));

      expect(find.text(english.documentErrorTooLarge(5)), findsOneWidget);
      expect(find.text(english.documentNotUploaded), findsNWidgets(4));
    });

    testWidgets('replacing asks for confirmation of a new review and keeps one document', (tester) async {
      FakeFiles().choose('new scan.jpg', jpeg);
      final backend = await openListing(
        tester,
        ownerListingJson(status: 'rejected', missingDocuments: ['owner_id']),
        documents: {'owner_id': documentJson(status: 'rejected')},
      );
      expect(find.text(arabic.documentStatusRejected), findsOneWidget);

      await tap(tester, find.text(arabic.documentReplace));
      expect(find.text(arabic.documentReplaceNote), findsOneWidget);
      await tap(tester, inDialog(arabic.documentReplace));

      expect(backend.listingDocuments[1]!.keys, ['owner_id']);
      expect(backend.listingDocuments[1]!['owner_id']!['validation_status'], 'pending_review');
      expect(find.text(arabic.documentReplaced), findsOneWidget);
      expect(find.text(arabic.actionSubmit), findsOneWidget);
    });

    testWidgets('deleting asks first and makes the document missing again', (tester) async {
      final backend = await openListing(
        tester,
        draftMissing(['captain_license', 'boat_license', 'boat_registration']),
        documents: {'owner_id': documentJson()},
      );

      await tap(tester, find.text(arabic.documentDelete));
      await tap(tester, inDialog(arabic.cancel));
      expect(backend.listingDocuments[1], contains('owner_id'));

      await tap(tester, find.text(arabic.documentDelete));
      await tap(tester, inDialog(arabic.documentDelete));

      expect(backend.listingDocuments[1], isEmpty);
      expect(find.text(arabic.documentDeleted), findsOneWidget);
      expect(find.text(arabic.documentNotUploaded), findsNWidgets(4));
    });

    testWidgets('a document is downloaded through the authorised request and saved', (tester) async {
      final files = FakeFiles();
      final backend = await openListing(tester, draftMissing([]), documents: {
        for (final type in allDocumentTypes) type: documentJson(type: type, fileName: '$type.pdf'),
      });

      expect(find.text(arabic.documentView), findsNothing, reason: 'PDFs are downloaded, not previewed');
      await tap(tester, find.text(arabic.documentDownload).at(2));

      expect(backend.listingRequests.last, 'GET /owner/listings/1/documents/boat_license/file');
      final (name, bytes, type) = files.saved.single;
      expect((name, type), ('boat_license.pdf', 'application/pdf'));
      expect(bytes, pdf);
      expect(find.text(arabic.documentSaved), findsOneWidget);
    });

    testWidgets('images can be viewed in the app; PDFs only downloaded', (tester) async {
      final backend = await openListing(tester, draftMissing(['captain_license', 'boat_license', 'boat_registration']),
          documents: {'owner_id': documentJson(contentType: 'image/png', fileName: 'id.png')});
      backend.documentFiles['1/owner_id'] = png;

      await tap(tester, find.text(arabic.documentView));

      expect(find.byType(Dialog), findsOneWidget);
      expect(find.descendant(of: find.byType(Dialog), matching: find.byType(Image)), findsOneWidget);
      // The test PNG has valid markers but no real pixels, so the preview falls back to a message.
      expect(find.text(arabic.documentPreviewUnavailable), findsOneWidget);
    });

    testWidgets('documents are locked while the listing is under review', (tester) async {
      await openListing(
        tester,
        ownerListingJson(status: 'pending_review'),
        documents: {for (final type in allDocumentTypes) type: documentJson(type: type)},
      );

      expect(find.text(arabic.documentsLockedNotice), findsOneWidget);
      expect(find.text(arabic.documentUpload), findsNothing);
      expect(find.text(arabic.documentReplace), findsNothing);
      expect(find.text(arabic.documentDelete), findsNothing);
      expect(find.text(arabic.documentDownload), findsNWidgets(4));
    });

    testWidgets('repeated taps while uploading send one upload', (tester) async {
      FakeFiles().choose('licence.pdf', pdf);
      final backend = await openListing(tester, draftMissing(allDocumentTypes));
      backend.responseGate = Completer<void>();

      await tap(tester, find.text(arabic.documentUpload).first);
      await tester.tap(inDialog(arabic.documentUpload));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byType(LinearProgressIndicator), findsOneWidget);
      await tester.tap(find.text(arabic.documentUpload).first, warnIfMissed: false);
      await tester.pump();
      backend.responseGate!.complete();
      await tester.pumpAndSettle();

      expect(backend.documentUploads, hasLength(1));
      expect(find.byType(AlertDialog), findsNothing);
    });

    for (final language in ['ar', 'en']) {
      testWidgets('the documents section fits a narrow phone ($language)', (tester) async {
        await openListing(
          tester,
          ownerListingJson(status: 'rejected', missingDocuments: ['boat_license']),
          documents: {
            'owner_id': documentJson(fileName: 'هوية مالك القارب الرسمية المصورة بجودة عالية جدًا.pdf'),
            'boat_license': documentJson(type: 'boat_license', status: 'rejected', expiryDate: '2027-01-31'),
          },
          size: const Size(320, 3400),
          english: language == 'en',
        );

        expect(tester.takeException(), isNull);
        expect(find.byType(ListingDocumentsSection), findsOneWidget);
        expect(Directionality.of(tester.element(find.byType(ListingDocumentsSection))),
            language == 'en' ? TextDirection.ltr : TextDirection.rtl);
      });
    }
  });
}
