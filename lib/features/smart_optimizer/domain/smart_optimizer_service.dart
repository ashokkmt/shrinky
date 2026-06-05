import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';

class SmartOptimizerResult {
  final String outputPath;
  final String finalFormat;
  final String optimizationMethod;

  SmartOptimizerResult({
    required this.outputPath,
    required this.finalFormat,
    required this.optimizationMethod,
  });
}

class SmartOptimizerService {
  Future<SmartOptimizerResult> optimizeToTargetSize(String inputPath, int targetSizeKB) async {
    final tempDir = await getTemporaryDirectory();
    final fileName = path.basenameWithoutExtension(inputPath);
    final ext = path.extension(inputPath).toLowerCase().replaceAll('.', '');

    final result = await compute(_optimizeInIsolate, {
      'inputPath': inputPath,
      'tempDirPath': tempDir.path,
      'fileName': fileName,
      'targetSizeBytes': targetSizeKB * 1024,
      'ext': ext,
    });
    
    return SmartOptimizerResult(
      outputPath: result['outputPath'],
      finalFormat: result['finalFormat'],
      optimizationMethod: result['optimizationMethod'],
    );
  }

  static Future<Map<String, dynamic>> _optimizeInIsolate(Map<String, dynamic> args) async {
    final inputPath = args['inputPath'] as String;
    final tempDirPath = args['tempDirPath'] as String;
    final fileName = args['fileName'] as String;
    final targetSizeBytes = args['targetSizeBytes'] as int;
    final originalExt = args['ext'] as String;

    final bytes = await File(inputPath).readAsBytes();
    var image = img.decodeImage(bytes);
    if (image == null) throw Exception('Failed to decode image');

    List<int>? bestBytes;
    String finalFormat = originalExt;
    String optimizationMethod = 'Preserved original';

    List<int> tryEncodeJpg(img.Image imgToEncode, int quality) {
      return img.encodeJpg(imgToEncode, quality: quality);
    }
    
    List<int> tryEncodePng(img.Image imgToEncode) {
      return img.encodePng(imgToEncode, level: 9);
    }

    if (originalExt == 'png') {
      var pngBytes = tryEncodePng(image);
      if (pngBytes.length <= targetSizeBytes) {
        bestBytes = pngBytes;
        optimizationMethod = 'PNG Lossless Optimization';
        finalFormat = 'png';
      }
    } else {
      int minQ = 5;
      int maxQ = 95;
      int bestQ = 5;
      
      var testBytes = tryEncodeJpg(image, maxQ);
      if (testBytes.length <= targetSizeBytes) {
        bestBytes = testBytes;
        optimizationMethod = 'JPG Quality Reduction ($maxQ%)';
        finalFormat = 'jpg';
      } else {
        for (int i = 0; i < 7; i++) {
          int midQ = minQ + ((maxQ - minQ) ~/ 2);
          testBytes = tryEncodeJpg(image, midQ);
          if (testBytes.length <= targetSizeBytes) {
            bestQ = midQ;
            bestBytes = testBytes;
            minQ = midQ + 1;
          } else {
            maxQ = midQ - 1;
          }
        }
        if (bestBytes != null) {
          optimizationMethod = 'JPG Quality Reduction ($bestQ%)';
          finalFormat = 'jpg';
        }
      }
    }

    if (bestBytes == null || bestBytes.length > targetSizeBytes) {
      finalFormat = 'jpg';
      double scale = 1.0; 
      
      if (originalExt == 'png') {
         var testJpg = tryEncodeJpg(image, 80);
         if (testJpg.length <= targetSizeBytes) {
            bestBytes = testJpg;
            optimizationMethod = 'Converted to JPG (Quality 80%)';
            scale = 0.0; 
         }
      }
      
      if (scale > 0.0) {
        scale = 0.8;
        while ((bestBytes == null || bestBytes.length > targetSizeBytes) && image.width > 100) {
          final newWidth = (image.width * scale).toInt();
          final newHeight = (image.height * scale).toInt();
          var resized = img.copyResize(image, width: newWidth, height: newHeight);
          
          int minQ = 5;
          int maxQ = 80;
          int bestQ = 5;
          var testBytes = tryEncodeJpg(resized, maxQ);
          if (testBytes.length <= targetSizeBytes) {
            bestBytes = testBytes;
            optimizationMethod = 'Dimension scaling (${(scale*100).toInt()}%) + JPG Quality ($maxQ%)';
          } else {
            for (int i = 0; i < 5; i++) {
              int midQ = minQ + ((maxQ - minQ) ~/ 2);
              testBytes = tryEncodeJpg(resized, midQ);
              if (testBytes.length <= targetSizeBytes) {
                bestQ = midQ;
                bestBytes = testBytes;
                minQ = midQ + 1;
              } else {
                maxQ = midQ - 1;
              }
            }
            if (bestBytes != null) {
               optimizationMethod = 'Dimension scaling (${(scale*100).toInt()}%) + JPG Quality ($bestQ%)';
            }
          }
          
          if (bestBytes != null && bestBytes.length <= targetSizeBytes) {
            break;
          }
          scale -= 0.15;
        }
      }
    }

    if (bestBytes == null) {
      final newWidth = (image.width * 0.3).toInt();
      final newHeight = (image.height * 0.3).toInt();
      var resized = img.copyResize(image, width: newWidth > 0 ? newWidth : 1, height: newHeight > 0 ? newHeight : 1);
      bestBytes = tryEncodeJpg(resized, 5);
      finalFormat = 'jpg';
      optimizationMethod = 'Aggressive Dimension + Quality Reduction';
    }

    final outputPath = path.join(tempDirPath, '${fileName}_optimized.${finalFormat}');
    await File(outputPath).writeAsBytes(bestBytes);

    return {
      'outputPath': outputPath,
      'finalFormat': finalFormat,
      'optimizationMethod': optimizationMethod,
    };
  }
}
