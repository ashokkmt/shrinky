import 'package:share_plus/share_plus.dart';

class FileUtils {
  static Future<void> shareFile(String filePath) async {
    await Share.shareXFiles([XFile(filePath)]);
  }
}
