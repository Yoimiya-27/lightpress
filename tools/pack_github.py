# -*- coding: utf-8 -*-
"""生成 GitHub 公开仓库用的源码发布包（github_release/）。

特点：
- 完整源码 + release APK（用户要求公开仓库也带 APK）
- 全新的公开版 README（去掉软著/上架/占位符内容）
- .gitignore（排除缓存、本机配置、签名密钥）
- LICENSE（MIT）
- 不含：构建缓存、local.properties、.workbuddy、旧检查包、debug APK
"""
import os
import shutil

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "github_release")

EXCLUDE_DIRS = {
    "build", ".dart_tool", ".idea", ".gradle", ".kotlin",
    "Pods", ".git", "ephemeral", ".symlinks", "__pycache__",
}
EXCLUDE_FILES = {
    "local.properties", ".flutter-plugins-dependencies", ".flutter-plugins",
    # 含本机 Flutter SDK / 用户路径，公开仓库绝不能带
    "Generated.xcconfig", "flutter_export_environment.sh",
}
EXCLUDE_SUFFIX = (".iml", ".log", ".lock.tmp", ".pyc")


def copy_tree(src_dir, dst_dir):
    for dirpath, dirnames, filenames in os.walk(src_dir):
        rel = os.path.relpath(dirpath, src_dir)
        parts = [] if rel == "." else rel.split(os.sep)
        dirnames[:] = sorted(d for d in dirnames if d not in EXCLUDE_DIRS)
        target = dst_dir if rel == "." else os.path.join(dst_dir, rel)
        os.makedirs(target, exist_ok=True)
        for fn in sorted(filenames):
            if fn in EXCLUDE_FILES or fn.endswith(EXCLUDE_SUFFIX):
                continue
            shutil.copy2(os.path.join(dirpath, fn), os.path.join(target, fn))


README = """# 轻压 · 本地图片/视频压缩 App

一个纯本地、无广告、无网络请求的 Android 小工具。图片、GIF 动图、视频都能压，**文件不上传服务器**，离线可用。

## 功能

- **图片压缩**：多选批量、按目标体积（KB/MB）或按画质压缩、JPG/PNG/WEBP 转换、**保留 EXIF 拍摄时间**（压缩后相册排序不变，可放心删原图腾空间）
- **GIF 压缩**：减帧/缩放/降色，保动画，时长基本不变
- **视频压缩**：多选批量、按档位或目标体积压缩、原生编解码
- **共用**：暗色模式（跟随系统 / 浅色 / 深色）、压缩进度、一键分享、从相册分享进来直接压缩、内容指纹去重、自定义文件名

## 技术栈

Flutter 3 / Dart，一套代码可覆盖 Android 与 iOS（当前仓库只出 Android 包）。主要依赖：`flutter_image_compress`、`video_compress`、`gal`、`image`、`image_picker`、`share_plus`、`receive_sharing_intent`。

## 目录

```
.
├── lib/                      # 可编译的 Flutter 工程源码
├── android/ ios/             # 平台工程
├── assets/                   # 图标素材
├── test/                     # 单元测试
├── releases/                 # release APK（1.6.8）
├── web/                      # 在线版图片压缩网页（无需安装，浏览器打开即用）
└── tools/                    # 打包脚本
```

## 编译

需要 Flutter SDK（3.x）+ Android SDK（compileSdk 37）+ JDK 17：

```bash
flutter pub get
flutter analyze
flutter test
flutter build apk --release
```

产物在 `build/app/outputs/flutter-apk/app-release.apk`。

> Windows 上若 `flutter build` 因符号链接报错，开启系统「开发人员模式」后再试；或用 `flutter build apk --release --no-pub` 跳过 pub 阶段。

## 在线版

不想装 App 可以直接用网页版（纯前端，图片本地压缩）：见 `web/index.html`，或部署后的分享链接。

## 许可

MIT License，详见 [LICENSE](LICENSE)。
"""

GITIGNORE = """# Flutter / Dart
.dart_tool/
.packages
.pub-cache/
.pub/
build/
.flutter-plugins
.flutter-plugins-dependencies
*.log

# IDE
.idea/
.vscode/
*.iml

# 本机配置（含 SDK 路径，切勿提交）
android/local.properties
ios/Flutter/Generated.xcconfig
ios/Flutter/flutter_export_environment.sh

# 签名密钥（切勿提交）
*.jks
*.keystore
android/key.properties

# OS
.DS_Store
Thumbs.db
"""

LICENSE = """MIT License

Copyright (c) 2026 轻压 contributors

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
"""


def main():
    if os.path.exists(OUT):
        shutil.rmtree(OUT)
    os.makedirs(OUT)

    # 1) 完整源码工程（lightpress_app 根目录内容直接放到仓库根）
    copy_tree(os.path.join(ROOT, "lightpress_app"), OUT)

    # 2) Web 版
    os.makedirs(os.path.join(OUT, "web"), exist_ok=True)
    shutil.copy2(os.path.join(ROOT, "web", "index.html"),
                 os.path.join(OUT, "web", "index.html"))

    # 3) release APK
    os.makedirs(os.path.join(OUT, "releases"), exist_ok=True)
    shutil.copy2(os.path.join(ROOT, "lightpress-release.apk"),
                 os.path.join(OUT, "releases", "lightpress-release-v1.6.8.apk"))

    # 4) 打包工具（只留 GitHub 包自己的脚本，避免混淆）
    os.makedirs(os.path.join(OUT, "tools"), exist_ok=True)
    shutil.copy2(os.path.abspath(__file__), os.path.join(OUT, "tools", "pack_github.py"))

    # 5) 文档
    with open(os.path.join(OUT, "README.md"), "w", encoding="utf-8") as f:
        f.write(README)
    with open(os.path.join(OUT, ".gitignore"), "w", encoding="utf-8") as f:
        f.write(GITIGNORE)
    with open(os.path.join(OUT, "LICENSE"), "w", encoding="utf-8") as f:
        f.write(LICENSE)

    count = sum(len(files) for _, _, files in os.walk(OUT))
    size = sum(os.path.getsize(os.path.join(dp, f))
               for dp, _, files in os.walk(OUT) for f in files)
    print(f"GitHub 包已生成: {OUT}")
    print(f"文件数: {count} | 体积: {size / 1024 / 1024:.1f} MB")


if __name__ == "__main__":
    main()
