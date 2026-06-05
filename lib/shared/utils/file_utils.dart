import 'package:share_plus/share_plus.dart';
import 'package:gal/gal.dart';

class FileUtils {
  static Future<void> shareFile(String filePath) async {
    await Share.shareXFiles([XFile(filePath)]);
  }

  static Future<void> shareFiles(List<String> filePaths) async {
    final xFiles = filePaths.map((p) => XFile(p)).toList();
    await Share.shareXFiles(xFiles);
  }

  static Future<void> saveFilesToDownloads(List<String> filePaths) async {
    final hasAccess = await Gal.hasAccess();
    if (!hasAccess) {
      await Gal.requestAccess();
    }

    for (final filePath in filePaths) {
      await Gal.putImage(filePath);
    }
  }
}
