import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';

class CompressorService {
  Future<String> compressWithQuality(String inputPath, int quality) async {
    final ext = path.extension(inputPath).toLowerCase().replaceAll('.', '');
    final targetExt = (ext == 'jpeg' || ext == 'jpg') ? 'jpg' : ext;

    final tempDir = await getTemporaryDirectory();
    final fileName = path.basenameWithoutExtension(inputPath);
    final outputPath = path.join(tempDir.path, '${fileName}_q$quality.$targetExt');

    final resultPath = await compute(_compressInIsolate, {
      'inputPath': inputPath,
      'outputPath': outputPath,
      'quality': quality,
      'ext': targetExt,
    });
    
    return resultPath;
  }

  Future<String> optimizePng(String inputPath) async {
    final tempDir = await getTemporaryDirectory();
    final fileName = path.basenameWithoutExtension(inputPath);
    final outputPath = path.join(tempDir.path, '${fileName}_optimized.png');

    final resultPath = await compute(_optimizePngInIsolate, {
      'inputPath': inputPath,
      'outputPath': outputPath,
    });
    
    return resultPath;
  }

  static Future<String> _compressInIsolate(Map<String, dynamic> args) async {
    final inputPath = args['inputPath'] as String;
    final outputPath = args['outputPath'] as String;
    final quality = args['quality'] as int;
    final ext = args['ext'] as String;

    final bytes = await File(inputPath).readAsBytes();
    final image = img.decodeImage(bytes);

    if (image == null) {
      throw Exception('Failed to decode image from $inputPath');
    }

    List<int> encodedBytes;
    if (ext == 'png') {
      encodedBytes = img.encodePng(image, level: 9);
    } else if (ext == 'jpg' || ext == 'jpeg') {
      encodedBytes = img.encodeJpg(image, quality: quality);
    } else {
      throw Exception('Unsupported format: $ext. Only JPG and PNG are supported in Phase 1.');
    }
    
    await File(outputPath).writeAsBytes(encodedBytes);
    return outputPath;
  }

  static Future<String> _optimizePngInIsolate(Map<String, dynamic> args) async {
    final inputPath = args['inputPath'] as String;
    final outputPath = args['outputPath'] as String;

    final bytes = await File(inputPath).readAsBytes();
    final image = img.decodeImage(bytes);

    if (image == null) {
      throw Exception('Failed to decode image from $inputPath');
    }

    // Lossless optimization using zlib level 9
    final encodedBytes = img.encodePng(image, level: 9);
    await File(outputPath).writeAsBytes(encodedBytes);
    return outputPath;
  }
}
