# 暮音 Vesper

极简、纯离线、零网络权限的 Android 本地音频与 **WebVTT (`.vtt`) / LRC (`.lrc`)** 台词同步播放器（Flutter）。

## 核心功能

- **完全离线 · 零网络权限**：`AndroidManifest.xml` 显式移除 `INTERNET`、`ACCESS_NETWORK_STATE`、`ACCESS_WIFI_STATE` 等全部网络权限，仅读取本地文件。
- **保留实际目录划分（自动按目录建表）**：选择根目录后，按子目录结构自动生成独立的目录列表卡片，点进任意目录仅展示与播放该目录下的音频，不把不同目录混入同一个大列表。
- **音乐相册背景轮播（横/竖屏自适应）**：自动收集音频同目录（及纯图片附属插画子目录如 `CG/`）内的全部图片，在播放页作为背景淡入淡出轮播；按图片宽高比自动切换横屏分栏相册与竖屏沉浸画面，支持左右滑动切图、轮播间隔与压暗调节。
- **VTT & LRC 双格式原生支持 + 离线繁转简**：
  - 自动匹配音频同目录 `.vtt` / `.lrc`（含双后缀与语言后缀），支持离线 UTF-8 / UTF-16 / GBK / Shift-JIS 自动解码。
  - 内置离线 OpenCC 词典（`assets/dict/TSCharacters.txt` + `TSPhrases.txt`），默认自动将繁体中文字幕转为简体中文，并可在台词面板一键切换开关。
- **Nucleo 光谱极简视觉 & 原创 SVG 图标**：
  - 深邃曜石黑底 + 透光棱镜光谱（金/珊瑚/靛蓝/青），无封面目录自动生成确定性光谱几何视觉。
  - 原创极简矢量图标位于 `assets/icon/vesper_icon.svg` 与 `assets/icon/vesper_mark.svg`，并已生成 Android 自适应启动图标。
- **沉浸式台词同步与助眠控制**：点击任意台词精准跳句首、上一句/下一句、单句复读、时间轴微调（±0.1s / ±0.5s）、倍速、睡眠定时、后台播放与锁屏线控、自建收藏列表（支持拖拽排序）。

## 在 WSL 中测试与构建

```bash
export PATH="$HOME/flutter/bin:$PATH"
export ANDROID_HOME="$HOME/Android"
export ANDROID_SDK_ROOT="$HOME/Android"

flutter analyze
flutter test
flutter build apk --release
```
