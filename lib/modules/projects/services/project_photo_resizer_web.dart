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

extension type _ImageElement(JSObject _) implements JSObject {
  external set src(String value);
  external int get naturalWidth;
  external int get naturalHeight;
  external JSPromise<JSAny?> decode();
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
  external void drawImage(JSObject image, num x, num y, num width, num height);
}

@JS('createImageBitmap')
external JSPromise<_ImageBitmap> _createImageBitmap(_Blob blob);

@JS('URL.createObjectURL')
external String _createObjectUrl(_Blob blob);

@JS('URL.revokeObjectURL')
external void _revokeObjectUrl(String url);

@JS('document.createElement')
external JSObject _createElement(String tag);

const _maxEdge = 1600;

Future<Uint8List> resizeProjectPhoto(Uint8List source) async {
  final blob = _Blob(<JSAny>[source.toJS].toJS);
  final _ImageBitmap bitmap;
  try {
    bitmap = await _createImageBitmap(blob)
        .toDart.timeout(const Duration(seconds: 30));
  } catch (_) {
    // Safari may refuse a bitmap of a large camera photo; its <img> decoder
    // accepts the same file.
    return _resizeWithElement(blob);
  }
  try {
    return await _encode(bitmap, bitmap.width, bitmap.height);
  } finally {
    bitmap.close();
  }
}

Future<Uint8List> _resizeWithElement(_Blob blob) async {
  final url = _createObjectUrl(blob);
  try {
    final image = _ImageElement(_createElement('img'))..src = url;
    await image.decode().toDart.timeout(const Duration(seconds: 30));
    return await _encode(image, image.naturalWidth, image.naturalHeight);
  } finally {
    _revokeObjectUrl(url);
  }
}

Future<Uint8List> _encode(
    JSObject image, int sourceWidth, int sourceHeight) async {
  final longest = max(sourceWidth, sourceHeight);
  if (longest <= 0) throw StateError('Empty image');
  final scale = min(1.0, _maxEdge / longest);
  final width = max(1, (sourceWidth * scale).round());
  final height = max(1, (sourceHeight * scale).round());
  final canvas = _Canvas(_createElement('canvas'))
    ..width = width
    ..height = height;
  final context = canvas.getContext('2d');
  if (context == null) throw StateError('Canvas unavailable');
  context
    ..fillStyle = '#ffffff'
    ..fillRect(0, 0, width, height)
    ..drawImage(image, 0, 0, width, height);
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
}
