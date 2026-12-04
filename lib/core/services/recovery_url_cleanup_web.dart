import 'dart:js_interop';

@JS('window.history.state')
external JSAny? get _historyState;

@JS('window.history.replaceState')
external void _replaceState(
  JSAny? state,
  JSString unused,
  JSString url,
);

void replaceUrl(String path) {
  _replaceState(
    _historyState,
    ''.toJS,
    path.toJS,
  );
}
