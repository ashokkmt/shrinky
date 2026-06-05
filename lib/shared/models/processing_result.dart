class ProcessingResult {
  final bool success;
  final String? outputPath;
  final String? errorMessage;
  final int originalSize;
  final int newSize;

  ProcessingResult({
    required this.success,
    this.outputPath,
    this.errorMessage,
    this.originalSize = 0,
    this.newSize = 0,
  });
}
