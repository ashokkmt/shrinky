import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

class FilePickerWidget extends StatelessWidget {
  final Function(List<String> paths) onFilesSelected;
  final bool allowMultiple;

  const FilePickerWidget({
    super.key,
    required this.onFilesSelected,
    this.allowMultiple = false,
  });

  Future<void> _pickFiles(BuildContext context) async {
    final ImagePicker picker = ImagePicker();

    List<XFile> pickedFiles = [];
    if (allowMultiple) {
      pickedFiles = await picker.pickMultiImage();
    } else {
      final XFile? image = await picker.pickImage(source: ImageSource.gallery);
      if (image != null) pickedFiles.add(image);
    }

    if (pickedFiles.isNotEmpty) {
      final validPaths = <String>[];
      bool skippedUnsupported = false;

      for (var file in pickedFiles) {
        final ext = file.path.split('.').last.toLowerCase();
        if (ext == 'jpg' || ext == 'jpeg' || ext == 'png') {
          validPaths.add(file.path);
        } else {
          skippedUnsupported = true;
        }
      }

      if (skippedUnsupported && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Unsupported formats (like WEBP) were skipped. Only JPG and PNG are supported.',
            ),
            duration: Duration(seconds: 3),
          ),
        );
      }

      if (validPaths.isNotEmpty) {
        onFilesSelected(validPaths);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return ElevatedButton.icon(
      onPressed: () => _pickFiles(context),
      icon: const Icon(Icons.add_photo_alternate),
      label: const Text('Select Images'),
    );
  }
}
