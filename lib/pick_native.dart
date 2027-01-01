import 'package:flutter/services.dart';

Future<Uint8List?> pickScreenshot() =>
    const MethodChannel('pk.unisync/photo').invokeMethod<Uint8List>('pick');
