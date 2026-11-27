import 'package:flutter/material.dart';

import 'theme.dart';

/// 应用内隐私政策页。完整版见上线材料/隐私政策.html（备案与商店填的是那个公网链接）。
/// 这里展示与线上版一致的要点，满足"设置/关于页可一键访问"的合规要求。
class PrivacyPage extends StatelessWidget {
  const PrivacyPage({super.key});

  static const _sections = <(String, String)>[
    (
      '一、我们是谁',
      '「轻压」由个人开发者独立开发运营，是一款在手机本地完成图片、GIF 与视频压缩的工具。'
      '本软件不设置账号体系，无需注册登录。联系方式与投诉渠道见文末。'
    ),
    (
      '二、核心原则',
      '本软件不申请网络权限、不连接服务器、不上传任何文件、不集成广告或统计分析服务。'
      '你选择的照片、GIF、视频始终保存在设备内，压缩由手机本地编解码能力完成。'
    ),
    (
      '三、收集与使用清单',
      '图片压缩：读取你主动选择的图片，仅压缩期间处理，调用读图权限，仅在你选择文件后使用。\n'
      'GIF 压缩：读取你主动选择的 GIF，本地抽帧与编码，调用读图权限。\n'
      '视频压缩：读取你主动选择的视频，调用系统原生编解码，调用读视频权限。\n'
      '保存结果：把压缩结果写入系统相册，调用写存储权限（Android 9 及以下），仅在你点击保存后使用。\n'
      '压缩参数：目标大小、画质、格式仅存当前内存，不落盘、不上传。\n'
      '我们不收集设备标识、位置、通讯录、短信、通话记录、相机、麦克风、应用列表等任何信息。'
    ),
    (
      '四、第三方 SDK',
      'flutter_image_compress、image_picker、gal、path_provider、video_compress、image 均为本地功能组件，'
      '不收集个人信息、不联网、不含广告或统计。'
    ),
    (
      '五、保存期限',
      '原始文件始终在你的相册中，本软件不复制、不保留。压缩参数关闭应用即释放。'
      '压缩临时文件在保存到相册成功后由本软件主动删除；删除任务或清空列表时同步清理。'
      '结果文件由你在相册中自行管理。本软件不保留历史记录、不建立用户档案、不备份到云端。'
    ),
    (
      '六、你的权利',
      '查阅与复制：在你的相册中随时查看、复制、转发。\n'
      '删除：在相册中删除相应文件；清除全部数据可直接卸载本软件，卸载会一并删除应用数据。\n'
      '撤回同意：在系统「设置 → 应用 → 轻压 → 权限」中关闭相应权限。\n'
      '注销账号：本软件无账号体系，无需注销。\n'
      '投诉举报：通过下方联系方式提交，我们承诺 15 个工作日内答复。'
    ),
    (
      '七、未成年人保护',
      '本软件为通用工具类应用，不面向不满十四周岁的未成年人，也不收集任何个人信息。'
    ),
    (
      '八、政策更新',
      '政策更新后会修改生效日期与版本号；涉及处理方式实质变化时，会在应用内弹窗告知并重新征得同意。'
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('隐私政策')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
        children: [
          const Text(
            '轻压 隐私政策',
            style: TextStyle(fontSize: 19, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 6),
          Text(
            '版本 V1.0　生效日期：2026 年 11 月 23 日',
            style: TextStyle(fontSize: 12, color: ink3),
          ),
          const SizedBox(height: 16),
          for (final s in _sections) ...[
            Text(s.$1,
                style: TextStyle(
                    fontSize: 14, fontWeight: FontWeight.w600, color: tiffanyDeep)),
            const SizedBox(height: 6),
            Text(s.$2,
                style: TextStyle(fontSize: 13, color: ink2, height: 1.65)),
            const SizedBox(height: 18),
          ],
          Text(
            '依据：《个人信息保护法》《网络安全法》《网络数据安全管理条例》'
            '《App 违法违规收集使用个人信息行为认定方法》及 2026 年相关新规。',
            style: TextStyle(fontSize: 11, color: ink3, height: 1.5),
          ),
        ],
      ),
    );
  }
}
