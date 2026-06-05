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

  Future<void> _pickFiles() async {
    final ImagePicker picker = ImagePicker();
    
    if (allowMultiple) {
      final List<XFile> images = await picker.pickMultiImage();
      if (images.isNotEmpty) {
        onFilesSelected(images.map((e) => e.path).toList());
      }
    } else {
      final XFile? image = await picker.pickImage(source: ImageSource.gallery);
      if (image != null) {
        onFilesSelected([image.path]);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return ElevatedButton.icon(
      onPressed: _pickFiles,
      icon: const Icon(Icons.add_photo_alternate),
      label: const Text('Select Images'),
    );
  }
}
