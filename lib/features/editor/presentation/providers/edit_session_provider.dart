import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class EditTransformNotifier extends Notifier<TransformationController> {
  @override
  TransformationController build() {
    return TransformationController();
  }

  void reset() {
    state.value = Matrix4.identity();
  }
}

final editTransformProvider = NotifierProvider<EditTransformNotifier, TransformationController>(() {
  return EditTransformNotifier();
});
