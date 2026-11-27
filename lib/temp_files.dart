import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:video_compress/video_compress.dart';

/// 临时文件管理：压缩/保存产生的中间文件分散在两个位置——
/// 1. 系统 cache 目录（本 App 的 lightpress_tmp 子目录 + 中转文件）
/// 2. video_compress 库的 getExternalFilesDir("video_compress") 目录
///
/// 清理时两个位置都要处理，否则视频转码产物会永久残留。
/// 安全边界：只删除这两个明确的应用私有目录内的文件。
/// 用户相册里的原图/原视频绝不在这两个目录，不会被误删。
class TempFiles {
  static String? _cache;
  static String? _own;
  static String? _videoCache;

  /// 应用包名（与 AndroidManifest / build.gradle 一致）。
  static const String packageName = 'com.qingya.lightpress';

  static String _norm(String p) => p.replaceAll('\\', '/');

  /// 系统 cache 目录。
  static Future<String> base() async {
    if (_cache != null) return _cache!;
    final d = await getTemporaryDirectory();
    _cache = _norm(d.path);
    return _cache!;
  }

  /// 本 App 自建的子目录，存放保存时的中转文件。
  static Future<String> own() async {
    if (_own != null) return _own!;
    final d = Directory('${await base()}/lightpress_tmp');
    if (!await d.exists()) await d.create(recursive: true);
    _own = _norm(d.path);
    return _own!;
  }

  /// video_compress 库的输出目录：
  /// getExternalFilesDir("video_compress") = <外部根>/Android/data/<包名>/files/video_compress
  static Future<String?> videoCacheDir() async {
    if (_videoCache != null) return _videoCache;
    try {
      final root = await getExternalStorageDirectory();
      if (root == null) return null;
      final d = Directory(
          '${_norm(root.path)}/Android/data/$packageName/files/video_compress');
      _videoCache = _norm(d.path);
      return _videoCache;
    } catch (_) {
      return null;
    }
  }

  /// 所有受管根目录。
  static Future<List<String>> roots() async {
    final list = <String>[await base()];
    final v = await videoCacheDir();
    if (v != null) list.add(v);
    return list;
  }

  /// 在本 App 目录内分配一个中转文件路径，文件名保持调用方给的原始名。
  static Future<String> allocate(String fileName) async {
    return '${await own()}/$fileName';
  }

  /// 路径是否位于任一受管目录内。
  static Future<bool> isManaged(String path) async {
    final normalized = _norm(File(path).absolute.path);
    for (final r in await roots()) {
      if (normalized.startsWith('$r/')) return true;
    }
    return false;
  }

  /// 只删除受管目录内的文件。相册原文件、外部路径都会被拒绝。
  static Future<void> remove(String path) async {
    try {
      if (!await isManaged(path)) return;
      final f = File(path);
      if (await f.exists()) await f.delete();
    } catch (_) {
      // 清理失败不影响主流程
    }
  }

  static Future<void> removeAll(Iterable<String> paths) async {
    for (final p in paths) {
      await remove(p);
    }
  }

  /// 统计受管目录内的文件数。
  static Future<int> fileCount() async {
    var n = 0;
    for (final root in await roots()) {
      try {
        final d = Directory(root);
        if (!await d.exists()) continue;
        await for (final entity in d.list(recursive: true)) {
          if (entity is File) n++;
        }
      } catch (_) {}
    }
    return n;
  }

  /// 统计受管目录内的总字节数。
  static Future<int> sizeBytes() async {
    var total = 0;
    for (final root in await roots()) {
      try {
        final d = Directory(root);
        if (!await d.exists()) continue;
        await for (final entity in d.list(recursive: true)) {
          if (entity is File) total += await entity.length();
        }
      } catch (_) {}
    }
    return total;
  }

  /// 清空受管目录（「清理缓存」用）。
  static Future<int> clearAll() async {
    var n = 0;
    for (final root in await roots()) {
      try {
        final d = Directory(root);
        if (!await d.exists()) continue;
        await for (final entity in d.list(recursive: true)) {
          if (entity is File) {
            await entity.delete();
            n++;
          }
        }
      } catch (_) {}
    }
    // 库自己也可能有残留，用官方接口再兜底一次
    try {
      await VideoCompress.deleteAllCache();
    } catch (_) {}
    return n;
  }
}
