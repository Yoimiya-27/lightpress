import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:video_compress/video_compress.dart';

/// 目标大小单位。
enum SizeUnit { kb, mb, gb }

extension SizeUnitLabel on SizeUnit {
  String get label {
    switch (this) {
      case SizeUnit.kb:
        return 'KB';
      case SizeUnit.mb:
        return 'MB';
      case SizeUnit.gb:
        return 'GB';
    }
  }

  int get bytesPerUnit {
    switch (this) {
      case SizeUnit.kb:
        return 1024;
      case SizeUnit.mb:
        return 1024 * 1024;
      case SizeUnit.gb:
        return 1024 * 1024 * 1024;
    }
  }
}

/// 视频输出格式。
///
/// 只有「原样」和「MP4」两种：底层转码库只能输出 MP4 容器，
/// 原先的「MOV」只是改扩展名（内容是 MP4），属于名不符实，已移除。
enum VideoOutFormat { keep, mp4 }

extension VideoOutFormatLabel on VideoOutFormat {
  String get label {
    switch (this) {
      case VideoOutFormat.keep:
        return '原样';
      case VideoOutFormat.mp4:
        return 'MP4';
    }
  }

  /// 注意：实际输出扩展名以 [VideoOutcome.ext] 为准。
  /// keep 且原文件已达标时可能保留原容器（如 mov），并非一定是 mp4。
  String get ext => 'mp4';
}

/// 视频压缩档位：给用户的可读标签 + 对应的原生质量参数。
class VideoPreset {
  final String label;
  final String hint;
  final VideoQuality quality;

  const VideoPreset(this.label, this.hint, this.quality);
}

/// 档位从低质量到高质量排列，供"按目标大小"逐级降档使用。
const List<VideoPreset> kVideoPresets = [
  VideoPreset('省空间', '体积最小，画质有损', VideoQuality.LowQuality),
  VideoPreset('均衡', '推荐，体积画质兼顾', VideoQuality.MediumQuality),
  VideoPreset('高清 720p', '适合社交分享', VideoQuality.Res1280x720Quality),
  VideoPreset('超清 1080p', '尽量保留细节', VideoQuality.Res1920x1080Quality),
];

/// 视频压缩结果。
class VideoOutcome {
  final String outputPath;
  final int originalBytes;
  final int outputBytes;
  final double? durationMs;
  final int? width;
  final int? height;
  final bool reachedTarget;
  final int targetBytes; // 0 表示档位模式，无目标
  final String ext; // 输出文件扩展名
  /// true = 输出在系统临时目录（保存后可删）；false = 原文件复用（绝不能删）
  final bool isTemp;

  const VideoOutcome({
    required this.outputPath,
    required this.originalBytes,
    required this.outputBytes,
    this.durationMs,
    this.width,
    this.height,
    this.reachedTarget = true,
    this.targetBytes = 0,
    this.ext = 'mp4',
    this.isTemp = false,
  });

  int get savedPercent {
    if (originalBytes <= 0) return 0;
    final p = ((1 - outputBytes / originalBytes) * 100).round();
    return p < 0 ? 0 : p;
  }

  String get durationText {
    if (durationMs == null) return '';
    final totalSec = (durationMs! / 1000).round();
    final m = totalSec ~/ 60;
    final s = totalSec % 60;
    return '$m:${s.toString().padLeft(2, '0')}';
  }
}

/// 视频压缩服务：调用系统原生编解码，不联网。
class VideoCompressor {
  /// 读取视频元信息（大小、时长、分辨率）。
  static Future<MediaInfo> getInfo(String path) =>
      VideoCompress.getMediaInfo(path);

  /// 判断某个目标单位对当前视频"是否有意义"。
  ///
  /// 返回 false 表示压不到/没必要（UI 应置灰该单位，点击时弹提示）：
  /// - 目标 >= 原视频：压缩只会更小，设这个目标没意义
  /// - KB 单位但原视频已小于 1MB：本来就在 KB 级，不用压
  static bool isUnitReachable({
    required int originalBytes,
    required SizeUnit unit,
  }) {
    final oneUnit = unit.bytesPerUnit;
    // 目标单位比整个视频还大：没有压缩意义
    if (originalBytes <= oneUnit) return false;
    return true;
  }

  /// 单位置灰时的说明文案。
  static String unitHintText({
    required int originalBytes,
    required SizeUnit unit,
  }) {
    final size = formatBytes(originalBytes);
    switch (unit) {
      case SizeUnit.kb:
        return '当前视频只有 $size，本来就在 KB 量级，按 KB 压缩没有意义。';
      case SizeUnit.mb:
        return '当前视频只有 $size，小于 1 MB，按 MB 压缩没有意义。';
      case SizeUnit.gb:
        return '当前视频只有 $size，压缩只会更小，按 GB 设定目标没有意义。';
    }
  }

  /// 按档位压缩。[onProgress] 回传 0-100 的进度。
  static Future<VideoOutcome> compressByPreset({
    required String inputPath,
    required int presetIndex,
    required VideoOutFormat outFormat,
    required void Function(double progress) onProgress,
  }) async {
    final originalBytes = await File(inputPath).length();
    final preset = kVideoPresets[presetIndex.clamp(0, kVideoPresets.length - 1)];

    final result = await _runOnce(
      inputPath: inputPath,
      originalBytes: originalBytes,
      quality: preset.quality,
      outFormat: outFormat,
      onProgress: onProgress,
    );
    return result;
  }

  /// 按文件扩展名推断容器格式（用于"已达标直接复用原文件"时如实标注）。
  static String extOfPath(String path) {
    final lower = path.toLowerCase();
    final dot = lower.lastIndexOf('.');
    if (dot < 0 || dot == lower.length - 1) return 'mp4';
    final e = lower.substring(dot + 1);
    const known = {'mp4', 'mov', 'm4v', '3gp', 'mkv', 'avi', 'webm', 'flv'};
    return known.contains(e) ? e : 'mp4';
  }

  /// 按目标体积压缩：估算档位 → 压缩 → 超标则逐级降档，一直降到最低档。
  /// 压不到目标时 reachedTarget=false，UI 据此弹警告。
  static Future<VideoOutcome> compressToTarget({
    required String inputPath,
    required int targetBytes,
    required VideoOutFormat outFormat,
    required void Function(double progress) onProgress,
  }) async {
    final originalBytes = await File(inputPath).length();
    final srcExt = extOfPath(inputPath);

    // 原视频已达标：原样模式下直接复用原文件（不转码、不掉画质），后缀按原容器。
    // 明确要 MP4 时，只有原文件本来就是 mp4 才直接复用，否则转一次码保证名副其实。
    if (originalBytes <= targetBytes &&
        (outFormat == VideoOutFormat.keep || srcExt == 'mp4')) {
      return VideoOutcome(
        outputPath: inputPath,
        originalBytes: originalBytes,
        outputBytes: originalBytes,
        reachedTarget: true,
        targetBytes: targetBytes,
        ext: srcExt,
        isTemp: false,
      );
    }

    // 需要真正转码的情况：目标小于原体积，或已达标但要求转成 MP4
    final needsConvertOnly = originalBytes <= targetBytes;
    final ratio = needsConvertOnly ? 1.0 : targetBytes / originalBytes;
    final startFrom = needsConvertOnly
        ? kVideoPresets.length - 1 // 只需换封装，用最高画质
        : ratio >= 0.5
            ? 3
            : ratio >= 0.25
                ? 2
                : ratio >= 0.12
                    ? 1
                    : 0;

    // 从估算档位一路降到最低档（idx 0），保证"省空间"档一定被试到，
    // 不会出现"三轮回合用完、跳过最低档却提示已压到最小"。
    final totalAttempts = startFrom + 1;
    VideoOutcome? last;
    final discarded = <String>[];
    for (var idx = startFrom; idx >= 0; idx--) {
      final round = startFrom - idx;
      final result = await _runOnce(
        inputPath: inputPath,
        originalBytes: originalBytes,
        quality: kVideoPresets[idx].quality,
        outFormat: outFormat,
        onProgress: (p) => onProgress((round * 100 + p) / totalAttempts),
      );
      // 上一轮未达标的文件不再需要，先记下稍后统一删除
      if (last != null) discarded.add(last.outputPath);
      // 逐级降档，last 始终是迄今体积最小的结果
      last = VideoOutcome(
        outputPath: result.outputPath,
        originalBytes: originalBytes,
        outputBytes: result.outputBytes,
        durationMs: result.durationMs,
        width: result.width,
        height: result.height,
        reachedTarget: result.outputBytes <= targetBytes,
        targetBytes: targetBytes,
        ext: 'mp4',
        isTemp: true,
      );
      if (last.reachedTarget) break;
    }
    // 清理所有被淘汰的中间档位文件，只保留最终这一个
    for (final p in discarded) {
      try {
        final f = File(p);
        if (await f.exists()) await f.delete();
      } catch (_) {}
    }
    onProgress(100);
    if (last != null) return last;
    // 兜底：一次都没成功，返回原文件并如实标注
    return VideoOutcome(
      outputPath: inputPath,
      originalBytes: originalBytes,
      outputBytes: originalBytes,
      reachedTarget: originalBytes <= targetBytes,
      targetBytes: targetBytes,
      ext: srcExt,
    );
  }

  static Future<VideoOutcome> _runOnce({
    required String inputPath,
    required int originalBytes,
    required VideoQuality quality,
    required VideoOutFormat outFormat,
    required void Function(double progress) onProgress,
  }) async {
    final sub = VideoCompress.compressProgress$.subscribe(onProgress);
    try {
      final info = await VideoCompress.compressVideo(
        inputPath,
        quality: quality,
        deleteOrigin: false,
        includeAudio: true,
      );
      if (info == null || info.path == null) {
        throw const FormatException('压缩未返回结果');
      }
      final outBytes = info.filesize ?? await File(info.path!).length();
      return VideoOutcome(
        outputPath: info.path!,
        originalBytes: originalBytes,
        outputBytes: outBytes,
        durationMs: info.duration,
        width: info.width,
        height: info.height,
        // 转码库输出固定是 MP4 容器，且落在系统临时目录（保存后可删）
        ext: 'mp4',
        isTemp: true,
      );
    } finally {
      sub.unsubscribe();
    }
  }

  /// 取视频首帧缩略图（用于选片后预览）。
  static Future<Uint8List?> thumbnail(String path) =>
      VideoCompress.getByteThumbnail(path, quality: 80, position: 0);

  static String formatBytes(int bytes) {
    if (bytes < 1024 * 1024) {
      return '${(bytes / 1024).round()} KB';
    }
    if (bytes < 1024 * 1024 * 1024) {
      return '${(bytes / 1024 / 1024).toStringAsFixed(1)} MB';
    }
    return '${(bytes / 1024 / 1024 / 1024).toStringAsFixed(2)} GB';
  }
}
