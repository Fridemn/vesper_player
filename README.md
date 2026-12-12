# 暮音 Vesper

极简、纯离线、零网络权限的 Android 本地音频与 **WebVTT (`.vtt`) / LRC (`.lrc`)** 台词同步播放器（Flutter）。

## 核心功能

- **完全离线 · 零网络权限**：`AndroidManifest.xml` 显式移除 `INTERNET`、`ACCESS_NETWORK_STATE` 等一切网络权限，仅读取本地文件。
- **VTT & LRC 双格式原生支持**：
  - 自动匹配音频同目录下的同名文件（`track.vtt` / `track.lrc`）、双后缀文件（`track.mp3.vtt`）及语言后缀文件（`track.zh.vtt`），也支持手动关联外部字幕。
  - 智能离线解码（UTF-8 / UTF-16 / GBK / Shift-JIS），避免中文/日文台词乱码。
  - 自动合并 LRC 同时间戳双语行，支持 VTT 说话人标签 `<v Speaker>` 与多行台词。
- **沉浸式台词同步与精确定位**：
  - 点击任意一句台词精准跳转句首；支持上一句/下一句、单句复读、台词时间轴微调（±0.1s / ±0.5s）、字号与对齐调整。
  - 迷你播放条实时预览当前正在念出的台词。
- **助眠与后台播放**：
  - 后台播放与锁屏/通知栏/耳机线控（`audio_service` + `just_audio`）。
  - 播放进度自动记忆、倍速播放（0.75x–2.0x）、顺序/列表循环/单曲循环、睡眠定时（倒计时或播完本曲停止）。
- **自定义列表**：跨目录收藏、拖拽排序、左滑移除，全本地持久化。

## 在 WSL 中测试与构建

```bash
export PATH="$HOME/flutter/bin:$PATH"
export ANDROID_HOME="$HOME/Android"
export ANDROID_SDK_ROOT="$HOME/Android"

flutter analyze
flutter test
flutter build apk --release
```
