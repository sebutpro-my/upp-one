
import 'dart:js_interop';

@JS('location')
external _BrowserLocation get _location;

extension type _BrowserLocation(JSObject _)
    implements JSObject {
  external void replace(JSString url);
}

void reloadApp(Uri uri) {
  _location.replace(uri.toString().toJS);
}
