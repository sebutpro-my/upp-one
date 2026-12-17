
/// =====================================================
/// UPP ONE
/// MODULE 3.4C-1
/// CORRESPONDENCE DOCUMENT DATA MODELS
/// Version: 1.0
/// =====================================================

final RegExp _documentUuidPattern = RegExp(
  r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$',
  caseSensitive: false,
);

final RegExp _controlCharacterPattern = RegExp(
  r'[\x00-\x1F\x7F]',
);

const int correspondenceDocumentMaxFileSize =
    10 * 1024 * 1024;

// =====================================================
// 01. DOCUMENT KIND
// =====================================================

enum CorrespondenceDocumentKind {
  original,
  attachment,
  signedCopy,
  reply,
  deliveryProof,
  other;

  String get code {
    switch (this) {
      case CorrespondenceDocumentKind.original:
        return 'original';

      case CorrespondenceDocumentKind.attachment:
        return 'attachment';

      case CorrespondenceDocumentKind.signedCopy:
        return 'signed_copy';

      case CorrespondenceDocumentKind.reply:
        return 'reply';

      case CorrespondenceDocumentKind.deliveryProof:
        return 'delivery_proof';

      case CorrespondenceDocumentKind.other:
        return 'other';
    }
  }

  String get label {
    switch (this) {
      case CorrespondenceDocumentKind.original:
        return 'Dokumen Asal';

      case CorrespondenceDocumentKind.attachment:
        return 'Lampiran';

      case CorrespondenceDocumentKind.signedCopy:
        return 'Salinan Ditandatangani';

      case CorrespondenceDocumentKind.reply:
        return 'Surat Balasan';

      case CorrespondenceDocumentKind.deliveryProof:
        return 'Bukti Penghantaran';

      case CorrespondenceDocumentKind.other:
        return 'Lain-lain';
    }
  }

  static CorrespondenceDocumentKind fromCode(
    Object? value,
  ) {
    for (final kind in values) {
      if (kind.code == value) {
        return kind;
      }
    }

    throw const FormatException(
      'Invalid document kind',
    );
  }
}

// =====================================================
// 02. DOCUMENT ACCESS LEVEL
// =====================================================

enum CorrespondenceDocumentAccessLevel {
  normal,
  restricted;

  String get code {
    switch (this) {
      case CorrespondenceDocumentAccessLevel.normal:
        return 'normal';

      case CorrespondenceDocumentAccessLevel.restricted:
        return 'restricted';
    }
  }

  String get label {
    switch (this) {
      case CorrespondenceDocumentAccessLevel.normal:
        return 'Biasa';

      case CorrespondenceDocumentAccessLevel.restricted:
        return 'Terhad';
    }
  }

  static CorrespondenceDocumentAccessLevel fromCode(
    Object? value,
  ) {
    for (final level in values) {
      if (level.code == value) {
        return level;
      }
    }

    throw const FormatException(
      'Invalid document access level',
    );
  }
}

// =====================================================
// 03. DOCUMENT ACCESS ACTION
// =====================================================

enum CorrespondenceDocumentAccessAction {
  preview,
  download;

  String get code {
    switch (this) {
      case CorrespondenceDocumentAccessAction.preview:
        return 'preview';

      case CorrespondenceDocumentAccessAction.download:
        return 'download';
    }
  }

  String get label {
    switch (this) {
      case CorrespondenceDocumentAccessAction.preview:
        return 'Lihat PDF';

      case CorrespondenceDocumentAccessAction.download:
        return 'Muat Turun';
    }
  }
}

// =====================================================
// 04. DOCUMENT METADATA MODEL
// =====================================================

class CorrespondenceDocument {
  const CorrespondenceDocument._({
    required this.id,
    required this.correspondenceId,
    required this.documentGroupId,
    required this.documentVersion,
    required this.documentKind,
    required this.title,
    required this.provider,
    required this.accessLevel,
    required this.originalFileName,
    required this.mimeType,
    required this.fileSize,
    required this.createdAt,
    required this.canPreview,
    required this.canDownload,
  });

  final String id;

  final String correspondenceId;

  final String documentGroupId;

  final int documentVersion;

  final CorrespondenceDocumentKind documentKind;

  final String title;

  final String provider;

  final CorrespondenceDocumentAccessLevel accessLevel;

  final String originalFileName;

  final String mimeType;

  final int fileSize;

  final DateTime createdAt;

  final bool canPreview;

  final bool canDownload;

  bool get isRestricted =>
      accessLevel ==
      CorrespondenceDocumentAccessLevel.restricted;

  bool get isSupportedPdf =>
      provider == 'supabase' &&
      mimeType == 'application/pdf';

  String get formattedFileSize {
    if (fileSize < 1024) {
      return '$fileSize B';
    }

    if (fileSize < 1024 * 1024) {
      return '${(fileSize / 1024).toStringAsFixed(1)} KiB';
    }

    return '${(fileSize / (1024 * 1024)).toStringAsFixed(2)} MiB';
  }

  bool allows(
    CorrespondenceDocumentAccessAction action,
  ) {
    if (!isSupportedPdf || !canPreview) {
      return false;
    }

    switch (action) {
      case CorrespondenceDocumentAccessAction.preview:
        return true;

      case CorrespondenceDocumentAccessAction.download:
        return canDownload;
    }
  }

  factory CorrespondenceDocument.fromJson(
    Map<String, dynamic> json,
  ) {
    final id = _requiredUuid(
      json['id'],
    );

    final correspondenceId = _requiredUuid(
      json['correspondence_id'],
    );

    final documentGroupId = _requiredUuid(
      json['document_group_id'],
    );

    final documentVersion = _requiredInteger(
      json['document_version'],
    );

    if (documentVersion < 1) {
      throw const FormatException(
        'Invalid document version',
      );
    }

    final documentKind =
        CorrespondenceDocumentKind.fromCode(
      json['document_kind'],
    );

    final title = _requiredText(
      json['title'],
      maxLength: 500,
    );

    final provider = json['provider'];

    if (provider != 'supabase') {
      throw const FormatException(
        'Unsupported document provider',
      );
    }

    final accessLevel =
        CorrespondenceDocumentAccessLevel.fromCode(
      json['access_level'],
    );

    final originalFileName = _requiredText(
      json['original_file_name'],
      maxLength: 255,
      preserveWhitespace: true,
    );

    if (originalFileName.contains('/') ||
        originalFileName.contains('\\') ||
        !originalFileName.toLowerCase().endsWith('.pdf')) {
      throw const FormatException(
        'Invalid PDF file name',
      );
    }

    final mimeType = json['mime_type'];

    if (mimeType != 'application/pdf') {
      throw const FormatException(
        'Invalid document MIME type',
      );
    }

    final fileSize = _requiredInteger(
      json['file_size'],
    );

    if (fileSize < 1 ||
        fileSize > correspondenceDocumentMaxFileSize) {
      throw const FormatException(
        'Invalid document file size',
      );
    }

    final rawCreatedAt = json['created_at'];

    if (rawCreatedAt is! String) {
      throw const FormatException(
        'Invalid document creation date',
      );
    }

    final createdAt = DateTime.tryParse(
      rawCreatedAt,
    );

    if (createdAt == null) {
      throw const FormatException(
        'Invalid document creation date',
      );
    }

    final canPreview = _requiredBoolean(
      json['can_preview'],
    );

    final canDownload = _requiredBoolean(
      json['can_download'],
    );

    if (canDownload && !canPreview) {
      throw const FormatException(
        'Invalid document permission combination',
      );
    }

    return CorrespondenceDocument._(
      id: id,
      correspondenceId: correspondenceId,
      documentGroupId: documentGroupId,
      documentVersion: documentVersion,
      documentKind: documentKind,
      title: title,
      provider: 'supabase',
      accessLevel: accessLevel,
      originalFileName: originalFileName,
      mimeType: 'application/pdf',
      fileSize: fileSize,
      createdAt: createdAt.toUtc(),
      canPreview: canPreview,
      canDownload: canDownload,
    );
  }
}

// =====================================================
// 05. DOCUMENT LIST RESPONSE
// =====================================================

class CorrespondenceDocumentList {
  CorrespondenceDocumentList._({
    required this.correspondenceId,
    required List<CorrespondenceDocument> documents,
  }) : documents = List.unmodifiable(documents);

  final String correspondenceId;

  final List<CorrespondenceDocument> documents;

  int get count => documents.length;

  bool get isEmpty => documents.isEmpty;

  bool get isNotEmpty => documents.isNotEmpty;

  factory CorrespondenceDocumentList.fromJson(
    Map<String, dynamic> json, {
    required String expectedCorrespondenceId,
  }) {
    if (json['success'] != true) {
      throw const FormatException(
        'Document list request unsuccessful',
      );
    }

    final expectedId = _requiredUuid(
      expectedCorrespondenceId,
    );

    final correspondenceId = _requiredUuid(
      json['correspondence_id'],
    );

    if (correspondenceId != expectedId) {
      throw const FormatException(
        'Document list identity mismatch',
      );
    }

    final rawDocuments = json['documents'];

    if (rawDocuments is! List) {
      throw const FormatException(
        'Invalid document list',
      );
    }

    final documents = <CorrespondenceDocument>[];

    final documentIds = <String>{};

    for (final item in rawDocuments) {
      if (item is! Map<String, dynamic>) {
        throw const FormatException(
          'Invalid document metadata',
        );
      }

      final document =
          CorrespondenceDocument.fromJson(item);

      if (document.correspondenceId != correspondenceId) {
        throw const FormatException(
          'Cross-correspondence document mismatch',
        );
      }

      if (!documentIds.add(document.id)) {
        throw const FormatException(
          'Duplicate document identity',
        );
      }

      if (!document.canPreview) {
        throw const FormatException(
          'Unauthorized document metadata',
        );
      }

      documents.add(document);
    }

    return CorrespondenceDocumentList._(
      correspondenceId: correspondenceId,
      documents: documents,
    );
  }
}

// =====================================================
// 06. TEMPORARY DOCUMENT ACCESS MODEL
// =====================================================

/// A temporary signed URL is a sensitive bearer URL.
///
/// Keep this object in memory only.
/// Never store it in SharedPreferences, local storage,
/// persistent application cache or diagnostic logs.

class CorrespondenceDocumentAccessGrant {
  const CorrespondenceDocumentAccessGrant._({
    required this.correspondenceId,
    required this.documentId,
    required this.action,
    required Uri signedUri,
    required this.expiresAt,
  }) : _signedUri = signedUri;

  final String correspondenceId;

  final String documentId;

  final CorrespondenceDocumentAccessAction action;

  final Uri _signedUri;

  final DateTime expiresAt;

  bool get isExpired =>
      !DateTime.now().toUtc().isBefore(expiresAt);

  Uri? get usableUri {
    if (isExpired) {
      return null;
    }

    return _signedUri;
  }

  factory CorrespondenceDocumentAccessGrant.fromJson(
    Map<String, dynamic> json, {
    required String expectedCorrespondenceId,
    required String expectedDocumentId,
    required CorrespondenceDocumentAccessAction expectedAction,
    required DateTime requestedAt,
    required Uri expectedStorageOrigin,
  }) {
    if (json['success'] != true) {
      throw const FormatException(
        'Document access request unsuccessful',
      );
    }

    final correspondenceId = _requiredUuid(
      json['correspondence_id'],
    );

    final documentId = _requiredUuid(
      json['document_id'],
    );

    if (correspondenceId !=
            _requiredUuid(expectedCorrespondenceId) ||
        documentId != _requiredUuid(expectedDocumentId) ||
        json['action'] != expectedAction.code) {
      throw const FormatException(
        'Document access identity mismatch',
      );
    }

    final expiresIn = _requiredInteger(
      json['expires_in'],
    );

    if (expiresIn < 1 || expiresIn > 60) {
      throw const FormatException(
        'Invalid document access expiry',
      );
    }

    final rawSignedUrl = json['signed_url'];

    if (rawSignedUrl is! String ||
        rawSignedUrl.isEmpty ||
        rawSignedUrl.length > 8192) {
      throw const FormatException(
        'Invalid temporary document URL',
      );
    }

    final signedUri = Uri.tryParse(rawSignedUrl);

    final expectedPath =
        '/storage/v1/object/sign/upp-documents/'
        'correspondence/$correspondenceId/$documentId.pdf';

    if (signedUri == null ||
        signedUri.scheme != 'https' ||
        !signedUri.hasAuthority ||
        signedUri.userInfo.isNotEmpty ||
        signedUri.origin != expectedStorageOrigin.origin ||
        signedUri.path != expectedPath ||
        signedUri.hasFragment ||
        (signedUri.queryParameters['token'] ?? '').isEmpty) {
      throw const FormatException(
        'Untrusted temporary document URL',
      );
    }

    // Start the local expiry window at request time.
    // This conservatively accounts for network latency.

    final expiresAt = requestedAt.toUtc().add(
      Duration(seconds: expiresIn),
    );

    if (!DateTime.now().toUtc().isBefore(expiresAt)) {
      throw const FormatException(
        'Temporary document access expired',
      );
    }

    return CorrespondenceDocumentAccessGrant._(
      correspondenceId: correspondenceId,
      documentId: documentId,
      action: expectedAction,
      signedUri: signedUri,
      expiresAt: expiresAt,
    );
  }

  @override
  String toString() {
    return 'CorrespondenceDocumentAccessGrant(redacted)';
  }
}

// =====================================================
// 07. STRICT DATA VALIDATION HELPERS
// =====================================================

String _requiredUuid(Object? value) {
  if (value is! String ||
      !_documentUuidPattern.hasMatch(value)) {
    throw const FormatException(
      'Invalid document UUID',
    );
  }

  return value.toLowerCase();
}

String _requiredText(
  Object? value, {
  required int maxLength,
  bool preserveWhitespace = false,
}) {
  if (value is! String ||
      value.trim().isEmpty ||
      value.runes.length > maxLength ||
      _controlCharacterPattern.hasMatch(value)) {
    throw const FormatException(
      'Invalid document text',
    );
  }

  return preserveWhitespace ? value : value.trim();
}

int _requiredInteger(Object? value) {
  if (value is! int) {
    throw const FormatException(
      'Invalid document integer',
    );
  }

  return value;
}

bool _requiredBoolean(Object? value) {
  if (value is! bool) {
    throw const FormatException(
      'Invalid document boolean',
    );
  }

  return value;
}
