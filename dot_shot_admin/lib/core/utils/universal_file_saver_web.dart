// ignore_for_file: avoid_web_libraries_in_flutter, deprecated_member_use
import 'dart:html' as html;

import 'package:flutter/foundation.dart';

Future<String> saveAndDownloadFile({
  required String fileName,
  required Uint8List bytes,
  required String mimeType,
}) async {
  debugPrint('[UniversalFileSaver Web] Starting browser download for: $fileName (${bytes.length} bytes)');

  final blob = html.Blob([bytes], mimeType);
  final url = html.Url.createObjectUrlFromBlob(blob);
  final anchor = html.document.createElement('a') as html.AnchorElement
    ..href = url
    ..style.display = 'none'
    ..download = fileName;

  html.document.body?.children.add(anchor);
  anchor.click();
  html.document.body?.children.remove(anchor);
  html.Url.revokeObjectUrl(url);

  debugPrint('========================================================');
  debugPrint(' [UniversalFileSaver Web] SUCCESS: Browser Download Triggered');
  debugPrint(' [UniversalFileSaver Web] File Name : $fileName');
  debugPrint(' [UniversalFileSaver Web] Location  : Browser Downloads Folder (e.g. Chrome / Edge Downloads)');
  debugPrint(' [UniversalFileSaver Web] File Size : ${bytes.length} bytes');
  debugPrint('========================================================');

  return 'Browser Downloads Folder ($fileName)';
}
