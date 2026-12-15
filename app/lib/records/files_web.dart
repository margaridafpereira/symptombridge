import 'dart:async';
import 'dart:js_interop';

import 'package:web/web.dart' as web;

String _blobUrl(String text, String mime) =>
    web.URL.createObjectURL(web.Blob([text.toJS].toJS, web.BlobPropertyBag(type: '$mime;charset=utf-8')));

void _revokeLater(String url) => Timer(const Duration(minutes: 1), () => web.URL.revokeObjectURL(url));

void downloadText(String fileName, String text, {String mime = 'application/json'}) {
  final url = _blobUrl(text, mime);
  web.HTMLAnchorElement()
    ..href = url
    ..download = fileName
    ..click();
  _revokeLater(url);
}

Future<String?> pickTextFile({String accept = '.json,application/json'}) {
  final done = Completer<String?>();
  final input = web.HTMLInputElement()
    ..type = 'file'
    ..accept = accept;
  Future<void> read() async {
    final file = input.files?.item(0);
    if (file == null) {
      if (!done.isCompleted) done.complete(null);
      return;
    }
    try {
      final text = (await file.text().toDart).toDart;
      if (!done.isCompleted) done.complete(text);
    } catch (e) {
      if (!done.isCompleted) done.completeError(e);
    }
  }

  // A JS event listener can't return a Future, so it only starts the read.
  input.addEventListener(
    'change',
    ((web.Event _) {
      read();
    }).toJS,
  );
  input.addEventListener(
    'cancel',
    ((web.Event _) {
      if (!done.isCompleted) done.complete(null);
    }).toJS,
  );
  input.click();
  return done.future;
}

/// Prints the page from a hidden frame: the print dialog opens over the app
/// and closing it leaves the clinician where they were (no new tab to get
/// stuck in, no pop-up to block).
bool printHtml(String html) {
  final frame = web.HTMLIFrameElement()
    ..style.position = 'fixed'
    ..style.width = '0'
    ..style.height = '0'
    ..style.border = '0'
    ..style.right = '0'
    ..style.bottom = '0';
  frame.addEventListener(
    'load',
    ((web.Event _) {
      final w = frame.contentWindow;
      if (w == null) return;
      w.focus();
      w.print();
      // print() blocks until the dialog closes in most browsers; give the
      // others time before removing the frame.
      Timer(const Duration(seconds: 60), () => frame.remove());
    }).toJS,
  );
  frame.srcdoc = html.toJS;
  web.document.body?.append(frame);
  return true;
}
