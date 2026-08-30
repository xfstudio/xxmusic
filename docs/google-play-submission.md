# Google Play 提交资料草案

本文件用于准备 Google Play Console 上架资料，不包含证书、私钥、账号密码、浏览器登录信息或付款信息。

## 当前状态

- Google Play Console 当前卡在 Android 开发者验证页面，提示需要验证是否有权访问 Android 移动设备。
- 本机已生成 Google Play 上传用 AAB，并通过 bundletool 校验。
- Google Play 新应用通常应上传 Android App Bundle；APK 保留用于本地测试或控制台允许的特殊场景。
- 若控制台要求完成开发者账号创建、身份验证、付款、法律协议或组织资料确认，需要账号所有者在浏览器中手动完成。

## 当前阻塞

Google Play Console 要求账号所有者在 Android 移动设备上打开 Google Play 管理中心应用，使用当前登录的 Google 账号登录并选择当前开发者账号，然后按控制台页面提示扫码或打开验证链接。完成该验证前，无法继续创建应用、上传 AAB/APK 或提交审核。

## 本地上传材料

- Android App Bundle：`dist/google-play/xiaoxiao-music.aab`
- Android APK：`dist/android/xiaoxiao-music.apk`
- AAB 拆包校验产物：`dist/google-play/xiaoxiao-music.apks`
- 应用图标 512x512：`dist/google-play/graphics/icon-512.png`
- 置顶大图 1024x500：`dist/google-play/graphics/feature-graphic.png`
- 手机截图：
  - `dist/google-play/screenshots/phone/01-full.png`
  - `dist/google-play/screenshots/phone/02-queue.png`
  - `dist/google-play/screenshots/phone/03-minimal.png`

## 应用信息

- 应用名称：笑笑音乐
- 默认语言：中文（简体）
- 包名：`com.xiaoxiao.music`
- 版本号：`1.3.5`
- 构建号：`10`
- 最低 Android 版本：Android 6.0 / API 23
- 目标 Android 版本：Android 16 / API 36
- 定价：免费
- 主分类：音乐与音频
- 应用类型：应用
- 是否含广告：否
- App 访问权限：无需登录，无受限账号功能

## 商店资料

短描述：

```text
批量搜索、播放下载、歌单管理和歌词缓存的轻量音乐整理工具。
```

完整描述：

```text
笑笑音乐是一款轻量的音乐搜索、播放、下载和歌单管理工具，适合个人学习、研究和自用整理。

你可以一次输入多个关键词批量搜索，并为每个关键词选择返回 1、5、10 或 20 个结果。搜索阶段会自动检查可播放文件大小，小于 200K 的结果不会展示，减少无效歌曲。

搜索结果支持直接播放、下载、批量勾选下载或加入歌单。已下载歌曲会在搜索结果、歌单和播放队列中标记，方便继续整理。

应用支持多个歌单，每个歌单都可以改名、删除、清空、播放全部或加入播放队列。歌单可导入、导出或生成二维码分享，分享内容只保留跨设备恢复所需的歌曲信息、远程播放/下载地址和歌词来源地址，不包含本机下载文件或本机文件路径。

播放器支持顺序播放、队列循环、随机播放和单曲循环，也可以切换极简模式，只保留播放器与图标化操作。搜索结果、歌单、播放器和队列会展示歌曲封面。

笑笑音乐还支持歌词匹配和本地歌词缓存。匹配成功后会显示状态，也可以手动重新匹配。逐字歌词可按需开启或关闭。

请注意：搜索、播放、下载和歌词数据来自第三方网络服务。使用应用时，请遵守所在地法律法规、第三方服务条款和音乐版权要求。
```

关键词参考：

```text
音乐,播放器,歌单,歌词,批量搜索,下载,封面,播放队列
```

## 隐私与声明

- 隐私政策 URL：`https://github.com/xfstudio/xxmusic/blob/main/PRIVACY.md`
- 支持 URL：`https://github.com/xfstudio/xxmusic/issues`
- 审核联系邮箱：使用用户提供的审核联系邮箱填写，不写入仓库。
- 审核联系电话：需要使用有效电话号码在控制台中填写，不写入仓库。
- 隐私数据用途：用户要求按“无”填写；最终提交前仍需按 Google Play 表单定义确认。
- 网络请求说明：应用会在用户主动搜索、播放、下载、显示封面和匹配歌词时访问第三方服务，请求可能包含搜索关键词、歌曲信息和基础网络请求信息。若 Play Console 将这类请求定义为数据收集或共享，应按实际行为披露。
- 内容权利声明：用户要求按“无”填写；最终提交前仍需确认是否拥有第三方音乐搜索、播放、下载和歌词内容的合法授权。
- 数据加密传输：应用限制原生请求为 HTTPS，Android 清单中 `usesCleartextTraffic=false`。

## 内容分级

- 用户指定年龄分级：不限。
- Google Play 内容分级需要在控制台问卷中生成；如果问卷涉及“用户可访问第三方网络内容”“音乐下载”“版权内容”等问题，应按应用实际行为回答。

## 构建验证

- APK 校验：`dist/android/xiaoxiao-music.apk` 已确认包名、应用名、版本号和 targetSdkVersion 36。
- AAB 校验：`dist/google-play/xiaoxiao-music.aab` 已通过 `bundletool validate`。
- AAB 反向生成：`dist/google-play/xiaoxiao-music.apks` 已成功生成通用 APK，用于验证 AAB 可被拆包。

## 官方参考

- Android App Bundle：https://developer.android.com/guide/app-bundle
- Google Play 目标 API 级别要求：https://support.google.com/googleplay/android-developer/answer/11926878
- Play Console 创建应用：https://support.google.com/googleplay/android-developer/answer/9859152
