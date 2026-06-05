import 'package:flutter/material.dart';

class ResizerScreen extends StatelessWidget {
  const ResizerScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Resizer')),
      body: const Center(child: Text('Resizer Feature')),
    );
  }
}
