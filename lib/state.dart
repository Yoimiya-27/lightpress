import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:gal/gal.dart';
import 'package:image_picker/image_picker.dart';
import 'package:share_plus/share_plus.dart';
import 'package:video_compress/video_compress.dart';

import 'completion.dart';
import 'compressor.dart';
import 'gif_compressor.dart';
import 'notice.dart';
import 'progress.dart';
import 'temp_files.dart';
import 'video_compressor.dart';

/// 图片压缩模式：按目标体积 / 按画质。
enum SizeMode { target, quality }

/// 图片体积单位：KB / MB。
enum PhotoUnit { kb, mb }

extension PhotoUnitBytes on PhotoUnit {
  int get bytesPerUnit {
    switch (this) {
      case PhotoUnit.kb:
        return 1024;
      case PhotoUnit.mb:
        return 1024 * 1024;
    }
  }
}

/// 视频压缩模式：按目标体积 / 按档位。
enum VideoMode { target, preset }

/// 单张图片的处理记录。
class PhotoItem {
  final String path;
  final Uint8List preview;
  final int originalBytes;
  final int width;
  final int height;
  CompressOutcome? outcome;
  GifOutcome? gifOutcome;
  String? customName;
  final bool isGif;
  final String fingerprint;

  PhotoItem({
    required this.path,
    required this.preview,
    required this.originalBytes,
    required this.width,
    required this.height,
    required this.isGif,
    required this.fingerprint,
  });
}

/// 单个视频的处理记录。
class VideoItem {
  final String path;
  final int originalBytes;
  final String durationText;
  final Uint8List? thumb;
  VideoOutcome? outcome;
  String? customName;
  final String fingerprint;

  VideoItem({
    required this.path,
    required this.originalBytes,
    required this.durationText,
    required this.thumb,
    required this.fingerprint,
  });
}

/// 图片页状态：全局单例，切 tab / 切后台都不销毁。
class PhotoStore extends ChangeNotifier {
  static final PhotoStore instance = PhotoStore._();
  PhotoStore._();

  static const int defaultKB = 200;

  final List<PhotoItem> items = [];
  SizeMode mode = SizeMode.target;
  PhotoUnit unit = PhotoUnit.kb;
  int quality = 80;
  OutFormat outFormat = OutFormat.keep;
  String targetText = '';
  bool busy = false;
  bool saving = false;
  int doneCount = 0;
  bool _cancelRequested = false;

  /// 目标体积的权威值（字节）。输入框文字只是显示层，
  /// 切换单位时换算显示而不丢精度，避免「30KB 切 MB 变 0.0、回落到默认 200KB」。
  int _targetBytes = defaultKB * 1024;

  int get targetBytes => _targetBytes;
  int get targetKB => (_targetBytes / 1024).round().clamp(1, 102400);

  bool get hasResults =>
      items.any((it) => it.outcome != null || it.gifOutcome != null);

  /// 把字节数按指定单位格式化成输入框文字。
  static String formatTargetFor(int bytes, PhotoUnit u) {
    if (u == PhotoUnit.mb) {
      final mb = bytes / (1024 * 1024);
      if (mb < 0.1) return mb.toStringAsFixed(2);
      if ((mb - mb.roundToDouble()).abs() < 0.001) return mb.round().toString();
      return mb.toStringAsFixed(2);
    }
    return (bytes / 1024).round().toString();
  }

  void setMode(SizeMode m) {
    if (busy) return; // 压缩/保存中不允许改参数，避免清掉已完成的结果
    mode = m;
    _clearOutcomes();
    notifyListeners();
  }

  /// 切换单位：目标字节不变，只把显示值换算过去。
  void setUnit(PhotoUnit u) {
    if (busy || u == unit) return;
    unit = u;
    targetText = formatTargetFor(_targetBytes, u);
    notifyListeners();
  }

  void setTargetKB(int kb, PhotoUnit u) {
    if (busy) return;
    unit = u;
    _targetBytes = (kb * 1024).clamp(1024, 1024 * 1024 * 1024);
    targetText = formatTargetFor(_targetBytes, u);
    _clearOutcomes();
    notifyListeners();
  }

  void setQuality(int q) {
    if (busy) return;
    quality = q;
    _clearOutcomes();
    notifyListeners();
  }

  void setFormat(OutFormat f) {
    if (busy) return;
    outFormat = f;
    _clearOutcomes();
    notifyListeners();
  }

  void updateTargetText(String text) {
    if (busy) return;
    targetText = text;
    final v = double.tryParse(text.trim());
    if (v != null && v > 0) {
      _targetBytes =
          (v * unit.bytesPerUnit).round().clamp(1024, 1024 * 1024 * 1024);
    }
    // 输入为空或非法时保留上一个有效目标，不悄悄回落到默认值
    _clearOutcomes();
    notifyListeners();
  }

  void _clearOutcomes() {
    for (final it in items) {
      it.outcome = null;
      it.gifOutcome = null;
    }
  }

  /// 追加选图：新选的加到已有列表末尾，按内容指纹去重，不覆盖旧图。
  Future<void> addImages() async {
    try {
      final List<XFile> picked = await ImagePicker().pickMultiImage();
      if (picked.isEmpty) return;
      await addFiles(picked);
    } on PlatformException catch (e) {
      Notice.info(e.code == 'photo_access_denied'
          ? '需要相册权限才能选择照片'
          : '读取照片失败，请重试');
    } catch (_) {
      Notice.info('读取照片失败，请重试');
    }
  }

  /// 把外部传入的图片文件（系统选择器或从相册分享来的）加入待处理列表。
  Future<void> addFiles(List<XFile> picked) async {
    if (picked.isEmpty) return;
    try {
      final existing = items.map((e) => e.fingerprint).toSet();
      var added = 0;
      var skipped = 0;
      for (final file in picked) {
        try {
          final bytes = await File(file.path).readAsBytes();
          final fp = _fingerprint(bytes);
          if (existing.contains(fp)) {
            skipped++;
            continue;
          }
          int w = 0;
          int h = 0;
          if (!GifCompressor.isGif(file.path)) {
            try {
              final codec = await ui.instantiateImageCodec(bytes);
              final frame = await codec.getNextFrame();
              w = frame.image.width;
              h = frame.image.height;
              frame.image.dispose();
              codec.dispose();
            } catch (_) {}
          }
          items.add(PhotoItem(
            path: file.path,
            preview: bytes,
            originalBytes: bytes.length,
            width: w,
            height: h,
            isGif: GifCompressor.isGif(file.path),
            fingerprint: fp,
          ));
          existing.add(fp);
          added++;
        } catch (_) {}
      }
      if (skipped > 0) {
        Notice.info('已跳过 $skipped 张重复图片');
      } else if (added == 0 && picked.isNotEmpty) {
        Notice.warn('这些图片都读不出来');
      }
      notifyListeners();
    } on PlatformException catch (e) {
      Notice.info(e.code == 'photo_access_denied'
          ? '需要相册权限才能选择照片'
          : '读取照片失败，请重试');
    } catch (_) {
      Notice.info('读取照片失败，请重试');
    }
  }

  void removeAt(int index) {
    if (index < 0 || index >= items.length) return;
    items.removeAt(index);
    notifyListeners();
  }

  void clearAll() {
    items.clear();
    doneCount = 0;
    notifyListeners();
  }

  void setCustomName(PhotoItem item, String? name) {
    item.customName = _safeName(name);
    notifyListeners();
  }

  /// 请求取消当前压缩（在每一项之间检查，不会中断正在处理的那一项）。
  void cancel() {
    if (!busy) return;
    _cancelRequested = true;
    notifyListeners();
  }

  /// 压缩任务在 store 内执行，切 tab / 切后台都不受影响。
  Future<void> compress() async {
    if (items.isEmpty) {
      Notice.info('请先选择照片');
      return;
    }
    busy = true;
    _cancelRequested = false;
    doneCount = 0;
    for (final it in items) {
      it.outcome = null;
      it.gifOutcome = null;
    }
    TaskProgress.instance.photo.start('图片');
    notifyListeners();

    final snapshotMode = mode;
    final snapshotKB = targetKB;
    final snapshotQuality = quality;
    final snapshotFormat = outFormat;
    final total = items.length;

    var allReached = true;
    var failed = 0;
    for (final it in items) {
      if (_cancelRequested) break;
      try {
        if (it.isGif) {
          final gifResult = snapshotMode == SizeMode.target
              ? await GifCompressor.compressToTarget(
                  inputPath: it.path,
                  targetBytes: snapshotKB * 1024,
                )
              : await GifCompressor.compressByQuality(
                  inputPath: it.path,
                  quality: snapshotQuality,
                );
          it.gifOutcome = gifResult;
          if (!gifResult.reachedTarget) allReached = false;
        } else {
          final result = snapshotMode == SizeMode.target
              ? await PhotoCompressor.compress(
                  inputPath: it.path,
                  targetKB: snapshotKB,
                  width: it.width,
                  height: it.height,
                  outFormat: snapshotFormat,
                )
              : await PhotoCompressor.compressByQuality(
                  inputPath: it.path,
                  quality: snapshotQuality,
                  width: it.width,
                  height: it.height,
                  outFormat: snapshotFormat,
                );
          it.outcome = result;
          if (!result.reachedTarget) allReached = false;
        }
      } catch (_) {
        it.outcome = null;
        it.gifOutcome = null;
        allReached = false;
        failed++;
      }
      doneCount++;
      TaskProgress.instance.photo.update(doneCount / total);
      notifyListeners();
    }

    // 只有"取消了但还没处理完全部"才算中途取消；取消来晚了、其实已全部完成，
    // 就按正常完成处理，不误导用户。
    final cancelled = _cancelRequested && doneCount < total;

    busy = false;
    _cancelRequested = false;
    TaskProgress.instance.photo.finish();
    notifyListeners();

    if (cancelled) {
      // 未处理到的项 outcome 本就为 null，保存时会自动跳过，不会存进半成品
      Notice.info('已取消压缩，完成的 $doneCount/$total 张可保存');
      return;
    }
    if (snapshotMode == SizeMode.target && !allReached) {
      Notice.warn('部分文件已压到最小，仍略大于目标值');
    }
    // 全局居中完成提示（无论当前在哪个 tab 都能看到）
    Completion.show(
      title: failed == 0 ? '图片压缩完成' : '图片压缩结束',
      subtitle: failed == 0
          ? '$total 张已处理，可以保存了'
          : '$total 张中 $failed 张失败，其余可保存',
      success: failed == 0,
    );
  }

  /// 实际可保存的数量（只算有压缩结果的项）。
  int get saveableCount =>
      items.where((it) => it.outcome != null || it.gifOutcome != null).length;

  Future<void> saveAll() async {
    final targets = items
        .where((it) => it.outcome != null || it.gifOutcome != null)
        .toList();
    if (targets.isEmpty) {
      Notice.info('还没有可保存的结果，请先压缩');
      return;
    }

    saving = true;
    notifyListeners();
    final succeeded = <PhotoItem>[];
    var failed = 0;
    try {
      for (var i = 0; i < targets.length; i++) {
        final it = targets[i];
        final gif = it.gifOutcome;
        final outcome = it.outcome;
        // 后缀用实际输出格式，不能用用户选择的格式（避免内容与后缀不符）
        final ext = gif != null ? 'gif' : outcome!.actualExt;
        final bytes = gif != null ? gif.bytes : outcome!.bytes;
        String? tempPath;
        try {
          // 文件名照用户自定义名，但放在受管临时目录，便于清理
          final custom = (it.customName != null && it.customName!.trim().isNotEmpty)
              ? it.customName!.trim()
              : '轻压_${DateTime.now().microsecondsSinceEpoch}_${i + 1}';
          tempPath = await TempFiles.allocate('$custom.$ext');
          await File(tempPath).writeAsBytes(bytes, flush: true);
          await Gal.putImage(tempPath);
          succeeded.add(it);
        } catch (_) {
          // 单项失败不影响其余项，保留在列表里供重试
          failed++;
        } finally {
          // 无论成功失败，中转文件都不再需要（结果已在相册 / bytes 在内存）
          if (tempPath != null) await TempFiles.remove(tempPath);
        }
      }
    } catch (_) {
      failed = targets.length - succeeded.length;
    }

    // 只移除已成功保存的项；未压缩的和失败的都保留，避免漏档与重复保存
    items.removeWhere(succeeded.contains);
    doneCount = 0;
    saving = false;
    notifyListeners();

    if (succeeded.isEmpty) {
      Notice.warn('保存失败，请检查相册权限');
    } else if (failed > 0) {
      Notice.warn('已保存 ${succeeded.length} 张，$failed 张失败可重试');
    } else {
      Notice.info('已保存 ${succeeded.length} 张到相册');
    }
  }

  /// 一键分享单张压缩结果（调系统分享面板，不上传）。
  /// 中转文件放受管临时目录，分享面板返回后清理。
  Future<void> shareAt(int index) async {
    if (index < 0 || index >= items.length) return;
    final it = items[index];
    final gif = it.gifOutcome;
    final outcome = it.outcome;
    if (gif == null && outcome == null) {
      Notice.info('请先压缩这张图片');
      return;
    }
    final ext = gif != null ? 'gif' : outcome!.actualExt;
    final bytes = gif != null ? gif.bytes : outcome!.bytes;
    final base = (it.customName?.trim().isNotEmpty ?? false)
        ? it.customName!.trim()
        : '轻压_${DateTime.now().microsecondsSinceEpoch}';
    String? tempPath;
    try {
      tempPath = await TempFiles.allocate('$base.$ext');
      await File(tempPath).writeAsBytes(bytes, flush: true);
      await Share.shareXFiles([XFile(tempPath, name: '$base.$ext')]);
    } catch (_) {
      Notice.warn('分享失败，可先保存到相册再分享');
    } finally {
      if (tempPath != null) await TempFiles.remove(tempPath);
    }
  }
}

/// 视频页状态：全局单例，支持多选批量。
class VideoStore extends ChangeNotifier {
  static final VideoStore instance = VideoStore._();
  VideoStore._();

  final List<VideoItem> items = [];
  VideoMode mode = VideoMode.preset;
  int presetIndex = 1;
  SizeUnit unit = SizeUnit.mb;
  String targetText = '';
  VideoOutFormat outFormat = VideoOutFormat.keep;
  bool busy = false;
  bool saving = false;
  double progress = 0; // 0-100 总进度
  int doneCount = 0;
  bool _cancelRequested = false;

  /// 目标体积的权威值（字节），输入框文字只是显示层。
  int _targetBytes = 50 * 1024 * 1024;

  bool get hasResults => items.any((it) => it.outcome != null);
  int get saveableCount => items.where((it) => it.outcome != null).length;

  int get targetBytes => _targetBytes;

  /// 把字节数按指定单位格式化成输入框文字。
  static String formatTargetFor(int bytes, SizeUnit u) {
    final v = bytes / u.bytesPerUnit;
    if ((v - v.roundToDouble()).abs() < 0.001) return v.round().toString();
    return v.toStringAsFixed(2);
  }

  /// 单位可达性基于列表里最大的视频（最保守，保证目标对所有视频都有意义）。
  int get maxBytes => items.isEmpty
      ? 0
      : items.map((e) => e.originalBytes).reduce((a, b) => a > b ? a : b);

  void setMode(VideoMode m) {
    if (busy) return;
    mode = m;
    _clearOutcomes();
    notifyListeners();
  }

  void setPreset(int i) {
    if (busy) return;
    presetIndex = i;
    _clearOutcomes();
    notifyListeners();
  }

  void setUnit(SizeUnit u) {
    if (busy || u == unit) return;
    if (items.isNotEmpty &&
        !VideoCompressor.isUnitReachable(originalBytes: maxBytes, unit: u)) {
      Notice.info(VideoCompressor.unitHintText(
        originalBytes: maxBytes,
        unit: u,
      ));
      return;
    }
    unit = u;
    // 目标字节不变，只换算显示；单位语义变了，旧结果不再对应新显示，清掉
    targetText = formatTargetFor(_targetBytes, u);
    _clearOutcomes();
    notifyListeners();
  }

  void setFormat(VideoOutFormat f) {
    if (busy) return;
    outFormat = f;
    _clearOutcomes();
    notifyListeners();
  }

  void updateTargetText(String text) {
    if (busy) return;
    targetText = text;
    final v = double.tryParse(text.trim());
    if (v != null && v > 0) {
      _targetBytes =
          (v * unit.bytesPerUnit).round().clamp(1024, 1024 * 1024 * 1024 * 64);
    }
    // 输入为空或非法时保留上一个有效目标
    _clearOutcomes();
    notifyListeners();
  }

  void setCustomName(VideoItem item, String? name) {
    item.customName = _safeName(name);
    notifyListeners();
  }

  void _clearOutcomes() {
    for (final it in items) {
      it.outcome = null;
    }
  }

  /// 追加选视频：pickMultiVideo 多选，按内容采样指纹去重。
  Future<void> addVideos() async {
    try {
      final List<XFile> picked = await ImagePicker().pickMultiVideo();
      if (picked.isEmpty) return;

      final existing = items.map((e) => e.fingerprint).toSet();
      final wasEmpty = items.isEmpty; // 只有首次添加才设默认目标
      var added = 0;
      var skipped = 0;
      for (final file in picked) {
        try {
          final size = await File(file.path).length();
          // 内容采样指纹：同一视频即使系统每次给的临时路径不同也能识别
          final fp = await _videoFingerprint(file.path, size);
          if (existing.contains(fp)) {
            skipped++;
            continue;
          }
          String duration = '';
          Uint8List? thumbBytes;
          try {
            final info = await VideoCompressor.getInfo(file.path);
            final ms = info.duration ?? 0;
            final sec = (ms / 1000).round();
            duration = '${sec ~/ 60}:${(sec % 60).toString().padLeft(2, '0')}';
          } catch (_) {}
          try {
            thumbBytes = await VideoCompressor.thumbnail(file.path);
          } catch (_) {}

          items.add(VideoItem(
            path: file.path,
            originalBytes: size,
            durationText: duration,
            thumb: thumbBytes,
            fingerprint: fp,
          ));
          existing.add(fp);
          added++;
        } catch (_) {}
      }
      // 仅首次添加时给默认目标（原视频体积的一半），追加时不覆盖用户手动设置
      if (wasEmpty && items.isNotEmpty) {
        final half = (maxBytes ~/ 2).clamp(1024, 1 << 62);
        unit = half >= 1024 * 1024 * 1024
            ? SizeUnit.gb
            : half >= 1024 * 1024
                ? SizeUnit.mb
                : SizeUnit.kb;
        _targetBytes = half;
        targetText = formatTargetFor(half, unit);
      }
      if (skipped > 0) Notice.info('已跳过 $skipped 个重复视频');
      else if (added == 0 && picked.isNotEmpty) Notice.warn('这些视频都读不出来');
      notifyListeners();
    } on PlatformException catch (e) {
      Notice.info(e.code == 'photo_access_denied'
          ? '需要相册权限才能选择视频'
          : '读取视频失败，请重试');
    } catch (_) {
      Notice.info('读取视频失败，请重试');
    }
  }

  void removeAt(int index) {
    if (index < 0 || index >= items.length) return;
    final removed = items.removeAt(index);
    // 删除条目时一并清理它关联的临时压缩产物（原样复用的原文件不动）
    final out = removed.outcome;
    if (out != null && out.isTemp) TempFiles.remove(out.outputPath);
    notifyListeners();
  }

  void clearAll() {
    for (final it in items) {
      final out = it.outcome;
      if (out != null && out.isTemp) TempFiles.remove(out.outputPath);
    }
    items.clear();
    doneCount = 0;
    progress = 0;
    notifyListeners();
  }

  /// 请求取消：真正中断正在进行的原生视频压缩，并在下一个视频前跳出循环。
  void cancel() {
    if (!busy) return;
    _cancelRequested = true;
    VideoCompress.cancelCompression();
    notifyListeners();
  }

  Future<void> compress() async {
    if (items.isEmpty) {
      Notice.info('请先选择视频');
      return;
    }
    busy = true;
    _cancelRequested = false;
    progress = 0;
    doneCount = 0;
    for (final it in items) {
      it.outcome = null;
    }
    TaskProgress.instance.video.start('视频');
    notifyListeners();

    final snapshotMode = mode;
    final snapshotPreset = presetIndex;
    final snapshotFormat = outFormat;
    final snapshotTarget = targetBytes;
    final total = items.length;

    var failed = 0;
    var anyNotReached = false;
    var skippedSmall = 0;
    for (var i = 0; i < items.length; i++) {
      if (_cancelRequested) break;
      final it = items[i];
      void onProgress(double p) {
        // 总进度 = (已完成数 + 当前视频内部进度) / 总数
        progress = ((doneCount + p / 100) / total * 100).clamp(0.0, 100.0);
        TaskProgress.instance.video.update(progress / 100);
        notifyListeners();
      }

      // 按大小模式下，文件本来就小于目标 → 无需压缩，不产出结果
      // 避免"缩小 0%"的假压缩，也避免保存时把原视频重复存一份
      if (snapshotMode == VideoMode.target && it.originalBytes <= snapshotTarget) {
        it.outcome = null;
        skippedSmall++;
        doneCount++;
        TaskProgress.instance.video.update(doneCount / total);
        notifyListeners();
        continue;
      }

      try {
        final VideoOutcome result;
        if (snapshotMode == VideoMode.preset) {
          result = await VideoCompressor.compressByPreset(
            inputPath: it.path,
            presetIndex: snapshotPreset,
            outFormat: snapshotFormat,
            onProgress: onProgress,
          );
        } else {
          result = await VideoCompressor.compressToTarget(
            inputPath: it.path,
            targetBytes: it.originalBytes <= snapshotTarget
                ? it.originalBytes
                : snapshotTarget,
            outFormat: snapshotFormat,
            onProgress: onProgress,
          );
        }
        it.outcome = result;
        if (!result.reachedTarget) anyNotReached = true;
      } catch (_) {
        it.outcome = null;
        // 取消导致的中断不算失败，也不要计入已完成
        if (_cancelRequested) break;
        failed++;
      }
      doneCount++;
      progress = (doneCount / total * 100).clamp(0.0, 100.0);
      TaskProgress.instance.video.update(doneCount / total);
      notifyListeners();
    }

    final cancelled = _cancelRequested && doneCount < total;

    busy = false;
    _cancelRequested = false;
    TaskProgress.instance.video.finish();
    notifyListeners();

    final saveable = items.where((it) => it.outcome != null).length;
    if (cancelled) {
      Notice.info('已取消压缩，$saveable 个可保存');
      return;
    }
    if (skippedSmall > 0) {
      Notice.info('$skippedSmall 个视频已小于目标，无需压缩');
    }
    if (snapshotMode == VideoMode.target && anyNotReached) {
      Notice.warn('部分视频已压到最小，仍略大于目标值');
    }
    Completion.show(
      title: failed == 0 ? '视频压缩完成' : '视频压缩结束',
      subtitle: saveable > 0
          ? '$saveable 个可保存${failed > 0 ? '，$failed 个失败' : ''}'
          : '没有可保存的结果',
      success: failed == 0 && saveable > 0,
    );
  }

  Future<void> saveAll() async {
    final targets = items.where((it) => it.outcome != null).toList();
    if (targets.isEmpty) {
      Notice.info('还没有可保存的结果，请先压缩');
      return;
    }

    saving = true;
    notifyListeners();
    final succeeded = <VideoItem>[];
    var failed = 0;
    try {
      for (var i = 0; i < targets.length; i++) {
        final it = targets[i];
        final result = it.outcome!;
        final base = (it.customName != null && it.customName!.trim().isNotEmpty)
            ? it.customName!.trim()
            : '轻压_${DateTime.now().microsecondsSinceEpoch}_${i + 1}';
        String? savedPath;
        try {
          savedPath = await TempFiles.allocate('$base.${result.ext}');
          await File(result.outputPath).copy(savedPath);
          await Gal.putVideo(savedPath);
          succeeded.add(it);
        } catch (_) {
          // 单项失败保留在列表里，重试时不会重复保存已成功的项
          failed++;
        } finally {
          // 保存副本不再需要（结果已在相册）；压缩产物稍后单独处理
          if (savedPath != null) await TempFiles.remove(savedPath);
        }
        // 压缩产物是系统临时文件且保存成功 → 删除，释放缓存
        // isTemp=false 表示原样复用的用户原视频，绝不删除
        if (result.isTemp && succeeded.contains(it)) {
          await TempFiles.remove(result.outputPath);
        }
      }
    } catch (_) {
      failed = targets.length - succeeded.length;
    }

    items.removeWhere(succeeded.contains);
    doneCount = 0;
    progress = 0;
    saving = false;
    notifyListeners();

    if (succeeded.isEmpty) {
      Notice.warn('保存失败，请检查相册权限');
    } else if (failed > 0) {
      Notice.warn('已保存 ${succeeded.length} 个，$failed 个失败可重试');
    } else {
      Notice.info('已保存 ${succeeded.length} 个视频到相册');
    }
  }
}

/// 图片内容指纹：长度 + 均匀采样的若干字节混合，稳定且足够区分重复图片。
String _fingerprint(Uint8List bytes) {
  final len = bytes.length;
  var h = 0x811c9dc5;
  void mix(int v) {
    h ^= v;
    h = (h * 0x01000193) & 0xffffffff;
  }

  mix(len);
  final step = len > 512 ? (len ~/ 512).clamp(1, 1 << 30) : 1;
  for (var i = 0; i < len; i += step) {
    mix(bytes[i]);
  }
  final tailStart = len > 32 ? len - 32 : 0;
  for (var i = tailStart; i < len; i++) {
    mix(bytes[i]);
  }
  return '${len.toString().padLeft(8, '0')}_${h.toRadixString(16)}';
}

/// 视频内容指纹：只读文件头/尾各 64KB + 文件大小，不加载整个视频。
/// 同一视频即使系统每次给的临时路径不同，指纹也一致（解决重复添加）。
Future<String> _videoFingerprint(String path, int size) async {
  var h = 0x811c9dc5; // FNV offset basis
  void mix(int v) {
    h ^= v;
    h = (h * 0x01000193) & 0xffffffff; // FNV prime
  }

  mix(size);
  const sample = 64 * 1024;
  final raf = await File(path).open();
  try {
    // 头部
    final head = await raf.read(sample);
    for (final b in head) {
      mix(b);
    }
    // 尾部
    if (size > sample) {
      await raf.setPosition(size - sample);
      final tail = await raf.read(sample);
      for (final b in tail) {
        mix(b);
      }
    }
  } finally {
    await raf.close();
  }
  return '${size.toString().padLeft(10, '0')}_${h.toRadixString(16)}';
}

/// 清洗用户输入的文件名：去掉路径分隔符与非法字符，去掉末尾已有扩展名
/// （保存时会再拼实际格式后缀，避免 a.jpg.jpg）。
String? _safeName(String? name) {
  var s = (name ?? '').trim();
  if (s.isEmpty) return null;
  // 去掉文件系统非法字符
  s = s.replaceAll(RegExp(r'[\\/:*?"<>|\r\n\t]'), '_');
  // 去掉首尾的点/空格（Windows/Android 都可能出问题）
  s = s.replaceAll(RegExp(r'^[.\s]+|[.\s]+$'), '');
  if (s.isEmpty) return null;
  // 末尾若是已知扩展名则去掉，保存时会按实际格式补回
  s = s.replaceAll(RegExp(r'\.(jpg|jpeg|png|webp|gif|mp4|mov|m4v)$', caseSensitive: false), '');
  return s.isEmpty ? null : s;
}
