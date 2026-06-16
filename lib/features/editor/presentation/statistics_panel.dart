import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shrinky/features/editor/presentation/providers/editor_provider.dart';

class StatisticsPanel extends ConsumerWidget {
  const StatisticsPanel({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(editorProvider);

    final originalKb = state.originalSizeBytes != null ? (state.originalSizeBytes! / 1000).round() : null;
    final optimizedKb = state.optimizedSizeKb;

    if (originalKb == null || optimizedKb == null) {
      return const SizedBox.shrink();
    }

    final savedKb = originalKb - optimizedKb;
    final compressionPercent = originalKb > 0
        ? (savedKb / originalKb * 100).round()
        : 0;

    return Container(
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(12),
        boxShadow: const [BoxShadow(blurRadius: 4, color: Colors.black12)],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Optimization Statistics',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
          ),
          const SizedBox(height: 12),
          _StatRow('Original Size', _formatSize(originalKb)),
          _StatRow(
            'Optimized Size',
            _formatSize(optimizedKb),
            valueColor: Colors.green,
          ),
          const Divider(height: 24),
          _StatRow('Space Saved', _formatSize(savedKb)),
          _StatRow('Compression', '$compressionPercent%'),
        ],
      ),
    );
  }

  String _formatSize(num kb) {
    if (kb < 0) return '0 KB';
    if (kb >= 1000) {
      return '${(kb / 1000).toStringAsFixed(2)} MB';
    }
    return '${kb.round()} KB';
  }
}

class _StatRow extends StatelessWidget {
  final String label;
  final String value;
  final Color? valueColor;

  const _StatRow(this.label, this.value, {this.valueColor});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(color: Colors.grey)),
          Text(
            value,
            style: TextStyle(fontWeight: FontWeight.bold, color: valueColor),
          ),
        ],
      ),
    );
  }
}
