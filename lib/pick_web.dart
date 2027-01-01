import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

Future<Uint8List?> pickScreenshot() async {
  final picker = web.HTMLInputElement()
    ..type = 'file'
    ..accept = 'image/png,image/jpeg';
  final result = Completer<web.File?>();
  picker.onChange.first.then((_) => result.complete(picker.files?.item(0)));
  picker.addEventListener(
    'cancel',
    ((web.Event _) => result.complete(null)).toJS,
  );
  picker.click();
  final file = await result.future;
  if (file == null) return null;
  if (file.size > 5 * 1024 * 1024) {
    throw const FormatException('Choose a PNG or JPEG up to 5 MB.');
  }
  final buffer = await file.arrayBuffer().toDart;
  return buffer.toDart.asUint8List();
}
