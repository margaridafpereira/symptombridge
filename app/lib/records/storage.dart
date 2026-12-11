// Where patient records are kept: the browser's localStorage on the web,
// memory elsewhere (tests). A real deployment would use the institution's
// clinical record system instead.
export 'storage_stub.dart' if (dart.library.js_interop) 'storage_web.dart';
