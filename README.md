# 轻压 · 本地图片/视频压缩 App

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
