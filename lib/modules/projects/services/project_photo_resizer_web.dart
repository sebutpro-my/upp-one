import 'dart:async';
import 'dart:js_interop';
import 'dart:math';
import 'dart:typed_data';

@JS('Blob')
extension type _Blob._(JSObject _) implements JSObject {
  external factory _Blob(JSArray<JSAny> parts);
  external JSPromise<JSArrayBuffer> arrayBuffer();
}

extension type _ImageBitmap(JSObject _) implements JSObject {
  external int get width;
  external int get height;
  external void close();
}

extension type _Canvas(JSObject _) implements JSObject {
  external set width(int value);
  external set height(int value);
  external _Context? getContext(String type);
  external void toBlob(JSFunction callback, String type, double quality);
}

extension type _Context(JSObject _) implements JSObject {
  external set fillStyle(String value);
  external void fillRect(num x, num y, num width, num height);
  external void drawImage(_ImageBitmap image, num x, num y, num width, num height);
}

@JS('createImageBitmap')
external JSPromise<_ImageBitmap> _createImageBitmap(_Blob blob);

@JS('document.createElement')
external JSObject _createElement(String tag);

const _maxEdge = 1600;

Future<Uint8List> resizeProjectPhoto(Uint8List source) async {
  final bitmap = await _createImageBitmap(_Blob(<JSAny>[source.toJS].toJS))
      .toDart.timeout(const Duration(seconds: 30));
  try {
    final longest = max(bitmap.width, bitmap.height);
    if (longest <= 0) throw StateError('Empty image');
    final scale = min(1.0, _maxEdge / longest);
    final width = max(1, (bitmap.width * scale).round());
    final height = max(1, (bitmap.height * scale).round());
    final canvas = _Canvas(_createElement('canvas'))
      ..width = width
      ..height = height;
    final context = canvas.getContext('2d');
    if (context == null) throw StateError('Canvas unavailable');
    context
      ..fillStyle = '#ffffff'
      ..fillRect(0, 0, width, height)
      ..drawImage(bitmap, 0, 0, width, height);
    final done = Completer<_Blob>();
    canvas.toBlob(((JSObject? blob) {
      if (done.isCompleted) return;
      if (blob == null) {
        done.completeError(StateError('Image encoding failed'));
      } else {
        done.complete(_Blob._(blob));
      }
    }).toJS, 'image/jpeg', 0.8);
    final encoded = await done.future.timeout(const Duration(seconds: 30));
    return (await encoded.arrayBuffer().toDart).toDart.asUint8List();
  } finally {
    bitmap.close();
  }
}
