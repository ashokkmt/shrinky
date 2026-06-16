import 'package:flutter/material.dart';

class ComparisonCard extends StatelessWidget {
  final int originalSize;
  final int? newSize;
  final String originalFormat;
  final String? newFormat;
  final String? originalDimensions;
  final String? newDimensions;

  const ComparisonCard({
    super.key,
    required this.originalSize,
    this.newSize,
    required this.originalFormat,
    this.newFormat,
    this.originalDimensions,
    this.newDimensions,
  });

  String _formatSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    final kb = bytes / 1024;
    if (kb < 1024) return '${kb.toStringAsFixed(1)} KB';
    return '${(kb / 1024).toStringAsFixed(2)} MB';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hasResult = newSize != null && newSize! > 0;

    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Original',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (originalDimensions != null) Text(originalDimensions!),
                  Text(_formatSize(originalSize)),
                  Text(originalFormat.toUpperCase()),
                ],
              ),
            ),
            Container(
              width: 1,
              height: 60,
              color: theme.dividerColor,
              margin: const EdgeInsets.symmetric(horizontal: 16),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Result',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (hasResult) ...[
                    if (newDimensions != null) Text(newDimensions!),
                    Text(_formatSize(newSize!)),
                    if (newFormat != null) Text(newFormat!.toUpperCase()),
                  ] else ...[
                    Text(
                      'Waiting for processing...',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
