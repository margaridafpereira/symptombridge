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

/// Opens the page in a new tab, which prints itself on load.
bool printHtml(String html) {
  final url = _blobUrl(html, 'text/html');
  final opened = web.window.open(url, '_blank');
  _revokeLater(url);
  return opened != null;
}
