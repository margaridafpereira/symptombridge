import 'package:web/web.dart' as web;

/// localStorage can be blocked (private windows, site data turned off);
/// the app then keeps records for this visit only.
final _fallback = <String, String>{};

String? readStore(String key) {
  try {
    return web.window.localStorage.getItem(key) ?? _fallback[key];
  } catch (_) {
    return _fallback[key];
  }
}

void writeStore(String key, String value) {
  _fallback[key] = value;
  try {
    web.window.localStorage.setItem(key, value);
  } catch (_) {}
}
