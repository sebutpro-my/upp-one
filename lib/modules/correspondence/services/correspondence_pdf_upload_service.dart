import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'correspondence_pdf_picker_service.dart';

enum CorrespondenceDocumentKind {
  original,
  attachment,
}

class CorrespondencePdfUploadException implements Exception {
  final String message;
  final int? statusCode;

  const CorrespondencePdfUploadException(
    this.message, {
    this.statusCode,
  });

  @override
  String toString() => message;
}

class CorrespondencePdfUploadResult {
  final String documentId;
  final String correspondenceId;
  final String requestId;
  final String title;
  final String originalFileName;
  final String mimeType;
  final int fileSize;

  const CorrespondencePdfUploadResult({
    required this.documentId,
    required this.correspondenceId,
    required this.requestId,
    required this.title,
    required this.originalFileName,
    required this.mimeType,
    required this.fileSize,
  });
}

class CorrespondencePdfUploadService {
  static const String functionName =
      'upload-correspondence-document';

  final Uri endpoint;
  final String apiKey;
  final String? Function() accessTokenProvider;
  final bool Function() allowsUpload;
  final bool Function() isLiveCorrespondence;

  bool _uploading = false;

  CorrespondencePdfUploadService({
    required this.endpoint,
    required this.apiKey,
    required this.accessTokenProvider,
    required this.allowsUpload,
    required this.isLiveCorrespondence,
  });

  bool get isUploading => _uploading;

  static bool _isUuid(String value) {
    return RegExp(
      r'^[0-9a-fA-F]{8}-'
      r'[0-9a-fA-F]{4}-'
      r'[0-9a-fA-F]{4}-'
      r'[0-9a-fA-F]{4}-'
      r'[0-9a-fA-F]{12}$',
    ).hasMatch(value);
  }

  bool _hasAccess() {
    try {
      return allowsUpload() &&
          isLiveCorrespondence();
    } catch (_) {
      return false;
    }
  }

  String _errorMessage(int statusCode) {
    return switch (statusCode) {
      400 => 'Maklumat dokumen tidak sah.',
      401 => 'Sesi pengguna tidak sah atau telah tamat.',
      403 => 'Muat naik dokumen tidak dibenarkan.',
      404 => 'Rekod surat atau perkhidmatan tidak tersedia.',
      409 => 'Permintaan bercanggah dengan rekod sedia ada.',
      413 => 'Saiz PDF melebihi had dibenarkan.',
      415 => 'Format fail tidak disokong.',
      422 => 'Kandungan PDF tidak dapat disahkan.',
      429 => 'Terlalu banyak permintaan. Cuba semula kemudian.',
      503 => 'Perkhidmatan muat naik belum tersedia.',
      _ => 'Dokumen tidak dapat disahkan sebagai berjaya dimuat naik.',
    };
  }

  Future<CorrespondencePdfUploadResult> upload({
    required String correspondenceId,
    required String requestId,
    required CorrespondenceDocumentKind documentKind,
    required String title,
    required CorrespondenceSelectedPdf pdf,
  }) async {
    if (_uploading) {
      throw const CorrespondencePdfUploadException(
        'Proses muat naik sedang berjalan.',
      );
    }

    if (!_hasAccess()) {
      throw const CorrespondencePdfUploadException(
        'Muat naik tidak dibenarkan untuk rekod atau sesi ini.',
      );
    }

    CorrespondencePdfPickerService.validate(pdf);

    if (!_isUuid(correspondenceId) ||
        !_isUuid(requestId)) {
      throw const CorrespondencePdfUploadException(
        'Identiti rekod atau permintaan tidak sah.',
      );
    }

    final documentTitle = title.trim();

    if (documentTitle.isEmpty) {
      throw const CorrespondencePdfUploadException(
        'Masukkan tajuk dokumen.',
      );
    }

    if (endpoint.scheme != 'https' ||
        endpoint.host.isEmpty ||
        endpoint.userInfo.isNotEmpty ||
        endpoint.hasQuery ||
        endpoint.hasFragment ||
        !endpoint.path.endsWith(
          '/functions/v1/$functionName',
        ) ||
        apiKey.trim().isEmpty) {
      throw const CorrespondencePdfUploadException(
        'Konfigurasi perkhidmatan tidak sah.',
      );
    }

    final token = accessTokenProvider()?.trim();

    if (token == null || token.isEmpty) {
      throw const CorrespondencePdfUploadException(
        'Sesi pengguna tidak tersedia.',
      );
    }

    final metadata = <String, Object>{
      'correspondence_id': correspondenceId,
      'request_id': requestId,
      'document_kind': documentKind.name,
      'title': documentTitle,
      'original_file_name': pdf.fileName,
    };

    final encodedMetadata = Uri.encodeComponent(
      jsonEncode(metadata),
    );

    if (!_hasAccess() ||
        accessTokenProvider()?.trim() != token) {
      throw const CorrespondencePdfUploadException(
        'Akses atau sesi pengguna telah berubah.',
      );
    }

    _uploading = true;

    http.Client? client;

    try {
      client = http.Client();

      final response = await client
          .post(
            endpoint,
            headers: {
              'Authorization': 'Bearer $token',
              'apikey': apiKey,
              'Content-Type': 'application/pdf',
              'Accept': 'application/json',
              'x-document-meta': encodedMetadata,
            },
            body: pdf.bytes,
          )
          .timeout(const Duration(seconds: 90));

      if (!_hasAccess()) {
        throw const CorrespondencePdfUploadException(
          'Akses telah berubah. Status dokumen perlu disemak.',
        );
      }

      if (response.statusCode < 200 ||
          response.statusCode >= 300) {
        throw CorrespondencePdfUploadException(
          _errorMessage(response.statusCode),
          statusCode: response.statusCode,
        );
      }

      final decoded = jsonDecode(
        utf8.decode(response.bodyBytes),
      );

      if (decoded is! Map<String, dynamic> ||
          decoded['success'] != true) {
        throw const CorrespondencePdfUploadException(
          'Respons kejayaan tidak dapat disahkan.',
        );
      }

      final documentId = decoded['document_id'];

      if (documentId is! String ||
          !_isUuid(documentId) ||
          decoded['correspondence_id'] != correspondenceId ||
          decoded['request_id'] != requestId ||
          decoded['title'] is! String ||
          decoded['original_file_name'] != pdf.fileName ||
          decoded['mime_type'] != 'application/pdf' ||
          decoded['file_size'] != pdf.size) {
        throw const CorrespondencePdfUploadException(
          'Maklumat dokumen dalam respons tidak sepadan.',
        );
      }

      return CorrespondencePdfUploadResult(
        documentId: documentId,
        correspondenceId: correspondenceId,
        requestId: requestId,
        title: decoded['title'] as String,
        originalFileName: pdf.fileName,
        mimeType: 'application/pdf',
        fileSize: pdf.size,
      );
    } on CorrespondencePdfUploadException {
      rethrow;
    } on TimeoutException {
      throw const CorrespondencePdfUploadException(
        'Permintaan tamat masa. Status dokumen belum dapat disahkan.',
      );
    } catch (_) {
      throw const CorrespondencePdfUploadException(
        'Sambungan atau respons muat naik tidak dapat disahkan.',
      );
    } finally {
      client?.close();
      _uploading = false;
    }
  }
}
