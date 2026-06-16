import 'dart:io';
import 'package:image/image.dart' as img;
import 'package:path/path.dart' as path;

class TestImageGenerator {
  static Future<String> generateMockImage({
    int width = 100,
    int height = 100,
    String format = 'jpg',
    bool solidColor = true,
  }) async {
    final image = img.Image(width: width, height: height);
    if (solidColor) {
      img.fill(image, color: img.ColorRgb8(255, 0, 0)); // Red square
    }

    List<int> bytes;
    switch (format.toLowerCase()) {
      case 'png':
        bytes = img.encodePng(image);
        break;
      case 'jpg':
      case 'jpeg':
        bytes = img.encodeJpg(image);
        break;
      default:
        throw Exception('Unsupported format: $format');
    }

    final directory = await Directory.systemTemp.createTemp(
      'image_utility_test',
    );
    final filePath = path.join(directory.path, 'mock_image.$format');
    await File(filePath).writeAsBytes(bytes);

    return filePath;
  }
}
