import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:app/features/converter/domain/converter_service.dart';
import '../../../helpers/mock_path_provider.dart';
import '../../../helpers/test_image_generator.dart';

void main() {
  setUpAll(() {
    setupMockPathProvider();
  });

  group('ConverterService', () {
    late ConverterService service;

    setUp(() {
      service = ConverterService();
    });

    test('should convert PNG to JPG', () async {
      final inputPath = await TestImageGenerator.generateMockImage(format: 'png');
      
      final outputPath = await service.convertImage(
        inputPath: inputPath,
        targetFormat: 'jpg',
      );

      final outputFile = File(outputPath);
      expect(outputFile.existsSync(), isTrue);
      expect(outputPath.endsWith('.jpg'), isTrue);

      // Cleanup
      await File(inputPath).delete();
      await outputFile.delete();
    });

    test('should convert JPG to PNG', () async {
      final inputPath = await TestImageGenerator.generateMockImage(format: 'jpg');
      
      final outputPath = await service.convertImage(
        inputPath: inputPath,
        targetFormat: 'png',
      );

      final outputFile = File(outputPath);
      expect(outputFile.existsSync(), isTrue);
      expect(outputPath.endsWith('.png'), isTrue);

      // Cleanup
      await File(inputPath).delete();
      await outputFile.delete();
    });

    test('should throw error for unsupported format', () async {
      final inputPath = await TestImageGenerator.generateMockImage(format: 'png');
      
      expect(
        () => service.convertImage(
          inputPath: inputPath,
          targetFormat: 'gif',
        ),
        throwsException,
      );

      // Cleanup
      await File(inputPath).delete();
    });
  });
}
