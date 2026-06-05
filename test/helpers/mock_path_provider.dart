import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';

class MockPathProviderPlatform extends Fake
    with MockPlatformInterfaceMixin
    implements PathProviderPlatform {
  
  final String tempPath;
  
  MockPathProviderPlatform(this.tempPath);

  @override
  Future<String?> getTemporaryPath() async {
    return tempPath;
  }
  
  @override
  Future<String?> getApplicationDocumentsPath() async {
    return tempPath;
  }
}

void setupMockPathProvider() {
  final directory = Directory.systemTemp.createTempSync('mock_path_provider');
  PathProviderPlatform.instance = MockPathProviderPlatform(directory.path);
}
