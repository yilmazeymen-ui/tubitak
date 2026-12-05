import 'dart:js_interop';

@JS('window.open')
external JSAny? _jsWindowOpen(String url, String target, String features);

Future<bool> openExternalUrl(String url) async {
  _jsWindowOpen(url, '_blank', 'noopener,noreferrer');
  return true;
}
