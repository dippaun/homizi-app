import 'package:web/web.dart' as web;

void reloadAppAfterSignOut() {
  final base = web.document.baseURI;
  web.window.location.replace(base.isEmpty ? '/' : base);
}
