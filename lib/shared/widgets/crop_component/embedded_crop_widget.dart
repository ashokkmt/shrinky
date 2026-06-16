import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:crop_your_image/crop_your_image.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as path;

class EmbeddedCropWidget extends StatefulWidget {
  final String sourcePath;
  final Function(String croppedPath) onCropApplied;
  final VoidCallback onCancel;

  const EmbeddedCropWidget({
    super.key,
    required this.sourcePath,
    required this.onCropApplied,
    required this.onCancel,
  });

  @override
  State<EmbeddedCropWidget> createState() => _EmbeddedCropWidgetState();
}

class _EmbeddedCropWidgetState extends State<EmbeddedCropWidget> {
  final _cropController = CropController();
  Uint8List? _imageData;
  double? _aspectRatio;
  bool _isCropping = false;

  @override
  void initState() {
    super.initState();
    _loadImage();
  }

  Future<void> _loadImage() async {
    final file = File(widget.sourcePath);
    final bytes = await file.readAsBytes();
    if (mounted) {
      setState(() {
        _imageData = bytes;
      });
    }
  }

  Future<void> _handleCroppedData(Uint8List croppedData) async {
    try {
      final tempDir = await getTemporaryDirectory();
      final tempPath = path.join(
        tempDir.path,
        'cropped_${DateTime.now().millisecondsSinceEpoch}.png', // Save as PNG to avoid quality loss
      );
      await File(tempPath).writeAsBytes(croppedData);
      widget.onCropApplied(tempPath);
    } catch (e) {
      debugPrint('Error saving cropped image: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to save cropped image: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isCropping = false;
        });
      }
    }
  }

  Widget _buildAspectRatioChips() {
    final Map<String, double?> ratios = {
      'Free': null,
      '1:1': 1 / 1,
      '3:4': 3 / 4,
      '4:3': 4 / 3,
      '4:5': 4 / 5,
      '16:9': 16 / 9,
      '9:16': 9 / 16,
    };

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: ratios.entries.map((entry) {
          final isSelected = _aspectRatio == entry.value;
          return Padding(
            padding: const EdgeInsets.only(right: 8.0),
            child: ChoiceChip(
              label: Text(entry.key),
              selected: isSelected,
              onSelected: (selected) {
                if (selected) {
                  setState(() {
                    _aspectRatio = entry.value;
                  });
                  _cropController.aspectRatio = entry.value;
                }
              },
            ),
          );
        }).toList(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_imageData == null) {
      return const SizedBox(
        height: 300,
        child: Center(child: CircularProgressIndicator()),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildAspectRatioChips(),
        const SizedBox(height: 16),
        Expanded(
          child: Container(
            decoration: BoxDecoration(
              color: Colors.black12,
              borderRadius: BorderRadius.circular(12),
            ),
            clipBehavior: Clip.hardEdge,
            child: Crop(
              image: _imageData!,
              controller: _cropController,
              onCropped: _handleCroppedData,
              aspectRatio: _aspectRatio,
              initialSize: 0.8,
              baseColor: Colors.transparent,
              maskColor: Colors.black54,
              cornerDotBuilder: (size, edgeAlignment) =>
                  const DotControl(color: Colors.blue),
              interactive: true,
            ),
          ),
        ),
        const SizedBox(height: 16),
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            TextButton(
              onPressed: _isCropping ? null : widget.onCancel,
              child: const Text('Cancel'),
            ),
            const SizedBox(width: 16),
            ElevatedButton(
              onPressed: _isCropping
                  ? null
                  : () {
                      setState(() {
                        _isCropping = true;
                      });
                      _cropController.crop();
                    },
              child: _isCropping
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Apply Crop'),
            ),
          ],
        ),
      ],
    );
  }
}
