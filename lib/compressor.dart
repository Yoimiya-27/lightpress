import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_image_compress/flutter_image_compress.dart';

/// 输出格式。keep = 保持原图格式。
enum OutFormat { keep, jpeg, png, webp }

extension OutFormatLabel on OutFormat {
  String get label {
    switch (this) {
      case OutFormat.keep:
        return '原样';
      case OutFormat.jpeg:
        return 'JPG';
      case OutFormat.png:
        return 'PNG';
      case OutFormat.webp:
        return 'WEBP';
    }
  }

  String get ext {
    switch (this) {
      case OutFormat.keep:
        return 'jpg';
      case OutFormat.jpeg:
        return 'jpg';
      case OutFormat.png:
        return 'png';
      case OutFormat.webp:
        return 'webp';
    }
  }
}

/// 一次压缩的结果。
class CompressOutcome {
  final Uint8List bytes;
  final int originalBytes;
  final int outputBytes;
  final bool reachedTarget;
  final int usedQuality;
  final double scale;
  final OutFormat outFormat;

  /// 实际输出文件的扩展名（jpg / png / webp）。
  ///
  /// 不能直接用 outFormat.ext：`keep` 时实际格式取决于原图，
  /// 原图达标直接复用字节时更是原样格式。保存文件名必须用这个字段，
  /// 否则会出现「内容是 PNG、后缀写成 .jpg」这类名不符实的问题。
  final String actualExt;

  const CompressOutcome({
    required this.bytes,
    required this.originalBytes,
    required this.outputBytes,
    required this.reachedTarget,
    required this.usedQuality,
    required this.scale,
    this.outFormat = OutFormat.jpeg,
    this.actualExt = 'jpg',
  });

  int get savedPercent {
    if (originalBytes <= 0) return 0;
    final p = ((1 - outputBytes / originalBytes) * 100).round();
    return p < 0 ? 0 : p;
  }
}

/// 纯本地压缩器：二分查找 JPEG/WEBP 质量，极小目标时配合降分辨率。
/// PNG 无损，quality 不生效，只能靠缩小尺寸控制体积。
class PhotoCompressor {
  /// 有损质量下限。低于这个值色度通道会被压坏，出现天空变灰、
  /// 肤色偏橙、彩色噪点等失真。宁可缩小分辨率也要守住这个质量。
  static const int kDecentQuality = 45;

  /// 统一封装原生压缩调用：尺寸未知（0）时不传 minWidth/minHeight，
  /// 避免传 0 导致输出被压成 1px。
  static Future<Uint8List?> _compressFile(
    String path, {
    required int quality,
    required CompressFormat format,
    int width = 0,
    int height = 0,
  }) {
    if (width > 0 && height > 0) {
      return FlutterImageCompress.compressWithFile(
        path,
        minWidth: width,
        minHeight: height,
        quality: quality,
        format: format,
        // 保留原图 EXIF（拍摄时间、GPS、相机信息等），
        // 这样压缩后相册里的时间/排序不变，可放心删原图腾空间
        keepExif: true,
      );
    }
    return FlutterImageCompress.compressWithFile(
      path,
      quality: quality,
      format: format,
      keepExif: true,
    );
  }

  /// CompressFormat 对应的文件扩展名。
  static String extOf(CompressFormat f) {
    switch (f) {
      case CompressFormat.png:
        return 'png';
      case CompressFormat.webp:
        return 'webp';
      case CompressFormat.jpeg:
        return 'jpg';
      case CompressFormat.heic:
        return 'heic';
    }
  }

  /// 原文件本身是否为可直接复用的通用格式（jpg/png/webp）。
  /// 返回 null 表示 HEIC、BMP 等需转码后才能交付。
  static String? sourceExt(String path) {
    final lower = path.toLowerCase();
    if (lower.endsWith('.png')) return 'png';
    if (lower.endsWith('.webp')) return 'webp';
    if (lower.endsWith('.jpg') || lower.endsWith('.jpeg')) return 'jpg';
    return null;
  }

  /// 根据原图路径和所选格式，解析出实际使用的 CompressFormat。
  /// keep 时按扩展名推断，无法识别则回退 jpeg（HEIC 等统一转 jpeg）。
  static CompressFormat resolveFormat(String path, OutFormat selected) {
    if (selected != OutFormat.keep) {
      switch (selected) {
        case OutFormat.jpeg:
          return CompressFormat.jpeg;
        case OutFormat.png:
          return CompressFormat.png;
        case OutFormat.webp:
          return CompressFormat.webp;
        case OutFormat.keep:
          break;
      }
    }
    final lower = path.toLowerCase();
    if (lower.endsWith('.png')) return CompressFormat.png;
    if (lower.endsWith('.webp')) return CompressFormat.webp;
    return CompressFormat.jpeg;
  }

  /// 二分逼近目标大小。
  ///
  /// 两段式策略：
  /// 1. 先找"体面质量（>=45）+ 合适尺寸"的组合 —— 画面会小一点但颜色正常；
  /// 2. 找不到才退回"任意质量达标" —— 保住尺寸和 KB，画质可能较差（极端目标）。
  ///
  /// [outFormat] 决定输出编码；PNG 无损时只靠缩放控制体积。
  static Future<CompressOutcome> compress({
    required String inputPath,
    required int targetKB,
    required int width,
    required int height,
    OutFormat outFormat = OutFormat.keep,
  }) async {
    final originalBytes = await File(inputPath).length();
    final targetBytes = targetKB * 1024;
    final fmt = resolveFormat(inputPath, outFormat);

    // 原图本来就小于目标：优先原样交付（保画质、保格式）
    if (originalBytes <= targetBytes) {
      // 未指定格式，且原格式可直接复用 → 原字节原样返回，后缀按原格式
      if (outFormat == OutFormat.keep) {
        final src = sourceExt(inputPath);
        if (src != null) {
          return CompressOutcome(
            bytes: await File(inputPath).readAsBytes(),
            originalBytes: originalBytes,
            outputBytes: originalBytes,
            reachedTarget: true,
            usedQuality: 100,
            scale: 1.0,
            outFormat: outFormat,
            actualExt: src,
          );
        }
        // HEIC / BMP 等无法原样交付，落到下面的转码分支
      }
      // 用户指定了格式（或原格式不通用）：做一次保画质转码，确保后缀与内容一致
      final data = await _compressFile(
        inputPath,
        quality: 100,
        format: fmt,
        width: width,
        height: height,
      );
      if (data != null) {
        return CompressOutcome(
          bytes: data,
          originalBytes: originalBytes,
          outputBytes: data.length,
          reachedTarget: data.length <= targetBytes,
          usedQuality: 100,
          scale: 1.0,
          outFormat: outFormat,
          actualExt: extOf(fmt),
        );
      }
      // 转码失败：退回原字节，如实标注原格式
      final raw = await File(inputPath).readAsBytes();
      return CompressOutcome(
        bytes: raw,
        originalBytes: originalBytes,
        outputBytes: originalBytes,
        reachedTarget: true,
        usedQuality: 100,
        scale: 1.0,
        outFormat: outFormat,
        actualExt: sourceExt(inputPath) ?? 'jpg',
      );
    }

    // 阶段 1：优先体面质量（可接受轻微缩小尺寸）
    var best = await _searchScales(
      inputPath: inputPath,
      width: width,
      height: height,
      targetBytes: targetBytes,
      qualityFloor: fmt == CompressFormat.png ? 100 : kDecentQuality,
      format: fmt,
    );

    // 阶段 2：没有体面结果，退而求其次，任意质量达标即可
    best ??= await _searchScales(
      inputPath: inputPath,
      width: width,
      height: height,
      targetBytes: targetBytes,
      qualityFloor: 1,
      format: fmt,
    );

    // 阶段 3：实在压不下去，取最低质量那次，如实告知用户
    best ??= await _fallback(
      inputPath: inputPath,
      width: width,
      height: height,
      format: fmt,
    );

    return CompressOutcome(
      bytes: best.bytes,
      originalBytes: originalBytes,
      outputBytes: best.bytes.length,
      reachedTarget: best.bytes.length <= targetBytes,
      usedQuality: best.quality,
      scale: best.scale,
      outFormat: outFormat,
      // 回退到原文件时后缀必须按原格式，否则又是名不符实
      actualExt: best.isOriginal ? (sourceExt(inputPath) ?? extOf(fmt)) : extOf(fmt),
    );
  }

  /// 按从大到小的缩放比例依次尝试，返回第一个达标的结果。
  static Future<_Candidate?> _searchScales({
    required String inputPath,
    required int width,
    required int height,
    required int targetBytes,
    required int qualityFloor,
    required CompressFormat format,
  }) async {
    // 宽高未知（解码失败，常见于 HEIC / 损坏图）时不能按 scale 缩放——
    // 0*scale clamp 成 1 会输出 1×1 废图。改为只按原图压缩一次，不指定尺寸。
    if (width <= 0 || height <= 0) {
      final data = await _compressFile(inputPath,
          quality: qualityFloor.clamp(1, 100), format: format);
      if (data == null) return null;
      return _Candidate(data, qualityFloor.clamp(1, 100), 1.0, false);
    }
    const scales = [1.0, 0.8, 0.65, 0.5, 0.4, 0.3, 0.22, 0.15, 0.1, 0.06];
    for (final scale in scales) {
      final w = (width * scale).round().clamp(1, 100000);
      final h = (height * scale).round().clamp(1, 100000);
      final candidate = await _searchQuality(
        inputPath: inputPath,
        width: w,
        height: h,
        targetBytes: targetBytes,
        qualityFloor: qualityFloor,
        scale: scale,
        format: format,
      );
      if (candidate != null) return candidate;
    }
    return null;
  }

  /// 在给定尺寸下二分查找满足 [qualityFloor] 的最高画质。
  /// PNG 无损：quality 无效，固定 100，只判断当前尺寸是否达标。
  static Future<_Candidate?> _searchQuality({
    required String inputPath,
    required int width,
    required int height,
    required int targetBytes,
    required int qualityFloor,
    required CompressFormat format,
    double scale = 1.0,
  }) async {
    final isLossless = format == CompressFormat.png;

    if (isLossless) {
      final data = await FlutterImageCompress.compressWithFile(
        inputPath,
        minWidth: width,
        minHeight: height,
        quality: 100,
        format: format,
      );
      if (data != null && data.length <= targetBytes) {
        return _Candidate(data, 100, scale);
      }
      return null;
    }

    _Candidate? best;
    var low = 1;
    var high = 100;

    for (var i = 0; i < 9; i++) {
      final mid = ((low + high) / 2).round();
      final data = await FlutterImageCompress.compressWithFile(
        inputPath,
        minWidth: width,
        minHeight: height,
        quality: mid,
        format: format,
      );
      if (data == null) continue;

      if (data.length <= targetBytes && mid >= qualityFloor) {
        best = _Candidate(data, mid, scale); // 记录达标的最高画质
        low = mid + 1;
      } else if (data.length <= targetBytes) {
        // 体积达标但画质低于下限：继续往上找更高质量
        low = mid + 1;
      } else {
        high = mid - 1;
      }
      if (low > high) break;
    }
    return best;
  }

  static Future<_Candidate> _fallback({
    required String inputPath,
    required int width,
    required int height,
    required CompressFormat format,
  }) async {
    final data = await _compressFile(
      inputPath,
      quality: format == CompressFormat.png ? 100 : 1,
      format: format,
      width: width,
      height: height,
    );
    if (data != null) {
      return _Candidate(data, 1, 1.0, false);
    }
    // 转码失败，退回原文件：标记为原始内容，后缀要按原格式取
    return _Candidate(await File(inputPath).readAsBytes(), 1, 1.0, true);
  }

  /// 按固定画质压缩（不做体积逼近）。
  /// PNG 无损时 quality 不生效，仅做格式转码。
  static Future<CompressOutcome> compressByQuality({
    required String inputPath,
    required int quality,
    required int width,
    required int height,
    OutFormat outFormat = OutFormat.keep,
  }) async {
    final originalBytes = await File(inputPath).length();
    final fmt = resolveFormat(inputPath, outFormat);
    final q = fmt == CompressFormat.png ? 100 : quality.clamp(1, 100);
    final data = await _compressFile(
      inputPath,
      quality: q,
      format: fmt,
      width: width,
      height: height,
    );
    if (data == null) {
      // 转码失败，退回原文件：后缀按原格式，避免名不符实
      final raw = await File(inputPath).readAsBytes();
      return CompressOutcome(
        bytes: raw,
        originalBytes: originalBytes,
        outputBytes: raw.length,
        reachedTarget: true,
        usedQuality: q,
        scale: 1.0,
        outFormat: outFormat,
        actualExt: sourceExt(inputPath) ?? 'jpg',
      );
    }
    return CompressOutcome(
      bytes: data,
      originalBytes: originalBytes,
      outputBytes: data.length,
      reachedTarget: true,
      usedQuality: q,
      scale: 1.0,
      outFormat: outFormat,
      actualExt: extOf(fmt),
    );
  }

  /// 预估文案：跟原型一致，取原图与目标中较小者。
  static String estimateText(int originalBytes, int targetKB) {
    final targetBytes = targetKB * 1024;
    return formatBytes(originalBytes < targetBytes ? originalBytes : targetBytes);
  }

  static String formatBytes(int bytes) {
    if (bytes < 1024 * 1024) {
      final kb = (bytes / 1024).round();
      return '$kb KB';
    }
    return '${(bytes / 1024 / 1024).toStringAsFixed(2)} MB';
  }
}

class _Candidate {
  final Uint8List bytes;
  final int quality;
  final double scale;

  /// 是否为"原文件字节的回退"（转码失败时）。true 时后缀要按原格式取。
  final bool isOriginal;

  const _Candidate(this.bytes, this.quality, this.scale, [this.isOriginal = false]);
}
