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
      default:
        throw Exception('Unsupported target format: $targetFormat');
    }

    await File(outputPath).writeAsBytes(encodedBytes);
    return outputPath;
  }
}
