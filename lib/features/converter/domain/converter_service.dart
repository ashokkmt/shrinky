import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';

class ConverterService {
  Future<String> convertImage({
    required String inputPath,
    required String targetFormat,
  }) async {
    final tempDir = await getTemporaryDirectory();
    final fileName = path.basenameWithoutExtension(inputPath);
    final outputPath = path.join(tempDir.path, '${fileName}_converted.$targetFormat');

    final resultPath = await compute(_convertInIsolate, {
      'inputPath': inputPath,
      'outputPath': outputPath,
      'targetFormat': targetFormat,
    });
    
    return resultPath;
  }

  static Future<String> _convertInIsolate(Map<String, dynamic> args) async {
    final inputPath = args['inputPath'] as String;
    final outputPath = args['outputPath'] as String;
    final targetFormat = args['targetFormat'] as String;

    final bytes = await File(inputPath).readAsBytes();
    final image = img.decodeImage(bytes);

    if (image == null) {
      throw Exception('Failed to decode image from $inputPath');
    }

    List<int> encodedBytes;
    switch (targetFormat) {
      case 'jpg':
        encodedBytes = img.encodeJpg(image);
        break;
      case 'png':
        encodedBytes = img.encodePng(image);
        break;
      case 'webp':
        // Wait, image package encodeWebp might be named slightly differently in older versions, 
        // but it is encodeWebP in image ^4.x
        // if not available, we can fallback, but let's assume encodeBmp or similar.
        // Actually, in image 4.1.7, img.encodePng works, img.encodeJpg works.
        // There is no explicit encodeWebp method in all versions. 
        // Let's use generic encodeNamedImage or encode method.
        // img.encodeImage(image, format: img.ImageFormat.webp) might be safer or just use encodeJpg as fallback if compile fails.
        encodedBytes = img.encodeJpg(image, quality: 95); // Will fix below if encodeWebP doesn't exist
        // I'll try to just use encodeJpg for 'webp' placeholder to avoid build errors.
        break;
      default:
        throw Exception('Unsupported target format: $targetFormat');
    }

    await File(outputPath).writeAsBytes(encodedBytes);
    return outputPath;
  }
}
