import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/theme/app_theme.dart';
import 'core/routing/app_router.dart';
import 'core/error/error_logger.dart';

void main() {
  ErrorLogger.setupErrorHandlers();
  
  runApp(
    const ProviderScope(
      child: ImageUtilityApp(),
    ),
  );
}

class ImageUtilityApp extends StatelessWidget {
  const ImageUtilityApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'Image Utility',
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: ThemeMode.system,
      routerConfig: appRouter,
      debugShowCheckedModeBanner: false,
    );
  }
}
