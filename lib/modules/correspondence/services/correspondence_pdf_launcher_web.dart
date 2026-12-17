
import 'dart:js_interop';

import 'package:upp_one/modules/correspondence/models/correspondence_document.dart';

// =====================================================
// UPP ONE
// MODULE 3.4D-2
// SECURE PDF BROWSER LAUNCHER
// Smart Development Protocol V1.2
// =====================================================

// =====================================================
// 01. BROWSER INTEROP
// =====================================================

@JS('window.open')
external _BrowserWindow? _openBrowserWindow(
  JSString url,
  JSString target,
);

extension type _BrowserWindow(JSObject _)
    implements JSObject {
  external JSBoolean get closed;

  external set opener(JSAny? value);

  external _BrowserLocation get location;

  external void close();
}

extension type _BrowserLocation(JSObject _)
    implements JSObject {
  external void replace(JSString url);
}

// =====================================================
// 02. PDF BROWSER LAUNCHER
// =====================================================

class CorrespondencePdfLauncher {
  const CorrespondencePdfLauncher();

  static final RegExp _uuidPattern = RegExp(
    r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$',
    caseSensitive: false,
  );

  bool get isSupported => true;

  // Must be called synchronously from a direct
  // user interaction, before any asynchronous work.

  CorrespondencePdfLaunchTicket? prepare({
    required String correspondenceId,
    required String documentId,
    required CorrespondenceDocumentAccessAction action,
  }) {
    if (!_uuidPattern.hasMatch(correspondenceId) ||
        !_uuidPattern.hasMatch(documentId)) {
      return null;
    }

    _BrowserWindow? browserWindow;

    try {
      browserWindow = _openBrowserWindow(
        'about:blank'.toJS,
        '_blank'.toJS,
      );

      if (browserWindow == null ||
          browserWindow.closed.toDart) {
        return null;
      }

      // Prevent the opened page from accessing
      // the originating UPP ONE window.

      browserWindow.opener = null;

      return CorrespondencePdfLaunchTicket._(
        browserWindow,
        correspondenceId.toLowerCase(),
        documentId.toLowerCase(),
        action,
      );
    } catch (_) {
      if (browserWindow != null) {
        try {
          browserWindow.close();
        } catch (_) {
          // Browser restrictions may prevent closing.
        }
      }

      return null;
    }
  }
}

// =====================================================
// 03. SINGLE-USE BROWSER LAUNCH TICKET
// =====================================================

class CorrespondencePdfLaunchTicket {
  CorrespondencePdfLaunchTicket._(
    this._browserWindow,
    this._correspondenceId,
    this._documentId,
    this._action,
  );

  _BrowserWindow? _browserWindow;

  final String _correspondenceId;

  final String _documentId;

  final CorrespondenceDocumentAccessAction _action;

  bool _finished = false;

  bool get isPending {
    final browserWindow = _browserWindow;

    if (_finished || browserWindow == null) {
      return false;
    }

    try {
      return !browserWindow.closed.toDart;
    } catch (_) {
      return false;
    }
  }

  // ===================================================
  // 04. OPEN AUTHORIZED DOCUMENT
  // ===================================================

  bool open({
    required CorrespondenceDocumentAccessGrant grant,
    required bool Function() isContextActive,
  }) {
    if (!isPending) {
      cancel();

      return false;
    }

    try {
      // Never use a grant belonging to another
      // correspondence, document or action.

      if (!isContextActive() ||
          grant.correspondenceId != _correspondenceId ||
          grant.documentId != _documentId ||
          grant.action != _action ||
          grant.isExpired) {
        cancel();

        return false;
      }

      final uri = grant.usableUri;

      if (uri == null ||
          !_isTrustedUri(uri)) {
        cancel();

        return false;
      }

      final browserWindow = _browserWindow;

      if (browserWindow == null ||
          browserWindow.closed.toDart) {
        cancel();

        return false;
      }

      // Final context and expiry validation.

      if (!isContextActive() ||
          grant.isExpired) {
        cancel();

        return false;
      }

      // Consume the ticket before navigation.
      // A ticket can never be reused.

      _finished = true;

      browserWindow.location.replace(
        uri.toString().toJS,
      );

      _browserWindow = null;

      return true;
    } catch (_) {
      cancel();

      return false;
    }
  }

  // ===================================================
  // 05. TRUSTED SIGNED URL VALIDATION
  // ===================================================

  bool _isTrustedUri(Uri uri) {
    const expectedHost =
        'cygghggbaeeasvdwpplf.supabase.co';

    final expectedPath =
        '/storage/v1/object/sign/upp-documents/'
        'correspondence/$_correspondenceId/'
        '$_documentId.pdf';

    if (uri.scheme != 'https' ||
        !uri.hasAuthority ||
        uri.host != expectedHost ||
        uri.port != 443 ||
        uri.userInfo.isNotEmpty ||
        uri.hasFragment ||
        uri.path != expectedPath) {
      return false;
    }

    final tokens =
        uri.queryParametersAll['token'];

    if (tokens == null ||
        tokens.length != 1 ||
        tokens.single.isEmpty) {
      return false;
    }

    final allowedParameters = <String>{
      'token',
      'download',
    };

    for (final entry
        in uri.queryParametersAll.entries) {
      if (!allowedParameters.contains(entry.key) ||
          entry.value.length != 1) {
        return false;
      }
    }

    if (_action ==
            CorrespondenceDocumentAccessAction.preview &&
        uri.queryParameters.containsKey('download')) {
      return false;
    }

    if (_action ==
            CorrespondenceDocumentAccessAction.download &&
        !uri.queryParameters.containsKey('download')) {
      return false;
    }

    return true;
  }

  // ===================================================
  // 06. CANCEL PENDING BROWSER WINDOW
  // ===================================================

  void cancel() {
    final browserWindow = _browserWindow;

    _browserWindow = null;

    _finished = true;

    if (browserWindow == null) {
      return;
    }

    try {
      if (!browserWindow.closed.toDart) {
        browserWindow.close();
      }
    } catch (_) {
      // Never expose browser errors or signed URLs.
    }
  }

  @override
  String toString() {
    return 'CorrespondencePdfLaunchTicket(redacted)';
  }
}
