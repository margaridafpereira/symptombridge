/// What the app last tried to download or print, for tests.
({String name, String text})? lastDownload;
String? lastPrinted;

/// What the next [pickTextFile] returns, for tests.
String? nextPickedFile;

void downloadText(String fileName, String text, {String mime = 'application/json'}) =>
    lastDownload = (name: fileName, text: text);

Future<String?> pickTextFile({String accept = '.json,application/json'}) async {
  final f = nextPickedFile;
  nextPickedFile = null;
  return f;
}

/// Returns false if the page couldn't be opened (a blocked pop-up).
bool printHtml(String html) {
  lastPrinted = html;
  return true;
}
