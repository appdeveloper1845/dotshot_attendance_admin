import 'dart:io';

import 'package:file_saver/file_saver.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

Future<String> saveAndDownloadFile({
  required String fileName,
  required Uint8List bytes,
  required String mimeType,
}) async {
  debugPrint('[UniversalFileSaver] Starting direct download for: $fileName (${bytes.length} bytes)');
  debugPrint('[UniversalFileSaver] Target Platform: ${Platform.operatingSystem}');

  // 1. Try file_saver first (uses native storage/Downloads on Android & Desktop)
  try {
    final mime = mimeType.contains('csv')
        ? MimeType.csv
        : (mimeType.contains('pdf') ? MimeType.pdf : MimeType.other);

    final savedPath = await FileSaver.instance.saveFile(
      name: fileName,
      bytes: bytes,
      mimeType: mime,
    );

    if (savedPath.isNotEmpty) {
      debugPrint('========================================================');
      debugPrint(' [UniversalFileSaver] SUCCESS: File Downloaded Directly');
      debugPrint(' [UniversalFileSaver] File Name : $fileName');
      debugPrint(' [UniversalFileSaver] Saved Path: $savedPath');
      debugPrint('========================================================');
      return savedPath;
    }
  } catch (fsErr) {
    debugPrint('[UniversalFileSaver] FileSaver attempt note: $fsErr');
  }

  // 2. Direct write to user Downloads folder
  try {
    Directory? dir;

    if (Platform.isWindows) {
      dir = await getDownloadsDirectory();
      if (dir == null || !await dir.exists()) {
        final userProfile = Platform.environment['USERPROFILE'];
        if (userProfile != null) {
          final winDownloads = Directory('$userProfile\\Downloads');
          if (await winDownloads.exists()) {
            dir = winDownloads;
          }
        }
      }
      dir ??= await getApplicationDocumentsDirectory();
    } else if (Platform.isMacOS || Platform.isLinux) {
      dir = await getDownloadsDirectory() ??
          await getApplicationDocumentsDirectory();
    } else if (Platform.isAndroid) {
      final androidDownloads = Directory('/storage/emulated/0/Download');
      if (await androidDownloads.exists()) {
        dir = androidDownloads;
      } else {
        dir = await getExternalStorageDirectory() ??
            await getApplicationDocumentsDirectory();
      }
    } else {
      dir = await getApplicationDocumentsDirectory();
    }

    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }

    final filePath = '${dir.path}${Platform.pathSeparator}$fileName';
    final file = File(filePath);
    await file.writeAsBytes(bytes, flush: true);

    debugPrint('========================================================');
    debugPrint(' [UniversalFileSaver] SUCCESS: File Downloaded & Saved');
    debugPrint(' [UniversalFileSaver] File Name : $fileName');
    debugPrint(' [UniversalFileSaver] Saved Path: ${file.path}');
    debugPrint(' [UniversalFileSaver] File Size : ${bytes.length} bytes');
    debugPrint('========================================================');

    return file.path;
  } catch (err, stack) {
    debugPrint('[UniversalFileSaver] Direct save error: $err\n$stack');

    // Fallback: Write to documents directory
    final appDir = await getApplicationDocumentsDirectory();
    final fallbackFile = File('${appDir.path}${Platform.pathSeparator}$fileName');
    await fallbackFile.writeAsBytes(bytes, flush: true);

    debugPrint('========================================================');
    debugPrint(' [UniversalFileSaver] Fallback Saved: ${fallbackFile.path}');
    debugPrint('========================================================');

    return fallbackFile.path;
  }
}
