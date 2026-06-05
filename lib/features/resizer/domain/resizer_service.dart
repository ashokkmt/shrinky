import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';

class ResizerService {
  Future<String> resizeImage(String inputPath, int targetWidth, int targetHeight) async {
    final ext = path.extension(inputPath).toLowerCase().replaceAll('.', '');
    final targetExt = (ext == 'jpeg' || ext == 'jpg') ? 'jpg' : ext;

    final tempDir = await getTemporaryDirectory();
    final fileName = path.basenameWithoutExtension(inputPath);
    final outputPath = path.join(tempDir.path, '${fileName}_${targetWidth}x$targetHeight.$targetExt');

    final resultPath = await compute(_resizeInIsolate, {
      'inputPath': inputPath,
      'outputPath': outputPath,
      'targetWidth': targetWidth,
      'targetHeight': targetHeight,
      'ext': targetExt,
    });
    
    return resultPath;
  }

  static Future<String> _resizeInIsolate(Map<String, dynamic> args) async {
    final inputPath = args['inputPath'] as String;
    final outputPath = args['outputPath'] as String;
    final targetWidth = args['targetWidth'] as int;
    final targetHeight = args['targetHeight'] as int;
    final ext = args['ext'] as String;

    final bytes = await File(inputPath).readAsBytes();
    final image = img.decodeImage(bytes);

    if (image == null) {
      throw Exception('Failed to decode image from $inputPath');
    }

    final resizedImage = img.copyResize(
      image,
      width: targetWidth,
      height: targetHeight,
      interpolation: img.Interpolation.linear,
    );

    List<int> encodedBytes;
    if (ext == 'png') {
      encodedBytes = img.encodePng(resizedImage);
    } else if (ext == 'jpg' || ext == 'jpeg') {
      encodedBytes = img.encodeJpg(resizedImage, quality: 100);
    } else {
      throw Exception('Unsupported format: $ext. Only JPG and PNG are supported in Phase 1.');
    }
    
    await File(outputPath).writeAsBytes(encodedBytes);
    return outputPath;
  }
}
