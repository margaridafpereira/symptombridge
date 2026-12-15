// Files in and out of the browser: download a text file, pick one to read,
// and print a page (the print dialog also saves it as PDF). Elsewhere (tests)
// they are recorded in memory.
export 'files_stub.dart' if (dart.library.js_interop) 'files_web.dart';
