import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';

class FilePickerWidget extends StatelessWidget {
  final Function(List<String> paths) onFilesSelected;
  final bool allowMultiple;

  const FilePickerWidget({
    super.key,
    required this.onFilesSelected,
    this.allowMultiple = false,
  });

  Future<void> _pickFiles() async {
    final result = await FilePicker.platform.pickFiles(
      allowMultiple: allowMultiple,
      type: FileType.image,
    );

    if (result != null) {
      final paths = result.paths.whereType<String>().toList();
      onFilesSelected(paths);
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
