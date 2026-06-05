class ProcessingResult {
  final bool success;
  final bool skipped;
  final String? outputPath;
  final String? errorMessage;
  final int originalSize;
  final int newSize;

  ProcessingResult({
    required this.success,
    this.skipped = false,
    this.outputPath,
    this.errorMessage,
    this.originalSize = 0,
    this.newSize = 0,
  });
}
