import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:app/features/smart_optimizer/domain/smart_optimizer_service.dart';
import '../../../helpers/mock_path_provider.dart';
import '../../../helpers/test_image_generator.dart';

void main() {
  setUpAll(() {
    setupMockPathProvider();
  });

  group('SmartOptimizerService', () {
    late SmartOptimizerService service;

    setUp(() {
      service = SmartOptimizerService();
    });

    test('should optimize JPG to target size', () async {
      // Generate a larger JPG so we can optimize it down
      final inputPath = await TestImageGenerator.generateMockImage(format: 'jpg', width: 500, height: 500);
      
      final targetSizeKB = 5; // very small target to force compression
      final result = await service.optimizeToTargetSize(inputPath, targetSizeKB);

      final outputFile = File(result.outputPath);
      expect(outputFile.existsSync(), isTrue);
      
      final newSize = await outputFile.length();
      expect(newSize, lessThanOrEqualTo((targetSizeKB * 1024) + 1024)); // Allow some margin
      
      // Cleanup
      await File(inputPath).delete();
      await outputFile.delete();
    });

    test('should optimize PNG to JPG to reach target size', () async {
      final inputPath = await TestImageGenerator.generateMockImage(format: 'png', width: 500, height: 500);
      
      final targetSizeKB = 5;
      final result = await service.optimizeToTargetSize(inputPath, targetSizeKB);

      final outputFile = File(result.outputPath);
      expect(outputFile.existsSync(), isTrue);
      
      final newSize = await outputFile.length();
      expect(newSize, lessThanOrEqualTo((targetSizeKB * 1024) + 1024));
      
      // Cleanup
      await File(inputPath).delete();
      await outputFile.delete();
    });
  });
}
