import 'package:flutter/material.dart';
import 'package:shrinky/src/rust/api/editor.dart';

enum EditorTool { edit, resize, compress }
enum ExportMode { quality, targetSize }
enum EditSubTool { none, crop, rotate, straighten, flipH, flipV }

class QualitySettings {
  final ImageCodec codec;
  final double quality;
  final bool lossless;
  final int effort;
  final bool reducePalette;

  const QualitySettings({
    this.codec = ImageCodec.mozJpeg,
    this.quality = 75.0,
    this.lossless = false,
    this.effort = 4,
    this.reducePalette = false,
  });

  QualitySettings copyWith({
    ImageCodec? codec,
    double? quality,
    bool? lossless,
    int? effort,
    bool? reducePalette,
  }) {
    return QualitySettings(
      codec: codec ?? this.codec,
      quality: quality ?? this.quality,
      lossless: lossless ?? this.lossless,
      effort: effort ?? this.effort,
      reducePalette: reducePalette ?? this.reducePalette,
    );
  }
}

class TargetSizeSettings {
  final ImageCodec codec;
  final int? targetSizeKb;
  final int effort;
  final bool reducePalette;
  final bool isCustomMode;

  const TargetSizeSettings({
    this.codec = ImageCodec.mozJpeg,
    this.targetSizeKb,
    this.effort = 4,
    this.reducePalette = false,
    this.isCustomMode = false,
  });

  TargetSizeSettings copyWith({
    ImageCodec? codec,
    int? targetSizeKb,
    bool clearTargetSize = false,
    int? effort,
    bool? reducePalette,
    bool? isCustomMode,
  }) {
    return TargetSizeSettings(
      codec: codec ?? this.codec,
      targetSizeKb: clearTargetSize ? null : (targetSizeKb ?? this.targetSizeKb),
      effort: effort ?? this.effort,
      reducePalette: reducePalette ?? this.reducePalette,
      isCustomMode: isCustomMode ?? this.isCustomMode,
    );
  }
}

class CompressState {
  final ExportMode exportMode;
  final QualitySettings qualitySettings;
  final TargetSizeSettings targetSizeSettings;

  const CompressState({
    this.exportMode = ExportMode.quality,
    this.qualitySettings = const QualitySettings(),
    this.targetSizeSettings = const TargetSizeSettings(),
  });

  CompressState copyWith({
    ExportMode? exportMode,
    QualitySettings? qualitySettings,
    TargetSizeSettings? targetSizeSettings,
  }) {
    return CompressState(
      exportMode: exportMode ?? this.exportMode,
      qualitySettings: qualitySettings ?? this.qualitySettings,
      targetSizeSettings: targetSizeSettings ?? this.targetSizeSettings,
    );
  }
}

class PixelSettings {
  final String widthText;
  final String heightText;
  final bool aspectLocked;
  final String? activePresetId;

  const PixelSettings({
    this.widthText = '',
    this.heightText = '',
    this.aspectLocked = true,
    this.activePresetId,
  });

  PixelSettings copyWith({
    String? widthText,
    String? heightText,
    bool? aspectLocked,
    String? activePresetId,
    bool clearPreset = false,
  }) {
    return PixelSettings(
      widthText: widthText ?? this.widthText,
      heightText: heightText ?? this.heightText,
      aspectLocked: aspectLocked ?? this.aspectLocked,
      activePresetId: clearPreset ? null : (activePresetId ?? this.activePresetId),
    );
  }
}

class PercentageSettings {
  final String percentText;
  final String? activePresetId;

  const PercentageSettings({
    this.percentText = '',
    this.activePresetId,
  });

  PercentageSettings copyWith({
    String? percentText,
    String? activePresetId,
    bool clearPreset = false,
  }) {
    return PercentageSettings(
      percentText: percentText ?? this.percentText,
      activePresetId: clearPreset ? null : (activePresetId ?? this.activePresetId),
    );
  }
}

class ResizeState {
  final bool isPercentage;
  final PixelSettings pixelSettings;
  final PercentageSettings percentageSettings;

  const ResizeState({
    this.isPercentage = false,
    this.pixelSettings = const PixelSettings(),
    this.percentageSettings = const PercentageSettings(),
  });

  ResizeState copyWith({
    bool? isPercentage,
    PixelSettings? pixelSettings,
    PercentageSettings? percentageSettings,
  }) {
    return ResizeState(
      isPercentage: isPercentage ?? this.isPercentage,
      pixelSettings: pixelSettings ?? this.pixelSettings,
      percentageSettings: percentageSettings ?? this.percentageSettings,
    );
  }
}

class EditSessionState {
  final EditSubTool activeSubTool;
  final double rotateDegrees;
  final double straightenDegrees;
  final bool flipH;
  final bool flipV;
  final String activeRatio;
  final Rect cropRect;
  final int imageWidth;
  final int imageHeight;
  final double layoutWidth;
  final double layoutHeight;
  
  const EditSessionState({
    this.activeSubTool = EditSubTool.none,
    this.rotateDegrees = 0.0,
    this.straightenDegrees = 0.0,
    this.flipH = false,
    this.flipV = false,
    this.activeRatio = 'Free',
    this.cropRect = const Rect.fromLTWH(0.0, 0.0, 1.0, 1.0),
    this.imageWidth = 0,
    this.imageHeight = 0,
    this.layoutWidth = 0.0,
    this.layoutHeight = 0.0,
  });

  bool get hasPendingEdits {
    return rotateDegrees != 0.0 ||
        straightenDegrees != 0.0 ||
        flipH ||
        flipV ||
        cropRect != const Rect.fromLTWH(0.0, 0.0, 1.0, 1.0);
  }

  EditSessionState copyWith({
    EditSubTool? activeSubTool,
    double? rotateDegrees,
    double? straightenDegrees,
    bool? flipH,
    bool? flipV,
    String? activeRatio,
    Rect? cropRect,
    int? imageWidth,
    int? imageHeight,
    double? layoutWidth,
    double? layoutHeight,
  }) {
    return EditSessionState(
      activeSubTool: activeSubTool ?? this.activeSubTool,
      rotateDegrees: rotateDegrees ?? this.rotateDegrees,
      straightenDegrees: straightenDegrees ?? this.straightenDegrees,
      flipH: flipH ?? this.flipH,
      flipV: flipV ?? this.flipV,
      activeRatio: activeRatio ?? this.activeRatio,
      cropRect: cropRect ?? this.cropRect,
      imageWidth: imageWidth ?? this.imageWidth,
      imageHeight: imageHeight ?? this.imageHeight,
      layoutWidth: layoutWidth ?? this.layoutWidth,
      layoutHeight: layoutHeight ?? this.layoutHeight,
    );
  }
}

/// A lightweight snapshot of editor state for history tracking.
/// 
/// Image data (preview bytes, export files) are stored in the global
/// [OptimizationCache] and referenced by [optimizationHash]. This keeps
/// each history entry at ~1 KB instead of ~1 MB+.
class SessionSnapshot {
  final List<EditOperation> operations;
  
  // Panel States
  final CompressState compressState;
  final ResizeState resizeState;
  final EditSessionState editState;

  // Reference to cached optimization result (in OptimizationCache)
  final String? optimizationHash;
  final String? fullResHash;

  const SessionSnapshot({
    this.operations = const [],
    this.compressState = const CompressState(),
    this.resizeState = const ResizeState(),
    this.editState = const EditSessionState(),
    this.optimizationHash,
    this.fullResHash,
  });

  SessionSnapshot copyWith({
    List<EditOperation>? operations,
    CompressState? compressState,
    ResizeState? resizeState,
    EditSessionState? editState,
    String? optimizationHash,
    String? fullResHash,
  }) {
    return SessionSnapshot(
      operations: operations ?? this.operations,
      compressState: compressState ?? this.compressState,
      resizeState: resizeState ?? this.resizeState,
      editState: editState ?? this.editState,
      optimizationHash: optimizationHash ?? this.optimizationHash,
      fullResHash: fullResHash ?? this.fullResHash,
    );
  }
}

class ExportMetadata {
  final int sizeKb;
  final String dimensions;
  final ImageCodec codec;
  final double quality;

  const ExportMetadata({
    required this.sizeKb,
    required this.dimensions,
    required this.codec,
    required this.quality,
  });
}
