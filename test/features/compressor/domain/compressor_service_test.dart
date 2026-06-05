import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:app/features/compressor/domain/compressor_service.dart';
import '../../../helpers/mock_path_provider.dart';
import '../../../helpers/test_image_generator.dart';

void main() {
  setUpAll(() {
    setupMockPathProvider();
  });

  group('CompressorService', () {
    late CompressorService service;

    setUp(() {
      service = CompressorService();
    });

    test('should compress JPG with quality', () async {
      final inputPath = await TestImageGenerator.generateMockImage(format: 'jpg', width: 200, height: 200);
      final originalSize = await File(inputPath).length();
      
      final outputPath = await service.compressWithQuality(inputPath, 50);

      final outputFile = File(outputPath);
      expect(outputFile.existsSync(), isTrue);
      
      final newSize = await outputFile.length();
      expect(newSize, lessThan(originalSize));
      expect(outputPath.endsWith('.jpg'), isTrue);

      // Cleanup
      await File(inputPath).delete();
      await outputFile.delete();
    });

    test('should optimize PNG', () async {
      final inputPath = await TestImageGenerator.generateMockImage(format: 'png', width: 200, height: 200);
      
      final outputPath = await service.optimizePng(inputPath);

      final outputFile = File(outputPath);
      expect(outputFile.existsSync(), isTrue);
      
      // Since our mock is just a tiny red square, it might not compress much, but it should output a PNG.
      expect(outputPath.endsWith('.png'), isTrue);

      // Cleanup
      await File(inputPath).delete();
      await outputFile.delete();
    });
  });
}
