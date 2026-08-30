# 笑笑音乐 v1.3.4

这是笑笑音乐的开源发布版本，新增 iOS 打包，并补齐 GitHub 项目文档和 release 自动化。

## 新增

- iOS WKWebView 应用外壳，复用 Android 和 macOS 的共享播放器界面。
- iOS 未签名 IPA 打包脚本：`./ios/build_ios.sh`。
- GitHub 风格 README、MIT License、CHANGELOG 和 release notes。
- GitHub Actions release 工作流，可在推送 `v*` tag 时自动构建三端产物。

## 已包含功能

- 批量音乐搜索，每个关键词可选择 1、5、10、20 个结果。
- 搜索阶段过滤小于 200K 的无效音频文件。
- 搜索结果播放、下载、批量选择、加入歌单和加入队列。
- 多歌单管理、歌单改名、播放全部、加入队列、二维码分享。
- 播放队列查看、上一首、下一首、循环播放。
- 封面展示、已下载标记、歌词匹配、本地歌词缓存和逐字歌词。
- macOS 极简模式窗口缩放，Android/iOS 保持同一播放器界面。

## 下载

- `xiaoxiao-music.apk`：Android APK
- `笑笑音乐.app.zip`：macOS App
- `xiaoxiao-music-ios-unsigned.ipa`：iOS 未签名 IPA
- `笑笑音乐-ios.app.zip`：iOS App bundle 压缩包

## 注意

iOS 产物未签名，不能直接安装到真机。真机测试、TestFlight 或 App Store 分发需要使用 Apple Developer Team 和有效 Provisioning Profile 重新签名。

本项目仅用于个人学习、研究和自用整理。搜索、播放、下载和歌词数据来自第三方网络服务，请遵守所在地法律法规、第三方服务条款和音乐版权要求。
