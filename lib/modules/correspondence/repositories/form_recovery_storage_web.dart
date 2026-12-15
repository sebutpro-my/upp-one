import 'dart:js_interop';

@JS('sessionStorage')
external _BrowserSessionStorage get _storage;

extension type _BrowserSessionStorage(JSObject _) implements JSObject {
  external JSString? getItem(JSString key);
  external void setItem(JSString key, JSString value);
  external void removeItem(JSString key);
}

String? readRecoveryValue(String key) => _storage.getItem(key.toJS)?.toDart;

bool writeRecoveryValue(String key, String value) {
  _storage.setItem(key.toJS, value.toJS);
  return true;
}

void removeRecoveryValue(String key) => _storage.removeItem(key.toJS);
