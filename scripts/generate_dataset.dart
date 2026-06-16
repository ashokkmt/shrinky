import 'dart:io';
import 'package:image/image.dart' as img;

Future<void> main(List<String> args) async {
  final outDir = Directory('integration_test/assets/dataset');
  if (!await outDir.exists()) {
    await outDir.create(recursive: true);
  }

  print('Generating Benchmark Dataset...');
  
  // await _generateJpeg(outDir, '1mp_low_detail.jpg', 1200, 833, lowDetail: true);
  // await _generateJpeg(outDir, '1mp_high_detail.jpg', 1200, 833, lowDetail: false);
  
  // await _generateJpeg(outDir, '5mp_low_detail.jpg', 2580, 1935, lowDetail: true);
  // await _generateJpeg(outDir, '5mp_high_detail.jpg', 2580, 1935, lowDetail: false);
  
  // await _generateJpeg(outDir, '12mp_low_detail.jpg', 4000, 3000, lowDetail: true);
  // await _generateJpeg(outDir, '12mp_high_detail.jpg', 4000, 3000, lowDetail: false);
  
  // await _generateJpeg(outDir, '24mp_low_detail.jpg', 6000, 4000, lowDetail: true);
  // await _generateJpeg(outDir, '24mp_high_detail.jpg', 6000, 4000, lowDetail: false);

  // await _generateJpeg(outDir, '48mp_low_detail.jpg', 8000, 6000, lowDetail: true);
  // await _generateJpeg(outDir, '48mp_high_detail.jpg', 8000, 6000, lowDetail: false);

  // await _generateJpeg(outDir, '64mp_low_detail.jpg', 9248, 6936, lowDetail: true);
  // await _generateJpeg(outDir, '64mp_high_detail.jpg', 9248, 6936, lowDetail: false);
  
  // Create PNG
  // await _generatePng(outDir, '12mp_transparent.png', 4000, 3000);
  
  print('Dataset generation complete.');
}

Future<void> _generateJpeg(Directory dir, String filename, int width, int height, {required bool lowDetail}) async {
  print('Generating $filename ($width x $height)...');
  final image = img.Image(width: width, height: height, numChannels: 3);
  
  for (int y = 0; y < height; y++) {
    for (int x = 0; x < width; x++) {
      if (lowDetail) {
        // Smooth gradient
        final r = (x / width * 255).toInt();
        final g = (y / height * 255).toInt();
        final b = 128;
        image.setPixelRgb(x, y, r, g, b);
      } else {
        // High frequency noise pattern to stress JPEG encoders
        final r = (x * y) % 255;
        final g = (x ^ y) % 255;
        final b = (x + y) % 255;
        image.setPixelRgb(x, y, r, g, b);
      }
    }
  }

  final jpgBytes = img.encodeJpg(image, quality: 95);
  final file = File('${dir.path}/$filename');
  await file.writeAsBytes(jpgBytes);
  print(' -> Saved ${(jpgBytes.length / 1024 / 1024).toStringAsFixed(2)} MB');
}

Future<void> _generatePng(Directory dir, String filename, int width, int height) async {
  print('Generating $filename ($width x $height)...');
  final image = img.Image(width: width, height: height, numChannels: 4); // RGBA
  
  for (int y = 0; y < height; y++) {
    for (int x = 0; x < width; x++) {
      // Create a grid with transparent holes
      if ((x ~/ 100) % 2 == 0 && (y ~/ 100) % 2 == 0) {
        image.setPixelRgba(x, y, 200, 50, 50, 0); // Transparent
      } else {
        image.setPixelRgba(x, y, 50, 200, 50, 255); // Opaque
      }
    }
  }

  final pngBytes = img.encodePng(image);
  final file = File('${dir.path}/$filename');
  await file.writeAsBytes(pngBytes);
  print(' -> Saved ${(pngBytes.length / 1024 / 1024).toStringAsFixed(2)} MB');
}
