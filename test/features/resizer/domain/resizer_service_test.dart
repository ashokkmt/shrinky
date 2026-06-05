import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:app/features/resizer/domain/resizer_service.dart';
import 'package:image/image.dart' as img;
import '../../../helpers/mock_path_provider.dart';
import '../../../helpers/test_image_generator.dart';

void main() {
  setUpAll(() {
    setupMockPathProvider();
  });

  group('ResizerService', () {
    late ResizerService service;

    setUp(() {
      service = ResizerService();
    });

    test('should resize JPG to exact dimensions', () async {
      final inputPath = await TestImageGenerator.generateMockImage(format: 'jpg', width: 200, height: 200);
      
      final outputPath = await service.resizeImage(inputPath, 50, 100);

      final outputFile = File(outputPath);
      expect(outputFile.existsSync(), isTrue);
      
      final bytes = await outputFile.readAsBytes();
      final image = img.decodeImage(bytes);
      expect(image, isNotNull);
      expect(image!.width, 50);
      expect(image.height, 100);

      // Cleanup
      await File(inputPath).delete();
      await outputFile.delete();
    });

    test('should resize PNG to exact dimensions', () async {
      final inputPath = await TestImageGenerator.generateMockImage(format: 'png', width: 200, height: 200);
      
      final outputPath = await service.resizeImage(inputPath, 150, 150);

      final outputFile = File(outputPath);
      expect(outputFile.existsSync(), isTrue);
      
      final bytes = await outputFile.readAsBytes();
      final image = img.decodeImage(bytes);
      expect(image, isNotNull);
      expect(image!.width, 150);
      expect(image.height, 150);

      // Cleanup
      await File(inputPath).delete();
      await outputFile.delete();
    });
  });
}
