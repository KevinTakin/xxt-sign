# 海棠校园签到通（iOS）

基于现有 Android 版本功能与签到规则实现的 iOS App，使用 SwiftUI 编写。

- 显示名称：海棠校园签到通
- 技术栈：SwiftUI + URLSession + WKWebView + AVFoundation + CoreLocation + MapKit
- 最低系统：iOS 15.0
- Bundle ID：`com.kevin.haithang.signin`
- 签名方式：GitHub Actions 产出未签名 IPA，使用全能签自行签名

## 目录

```
ios/
  project.yml                 # XcodeGen 工程描述
  ChaXingSign/                # Swift 源码
  design/preview.html         # UI 设计预览
  README.md                   # 功能清单与实现说明
.github/workflows/ios.yml     # 自动构建未签名 IPA
```

## 功能

- App 账号登录 / 注册
- 多学习通账号绑定、切换、删除、服务端同步
- 退出重登恢复学习通账号
- 首页 / 签到 / 记录 / 我的 四 Tab
- 普通签到、二维码签到、位置签到
- 二维码 + 位置、手势 + 位置组合签到
- 手势画板、扫码、地图选点
- 本机 + 云端记录合并，批量上传
- 手动刷新，无后台轮询
- API 限制访问识别与暂停

## 构建

Windows 无法直接编译 iOS，使用 GitHub Actions：

1. 手动触发或推送 `ios/**`
2. macOS Runner 使用 XcodeGen 生成工程
3. `xcodebuild` 编译
4. 打包 `海棠校园签到通-unsigned.ipa` 并上传 Artifact
5. 下载后用全能签签名安装

## 安全

仓库不包含：

- 服务器管理密码
- 学习通 Cookie 或 App token
- 签名证书、描述文件、IPA
- 任何 PAT / SSH 私钥
