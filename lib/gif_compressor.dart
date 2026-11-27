import 'dart:io';
import 'dart:typed_data';

import 'package:image/image.dart' as img;

/// GIF 压缩结果（保动画）。
class GifOutcome {
  final Uint8List bytes;
  final int originalBytes;
  final int outputBytes;
  final int frameCount;
  final int width;
  final int height;
  final bool reachedTarget;

  const GifOutcome({
    required this.bytes,
    required this.originalBytes,
    required this.outputBytes,
    required this.frameCount,
    required this.width,
    required this.height,
    required this.reachedTarget,
  });

  int get savedPercent {
    if (originalBytes <= 0) return 0;
    final p = ((1 - outputBytes / originalBytes) * 100).round();
    return p < 0 ? 0 : p;
  }
}

/// GIF 压缩：纯 Dart 多帧处理，保住动画。
///
/// GIF 无法像 JPEG 那样精确压到指定 KB（体积由帧数×尺寸×颜色数共同决定），
/// 所以采用"压缩档位"：逐级加大 缩小尺寸 / 抽帧 / 减色 的力度，逼近目标。
class GifCompressor {
  /// 压缩档位从轻到重：scale=尺寸比例，frameRatio=保留帧数比例，sampling=颜色量化强度。
  /// frameRatio 单调递减（1.0=不抽帧），保证质量越低压缩越狠、不反弹。
  static const List<_Level> _levels = [
    _Level(0.8, 1.0, 8),
    _Level(0.65, 0.85, 10),
    _Level(0.5, 0.7, 12),
    _Level(0.4, 0.55, 16),
    _Level(0.3, 0.42, 20),
    _Level(0.22, 0.3, 24),
    _Level(0.15, 0.22, 30),
  ];

  /// 是否 GIF 文件（按扩展名）。
  static bool isGif(String path) => path.toLowerCase().endsWith('.gif');

  /// 按目标体积压缩，逐级加大力度直到达标或到最强档。
  static Future<GifOutcome> compressToTarget({
    required String inputPath,
    required int targetBytes,
  }) async {
    final originalBytes = await File(inputPath).length();
    if (originalBytes <= targetBytes) {
      final bytes = await File(inputPath).readAsBytes();
      // 复用原图时也要如实给出帧数/尺寸，否则卡片显示"0 帧 · 0×0"
      var frames = 0;
      var w = 0;
      var h = 0;
      try {
        final gif = img.decodeGif(bytes);
        if (gif != null) {
          frames = gif.numFrames;
          w = gif.width;
          h = gif.height;
        }
      } catch (_) {}
      return GifOutcome(
        bytes: bytes,
        originalBytes: originalBytes,
        outputBytes: originalBytes,
        frameCount: frames,
        width: w,
        height: h,
        reachedTarget: true,
      );
    }

    GifOutcome? last;
    for (final level in _levels) {
      try {
        final result =
            await _encode(inputPath, originalBytes, level, targetBytes: targetBytes);
        // _encode 已按目标判定达没达标
        if (result.reachedTarget) return result;
        last = result; // 记录迄今结果（档位逐级加重，last 是最小体积）
      } catch (_) {
        // 该档失败，继续试下一档
      }
    }
    return last ?? GifOutcome(
          bytes: await File(inputPath).readAsBytes(),
          originalBytes: originalBytes,
          outputBytes: originalBytes,
          frameCount: 0,
          width: 0,
          height: 0,
          reachedTarget: false,
        );
  }

  /// 按画质档位压缩（1-100），不做体积逼近。
  static Future<GifOutcome> compressByQuality({
    required String inputPath,
    required int quality,
  }) async {
    final originalBytes = await File(inputPath).length();
    // quality 100→最强画质(索引0)，1→最强压缩(索引末尾)
    final idx = (((100 - quality.clamp(1, 100)) / 100) * (_levels.length - 1)).round();
    final level = _levels[idx.clamp(0, _levels.length - 1)];
    try {
      return await _encode(inputPath, originalBytes, level);
    } catch (_) {
      return GifOutcome(
        bytes: await File(inputPath).readAsBytes(),
        originalBytes: originalBytes,
        outputBytes: originalBytes,
        frameCount: 0,
        width: 0,
        height: 0,
        reachedTarget: true,
      );
    }
  }

  /// [targetBytes] > 0 时按目标判定是否达标；为 0 表示按画质模式，无目标。
  static Future<GifOutcome> _encode(
    String path,
    int originalBytes,
    _Level level, {
    int targetBytes = 0,
  }) async {
    final bytes = await File(path).readAsBytes();
    final animation = img.decodeNamedImage(path, bytes);
    if (animation == null) {
      throw const FormatException('GIF 解码失败');
    }

    final newW = (animation.width * level.scale).round().clamp(1, 4000);
    final newH = (animation.height * level.scale).round().clamp(1, 4000);

    final total = animation.numFrames;
    // 原始每帧时长（ms）
    final durations = List<int>.generate(
      total,
      (i) => animation.getFrame(i).frameDuration,
    );
    final totalDuration = durations.fold<int>(0, (s, d) => s + d);

    // 目标保留帧数：按档位比例，至少 3 帧（不破坏动画感），至多原帧数。
    // 帧数少（<4）时不抽帧。
    final targetCount = total <= 3
        ? total
        : (total * level.frameRatio).round().clamp(3, total);

    // 均匀把 total 帧分配到 targetCount 个桶，每桶取一帧代表。
    // 新帧时长 = 该桶内所有原始帧时长之和 → 动画总时长守恒，速度不变。
    img.Image? base;
    var kept = 0;
    for (var k = 0; k < targetCount; k++) {
      final start = (k * total / targetCount).floor();
      final end = ((k + 1) * total / targetCount).floor().clamp(start + 1, total);
      final frame = animation.getFrame(start);

      final resized = img.copyResize(
        frame,
        width: newW,
        height: newH,
        interpolation: img.Interpolation.average,
      );
      // 该桶覆盖的原始帧时长之和，保证总时长不变
      var bucketDuration = 0;
      for (var j = start; j < end; j++) {
        bucketDuration += durations[j];
      }
      resized.frameDuration = bucketDuration > 0
          ? bucketDuration
          : (totalDuration ~/ targetCount);

      if (base == null) {
        base = img.Image.from(resized, noAnimation: true);
      } else {
        base.addFrame(resized);
      }
      kept++;
    }

    base ??= img.Image(width: newW, height: newH);
    base.loopCount = animation.loopCount;
    // encodeGif 用 frameDuration÷10 作为 GIF 的百分秒；这里无需再改首帧，
    // 每帧 duration 已按桶守恒设置。


    final encoded = img.encodeGif(base, samplingFactor: level.sampling);

    return GifOutcome(
      bytes: Uint8List.fromList(encoded),
      originalBytes: originalBytes,
      outputBytes: encoded.length,
      frameCount: kept,
      width: newW,
      height: newH,
      // 必须和目标比，不能和原文件比：否则 100KB 原图压到 25KB（目标 10KB）
      // 也会被判为"达标"，用户拿到的却是超标文件。
      reachedTarget: targetBytes <= 0 || encoded.length <= targetBytes,
    );
  }
}

class _Level {
  final double scale;
  final double frameRatio;
  final int sampling;
  const _Level(this.scale, this.frameRatio, this.sampling);
}
