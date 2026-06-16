import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shrinky/src/rust/api/editor.dart';
import 'package:shrinky/features/editor/presentation/providers/editor_provider.dart';

class ResizeDialog extends ConsumerStatefulWidget {
  const ResizeDialog({super.key});

  @override
  ConsumerState<ResizeDialog> createState() => _ResizeDialogState();
}

class _ResizeDialogState extends ConsumerState<ResizeDialog> {
  final _widthController = TextEditingController();
  final _heightController = TextEditingController();
  bool _maintainAspectRatio = true;
  double _aspectRatio = 1.0;

  @override
  void initState() {
    super.initState();
    // Initialize with current image size (this is an approximation from previewBytes)
    // Ideally, EditorState should expose the current true width/height from the Rust engine.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _initDimensions();
    });
  }

  void _initDimensions() {
    // We can assume the previewBytes has some dimensions, or we just ask the user for target.
    // For now, let's start with a default of 1000x1000 or empty.
    _widthController.text = '1000';
    _heightController.text = '1000';
    _widthController.addListener(_onWidthChanged);
    _heightController.addListener(_onHeightChanged);
  }

  void _onWidthChanged() {
    if (_maintainAspectRatio && _widthController.text.isNotEmpty) {
      final w = double.tryParse(_widthController.text);
      if (w != null) {
        _heightController.removeListener(_onHeightChanged);
        _heightController.text = (w / _aspectRatio).round().toString();
        _heightController.addListener(_onHeightChanged);
      }
    }
  }

  void _onHeightChanged() {
    if (_maintainAspectRatio && _heightController.text.isNotEmpty) {
      final h = double.tryParse(_heightController.text);
      if (h != null) {
        _widthController.removeListener(_onWidthChanged);
        _widthController.text = (h * _aspectRatio).round().toString();
        _widthController.addListener(_onWidthChanged);
      }
    }
  }

  @override
  void dispose() {
    _widthController.dispose();
    _heightController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
        left: 16,
        right: 16,
        top: 16,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'Resize Image',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _widthController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Width',
                    border: OutlineInputBorder(),
                  ),
                ),
              ),
              const SizedBox(width: 16),
              const Icon(Icons.close),
              const SizedBox(width: 16),
              Expanded(
                child: TextField(
                  controller: _heightController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Height',
                    border: OutlineInputBorder(),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          CheckboxListTile(
            title: const Text('Maintain Aspect Ratio'),
            value: _maintainAspectRatio,
            onChanged: (val) {
              setState(() {
                _maintainAspectRatio = val ?? true;
                if (_maintainAspectRatio) {
                  final w = double.tryParse(_widthController.text) ?? 1;
                  final h = double.tryParse(_heightController.text) ?? 1;
                  _aspectRatio = w / h;
                }
              });
            },
          ),
          const SizedBox(height: 16),
          ElevatedButton(
            onPressed: () {
              final w = int.tryParse(_widthController.text);
              final h = int.tryParse(_heightController.text);
              if (w != null && h != null && w > 0 && h > 0) {
                ref
                    .read(editorProvider.notifier)
                    .addOperations([EditOperation.resize(width: w, height: h)], reason: 'Resize Dialog');
                Navigator.of(context).pop();
              }
            },
            child: const Text('Apply Resize'),
          ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }
}
