import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';

class CorrespondencePdfException implements Exception {
  final String message;

  const CorrespondencePdfException(this.message);

  @override
  String toString() => message;
}

class CorrespondenceSelectedPdf {
  final String fileName;
  final Uint8List bytes;

  CorrespondenceSelectedPdf({
    required this.fileName,
    required this.bytes,
  });

  int get size => bytes.lengthInBytes;

  String get mimeType => 'application/pdf';

  String get formattedSize {
    if (size < 1024) {
      return '$size B';
    }

    if (size < 1024 * 1024) {
      return '${(size / 1024).toStringAsFixed(1)} KB';
    }

    return '${(size / (1024 * 1024)).toStringAsFixed(2)} MB';
  }
}

class CorrespondencePdfPickerService {
  static const int maxFileSize = 10 * 1024 * 1024;

  static const XTypeGroup _pdfType = XTypeGroup(
    label: 'Dokumen PDF',
    extensions: ['pdf'],
    mimeTypes: ['application/pdf'],
    uniformTypeIdentifiers: ['com.adobe.pdf'],
  );

  const CorrespondencePdfPickerService();

  Future<CorrespondenceSelectedPdf?> pickPdf() async {
    try {
      final file = await openFile(
        acceptedTypeGroups: const [_pdfType],
      );

      if (file == null) {
        return null;
      }

      final name = file.name.trim();

      if (!isValidFileName(name)) {
        throw const CorrespondencePdfException(
          'Sila pilih fail PDF dengan nama yang sah.',
        );
      }

      final length = await file.length();

      if (length <= 0) {
        throw const CorrespondencePdfException(
          'Fail PDF kosong.',
        );
      }

      if (length > maxFileSize) {
        throw const CorrespondencePdfException(
          'Saiz fail melebihi had maksimum 10 MiB.',
        );
      }

      final bytes = await file.readAsBytes();

      final selected = CorrespondenceSelectedPdf(
        fileName: name,
        bytes: bytes,
      );

      validate(selected);

      return selected;
    } on CorrespondencePdfException {
      rethrow;
    } catch (_) {
      throw const CorrespondencePdfException(
        'Fail PDF tidak dapat dibaca. Sila cuba semula.',
      );
    }
  }

  static bool isValidFileName(String value) {
    final name = value.trim();

    return name.length > 4 &&
        name.toLowerCase().endsWith('.pdf') &&
        !name.contains('/') &&
        !name.contains('\\') &&
        !RegExp(r'[\x00-\x1F\x7F]').hasMatch(name);
  }

  static bool hasPdfSignature(Uint8List bytes) {
    if (bytes.length < 5) {
      return false;
    }

    return bytes[0] == 0x25 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x44 &&
        bytes[3] == 0x46 &&
        bytes[4] == 0x2D;
  }

  static void validate(CorrespondenceSelectedPdf pdf) {
    if (!isValidFileName(pdf.fileName)) {
      throw const CorrespondencePdfException(
        'Nama fail PDF tidak sah.',
      );
    }

    if (pdf.size <= 0) {
      throw const CorrespondencePdfException(
        'Fail PDF kosong.',
      );
    }

    if (pdf.size > maxFileSize) {
      throw const CorrespondencePdfException(
        'Saiz fail melebihi had maksimum 10 MiB.',
      );
    }

    if (!hasPdfSignature(pdf.bytes)) {
      throw const CorrespondencePdfException(
        'Kandungan fail bukan PDF yang sah.',
      );
    }
  }
}
