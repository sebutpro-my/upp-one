import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';

@JS('Blob')
extension type _Blob._(JSObject _) implements JSObject {
  external factory _Blob(JSArray<JSAny> parts, _BlobOptions options);
}

extension type _BlobOptions._(JSObject _) implements JSObject {
  external factory _BlobOptions({String type});
}

extension type _Anchor(JSObject _) implements JSObject {
  external set href(String value);
  external set download(String value);
  external void click();
  external void remove();
}

extension type _Window(JSObject _) implements JSObject {
  external _Document get document;
  external void focus();
  external void print();
}

extension type _Document(JSObject _) implements JSObject {
  external void open();
  external void write(String html);
  external void close();
}

@JS('URL.createObjectURL')
external String _createObjectUrl(_Blob blob);

@JS('URL.revokeObjectURL')
external void _revokeObjectUrl(String url);

@JS('document.createElement')
external _Anchor _createElement(String tag);

@JS('document.body.appendChild')
external void _append(JSObject node);

@JS('window.open')
external _Window? _open(String url, String target);

void saveReportFile(String name, Uint8List bytes) {
  final url = _createObjectUrl(_Blob(<JSAny>[bytes.toJS].toJS, _BlobOptions(
      type: 'application/'
          'vnd.openxmlformats-officedocument.spreadsheetml.sheet')));
  final anchor = _createElement('a')
    ..href = url
    ..download = name;
  _append(anchor);
  anchor
    ..click()
    ..remove();
  // Safari reads the blob after the click returns.
  Timer(const Duration(minutes: 1), () => _revokeObjectUrl(url));
}

/// Opens the print page. False when the browser blocked the new tab.
bool printReportPage(String html) {
  final page = _open('', '_blank');
  if (page == null) return false;
  page.document
    ..open()
    ..write(html)
    ..close();
  page.focus();
  Timer(const Duration(milliseconds: 500), () => page.print());
  return true;
}
