import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gal/gal.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shrinky/features/editor/presentation/providers/editor_provider.dart';
import 'package:shrinky/features/editor/presentation/providers/editor_state_models.dart';
import 'package:shrinky/features/editor/presentation/providers/editor_telemetry.dart';
import 'package:shrinky/src/rust/api/editor.dart';

class FooterPanel extends ConsumerStatefulWidget {
  const FooterPanel({super.key});

  @override
  ConsumerState<FooterPanel> createState() => _FooterPanelState();
}

class _FooterPanelState extends ConsumerState<FooterPanel> {
  bool _isSaving = false;

  Future<void> _saveToGallery() async {
    final stopwatch = Stopwatch()..start();
    final state = ref.read(editorProvider);
    final cState = state.workingSnapshot?.compressState;
    if (state.previewBytes == null || cState == null) return;

    setState(() => _isSaving = true);
    try {
      final exportPath = await ref.read(editorProvider.notifier).exportImage();
      if (exportPath == null) throw Exception('Export failed');

      final hasAccess = await Gal.hasAccess(toAlbum: true);
      if (!hasAccess) {
        await Gal.requestAccess(toAlbum: true);
      }

      await Gal.putImage(exportPath);
      stopwatch.stop();
      EditorTelemetry.instance.logSave(timeMs: stopwatch.elapsedMilliseconds, result: 'success');

      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Saved to Gallery!')));
      }
    } catch (e) {
      stopwatch.stop();
      EditorTelemetry.instance.logSave(timeMs: stopwatch.elapsedMilliseconds, result: 'failed: $e');
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Save failed: $e')));
      }
    } finally {
      setState(() => _isSaving = false);
    }
  }

  Future<void> _shareImage() async {
    final stopwatch = Stopwatch()..start();
    final state = ref.read(editorProvider);
    final cState = state.workingSnapshot?.compressState;

    if (state.previewBytes == null || cState == null) return;

    setState(() => _isSaving = true);
    try {
      final exportPath = await ref.read(editorProvider.notifier).exportImage();
      if (exportPath == null) throw Exception('Export failed');

      final codec = cState.exportMode == ExportMode.targetSize 
          ? cState.targetSizeSettings.codec 
          : cState.qualitySettings.codec;

      final String formatStr = codec == ImageCodec.mozJpeg ? 'jpg' 
          : codec == ImageCodec.oxiPng ? 'png' 
          : codec.name.toLowerCase();

      final file = XFile(
        exportPath,
        mimeType: 'image/${formatStr == 'jpg' ? 'jpeg' : formatStr}',
      );

      // ignore: deprecated_member_use
      await Share.shareXFiles([file]);
      stopwatch.stop();
      EditorTelemetry.instance.logShare(timeMs: stopwatch.elapsedMilliseconds, result: 'success');
    } catch (e) {
      stopwatch.stop();
      EditorTelemetry.instance.logShare(timeMs: stopwatch.elapsedMilliseconds, result: 'failed: $e');
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Share failed: $e')));
      }
    } finally {
      setState(() => _isSaving = false);
    }
  }

  String _formatSize(int? kb) {
    if (kb == null) return '0 KB';
    if (kb > 1000) return '${(kb / 1000).toStringAsFixed(2)} MB';
    return '$kb KB';
  }

  int? _lastLoggedOptKb;
  String? _lastLoggedSource;

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(editorProvider);

    final editState = state.workingSnapshot?.editState ?? const EditSessionState();
    final hasPendingEdits = editState.hasPendingEdits;

    if (state.isCropping && !hasPendingEdits) {
      // We don't hide the footer anymore as per new requirements, 
      // but we disable it if edits are pending.
      // Wait, requirement: "Footer disabled when: Crop active... Footer enabled only when there are no pending edits."
    }

    final isBusy = state.isLoading || state.isOptimizing || _isSaving || hasPendingEdits;

    final origKb = state.originalSizeBytes != null ? (state.originalSizeBytes! / 1000).round() : 0;
    
    int optKb = 0;
    String currentSource = '';
    
    if (state.currentExportMetadata != null) {
      optKb = state.currentExportMetadata!.sizeKb;
      currentSource = 'currentExportMetadata';
    } else if (state.optimizedSizeKb != null) {
      optKb = state.optimizedSizeKb!;
      currentSource = 'optimizedSizeKb';
    }

    if (optKb != 0 && (optKb != _lastLoggedOptKb || currentSource != _lastLoggedSource)) {
      EditorTelemetry.instance.logFooterOptSizeSource(source: currentSource, valueKb: optKb);
      EditorTelemetry.instance.log('footer_metadata_revision', {'source': currentSource});
      EditorTelemetry.instance.log('footer_metadata_size', {'size_kb': optKb});
      _lastLoggedOptKb = optKb;
      _lastLoggedSource = currentSource;
    }

    double percentChange = 0;
    if (origKb > 0 && optKb > 0) {
      percentChange = ((origKb - optKb) / origKb * 100);
    }

    final bool isReduction = percentChange >= 0;
    final String percentText = isReduction ? '↓ ${percentChange.abs().round()}%' : '↑ ${percentChange.abs().round()}%';
    final String sizeText = isReduction ? 'Smaller' : 'Larger';
    final Color percentColor = isReduction ? Theme.of(context).primaryColor : Colors.redAccent;

    return Opacity(
      opacity: hasPendingEdits ? 0.5 : 1.0,
      child: Container(
        color: Theme.of(context).colorScheme.surface,
        padding: const EdgeInsets.symmetric(vertical: 16.0, horizontal: 16.0),
        child: SafeArea(
          top: false,
          child: Row(
            children: [
            // Stats Block
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                border: Border.all(color: Theme.of(context).dividerColor),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'ORIG: ${_formatSize(origKb)}',
                        style: TextStyle(
                          fontSize: 10,
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 2),
                      if (state.isExportingBackground)
                        Row(
                          children: [
                            const Text(
                              'OPT: Estimating...',
                              style: TextStyle(
                                fontSize: 10,
                                color: Colors.orange,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(width: 4),
                            const SizedBox(
                              width: 10,
                              height: 10,
                              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.orange),
                            ),
                          ],
                        )
                      else
                        Text(
                          'OPT: ${_formatSize(optKb)}',
                          style: TextStyle(
                            fontSize: 10,
                            color: Theme.of(context).primaryColor,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(width: 12),
                  Container(
                    width: 1,
                    height: 24,
                    color: Theme.of(context).dividerColor,
                  ),
                  const SizedBox(width: 12),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (state.isExportingBackground)
                        const Text('...', style: TextStyle(color: Colors.orange, fontWeight: FontWeight.bold))
                      else ...[
                        Text(percentText, style: TextStyle(color: percentColor, fontWeight: FontWeight.bold)),
                        Text(sizeText, style: TextStyle(color: percentColor, fontSize: 10)),
                      ],
                    ],
                  ),
                ],
              ),
            ),

            const Spacer(),

            // Share Button
            IconButton(
              icon: Icon(
                Icons.share,
                color: Theme.of(context).colorScheme.onSurface,
              ),
              onPressed: isBusy || state.previewBytes == null
                  ? null
                  : _shareImage,
            ),

            const SizedBox(width: 8),

            // Save Button
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Theme.of(context).primaryColor,
                foregroundColor: Colors.black,
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 12,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(24),
                ),
              ),
              onPressed: isBusy || state.previewBytes == null
                  ? null
                  : _saveToGallery,
              child: _isSaving
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        color: Colors.black,
                        strokeWidth: 2,
                      ),
                    )
                  : const Row(
                      children: [
                        Icon(Icons.download, size: 18),
                        SizedBox(width: 6),
                        Text(
                          'Save',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    ),
    );
  }
}
