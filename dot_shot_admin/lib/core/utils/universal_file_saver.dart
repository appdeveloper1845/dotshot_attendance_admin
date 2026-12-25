import 'dart:typed_data';

import 'universal_file_saver_io.dart'
    if (dart.library.html) 'universal_file_saver_web.dart' as platform_saver;

/// Cross-platform universal file saver and downloader.
/// - Web: Downloads directly in the browser via Blob & <a> click.
/// - Windows / Desktop: Saves to Downloads folder / file_saver.
/// - Android / iOS: Saves to device Downloads and launches system Share/Save sheet.
class UniversalFileSaver {
  UniversalFileSaver._();

  static Future<String> saveFile({
    required String fileName,
    required Uint8List bytes,
    required String mimeType,
  }) async {
    return platform_saver.saveAndDownloadFile(
      fileName: fileName,
      bytes: bytes,
      mimeType: mimeType,
    );
  }
}
