# 笑笑音乐

笑笑音乐是一个轻量的跨平台音乐搜索、播放、下载和歌单管理工具。项目使用一套共享 HTML/JavaScript 界面，分别通过 Android WebView、macOS WKWebView 和 iOS WKWebView 打包。

> 本项目仅用于个人学习、研究和自用整理。搜索、播放、下载和歌词数据来自第三方网络服务，请遵守所在地法律法规、第三方服务条款和音乐版权要求。

隐私说明见 [PRIVACY.md](./PRIVACY.md)。

## 功能

- 批量搜索：支持每行一个关键词，并可选择每个关键词返回 1、5、10、20 个结果。
- 搜索过滤：搜索阶段检查可播放文件大小，小于 200K 的结果不会展示。
- 播放与下载：搜索结果可直接播放、下载、勾选批量下载或加入歌单。
- 下载标记：已下载歌曲会在搜索结果、歌单和播放队列中显示状态。
- 多歌单：支持新建、切换、改名、删除、清空、播放全部、加入队列。
- 播放队列：支持查看当前队列、上一首、下一首、队列循环和选中歌曲循环播放。
- 歌单分享：当前歌单可生成二维码，导入/导出使用精简共享格式。
- 跨设备导入：歌单共享内容保存必要歌曲信息、远程播放/下载地址和歌词来源地址，不包含本机文件路径。
- 封面展示：搜索结果、歌单、播放器和队列都显示歌曲封面。
- 歌词匹配：聚合 Kuwo 与 LRCLIB 候选歌词，按歌曲信息和时长匹配。
- 逐字歌词：播放器支持逐字歌词开关，匹配后的歌词会本地保存并显示状态。
- 极简模式：完整界面可切换为仅播放器模式，macOS 下会同步缩小窗口。

## 平台

| 平台 | 入口 | 产物 |
| --- | --- | --- |
| Android | `android/` | `dist/android/xiaoxiao-music.apk` / `dist/google-play/xiaoxiao-music.aab` |
| macOS | `macos/` | `dist/macos/笑笑音乐.app.zip` |
| iOS | `ios/` | `dist/ios/xiaoxiao-music-ios-unsigned.ipa` |

## 目录结构

```text
.
├── shared/                 # 三端共用界面与业务逻辑
│   └── index.html
├── android/                # Android WebView 外壳与构建脚本
├── macos/                  # macOS WKWebView 外壳、图标生成器与构建脚本
├── ios/                    # iOS WKWebView 外壳、Xcode 工程与构建脚本
├── .github/workflows/      # GitHub Release 自动构建工作流
├── CHANGELOG.md
├── RELEASE.md
└── LICENSE
```

## 构建环境

- macOS
- Xcode 26 或兼容版本
- Android SDK Build Tools 35 或兼容版本
- JDK 8+

Android 构建脚本会使用 `ANDROID_HOME` 或 `ANDROID_SDK_ROOT`，未设置时默认读取 `/Users/mac/Library/Android/sdk`。

## 本地构建

```bash
./android/build_android.sh
./macos/build_macos.sh
./ios/build_ios.sh
```

macOS 构建后如需 zip：

```bash
ditto -c -k --sequesterRsrc --keepParent dist/macos/笑笑音乐.app dist/macos/笑笑音乐.app.zip
```

iOS 当前脚本产出的是未签名 IPA：

```text
dist/ios/xiaoxiao-music-ios-unsigned.ipa
```

未签名 IPA 不能直接安装到真机。用于真机测试、TestFlight 或 App Store 分发时，需要在 Xcode 中配置 Apple Developer Team、Bundle ID、Provisioning Profile 后重新签名。

## App Store 打包

App Store 签名材料只应保存在本机，不要提交到 GitHub。脚本会优先使用 Xcode 标准归档导出；如果本机缺少完整 iOS 平台组件，会退回到直编 iOS App 后手工嵌入描述文件并签名。

```bash
XXMUSIC_IOS_TEAM_ID=YOUR_TEAM_ID \
XXMUSIC_IOS_PROFILE='Your iOS App Store Profile Name' \
XXMUSIC_IOS_PROFILE_PATH=/path/to/ios.mobileprovision \
XXMUSIC_MAC_PROFILE_PATH=/path/to/macos.provisionprofile \
XXMUSIC_KEYCHAIN_PATH=/path/to/signing.keychain-db \
./scripts/build_app_store_packages.sh
```

输出文件：

```text
dist/app-store/xiaoxiao-music-ios-app-store.ipa
dist/app-store/xiaoxiao-music-macos-app-store.pkg
```

这些产物用于上传 App Store Connect，不作为 GitHub Release 附件发布。

## Google Play 打包

Google Play 上传材料只应保存在本机，不要提交到 GitHub。新应用优先使用 Android App Bundle。

```bash
XXMUSIC_ANDROID_STORE_PASS='Your Android keystore password' \
XXMUSIC_ANDROID_KEY_PASS='Your Android key password' \
./android/build_google_play_bundle.sh
```

输出文件：

```text
dist/google-play/xiaoxiao-music.aab
dist/google-play/xiaoxiao-music.apks
```

Google Play 提交资料草案见 [docs/google-play-submission.md](./docs/google-play-submission.md)。

## 数据与存储

- 歌单、设置、下载标记、歌词缓存使用浏览器本地存储。
- 歌单导入/导出使用 `XXM2` 精简文本格式，只保留跨设备恢复需要的信息；已下载音频和本机路径不会写入共享内容。
- Android 下载文件保存到系统下载目录的 `笑笑音乐/` 文件夹。
- macOS 下载文件保存到 `~/Downloads/笑笑音乐/`。
- iOS 下载文件保存到 App 沙盒 Documents 的 `笑笑音乐/`。

## GitHub Release

创建 tag 后可以触发 GitHub Actions 创建源码 release：

```bash
git tag v1.3.5
git push origin main --tags
```

公开 release 只包含源码包和 [RELEASE.md](./RELEASE.md) 文案。安装包、签名包、描述文件和 App Store 上传产物只在本机生成，不作为 GitHub Release 附件发布。

## 许可证

本项目使用 [MIT License](./LICENSE)。
