import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gal/gal.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shrinky/features/editor/presentation/providers/editor_provider.dart';
import 'package:shrinky/features/editor/presentation/providers/editor_state_models.dart';
import 'package:shrinky/src/rust/api/editor.dart';

class ActionBar extends ConsumerStatefulWidget {
  const ActionBar({super.key});

  @override
  ConsumerState<ActionBar> createState() => _ActionBarState();
}

class _ActionBarState extends ConsumerState<ActionBar> {
  bool _isSaving = false;

  Future<void> _saveToGallery() async {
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

      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Saved to Gallery!')));
      }
    } catch (e) {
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
    final state = ref.read(editorProvider);
    final cState = state.workingSnapshot?.compressState;

    if (state.previewBytes == null || cState == null) return;

    setState(() => _isSaving = true); // Using same flag for UI busy state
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
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Share failed: $e')));
      }
    } finally {
      setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(editorProvider);
    final isBusy = state.isLoading || state.isOptimizing || _isSaving;

    return Container(
      color: Theme.of(context).bottomAppBarTheme.color ?? Colors.grey[900],
      padding: const EdgeInsets.symmetric(vertical: 12.0, horizontal: 16.0),
      child: SafeArea(
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            Expanded(
              child: OutlinedButton.icon(
                icon: const Icon(Icons.share),
                label: const Text('Share'),
                onPressed: isBusy || state.previewBytes == null
                    ? null
                    : _shareImage,
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  side: BorderSide(
                    color: isBusy
                        ? Colors.grey
                        : Theme.of(context).primaryColor,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: ElevatedButton.icon(
                icon: _isSaving
                    ? const SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(
                          color: Colors.white,
                          strokeWidth: 2,
                        ),
                      )
                    : const Icon(Icons.save),
                label: const Text('Save'),
                onPressed: isBusy || state.previewBytes == null
                    ? null
                    : _saveToGallery,
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
