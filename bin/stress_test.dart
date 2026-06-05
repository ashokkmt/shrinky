// ignore_for_file: avoid_print
import 'dart:io';
import 'package:app/features/converter/domain/converter_service.dart';
import '../test/helpers/test_image_generator.dart';

void main() async {
  print('Starting Stress Test...');
  
  final service = ConverterService();
  final tempPaths = <String>[];
  
  print('Generating 50 large images...');
  for (int i = 0; i < 50; i++) {
    tempPaths.add(await TestImageGenerator.generateMockImage(width: 1000, height: 1000));
  }

  print('Processing 50 images in sequence...');
  final stopwatch = Stopwatch()..start();
  
  for (int i = 0; i < tempPaths.length; i++) {
    final out = await service.convertImage(inputPath: tempPaths[i], targetFormat: 'png');
    print('Completed $i / 50');
    File(out).deleteSync();
  }

  stopwatch.stop();
  print('Stress Test Completed in ${stopwatch.elapsedMilliseconds} ms');
  
  for (var p in tempPaths) {
    File(p).deleteSync();
  }
}
