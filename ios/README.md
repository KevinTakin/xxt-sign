# 海棠校园签到通 · iOS

基于现有 Android 版本（0.7.8）功能与签到规则实现的 iOS App。

- 显示名称：海棠校园签到通
- 技术栈：SwiftUI + URLSession + WKWebView + AVFoundation + CoreLocation + MapKit
- 最低系统：iOS 15.0
- Bundle ID：`com.kevin.haithang.signin`（可在 `project.yml` 修改）
- 服务器：固定 `http://211.159.178.15/xxt-sign`
- 签名：GitHub Actions 产出未签名 IPA，使用全能签自行签名

## 功能清单

| 模块 | iOS 实现 | 优先级 |
| --- | --- | --- |
| App 账号登录 / 注册 | URLSession 调用 `/api/app/login`、`/api/app/register`，token 存 Keychain | P0 |
| 学习通账号绑定 | WKWebView 打开学习通官方登录页，提取 Cookie | P0 |
| 账号资料 | 解析账号管理页姓名 + 掩码手机号 | P0 |
| 多账号切换 / 删除 | 本机账号列表 + 服务端同步 | P0 |
| 退出重登恢复 | `/api/app/accounts` 上传/拉取 + Keychain 本地保留 | P0 |
| 四 Tab | 首页 / 签到 / 记录 / 我的 | P0 |
| 活动聚合 | 多账号课程与 activelist 聚合，按 activeId 合并 | P0 |
| 待签展示 | 卡片显示发布时间、剩余时间、待签账号、已完成账号 | P0 |
| 普通签到 | `/pptSign/stuSignajax`，逐待签账号提交 | P0 |
| 二维码签到 | AVFoundation 扫码，解析 id/enc，只签被扫活动 | P0 |
| 二维码 + 位置 | `location` / `locationResult` JSON，活动 `ifopenAddress=1` 时启用 | P0 |
| 手势签到 | Canvas 画板，9 点位拼接 signCode，先 checkSignCode 再提交 | P0 |
| 手势 + 位置 | 手势提交流程附加位置参数 | P0 |
| 位置签到 | CoreLocation + 预设位置，`ifTiJiao=1`，地址非空 | P0 |
| 预设位置选点 | MapKit 选点 + 逆地理地址 | P1 |
| 记录 | 本机 + 云端合并，按天分组，逐账号显示成功/失败 | P0 |
| 批量上传记录 | `/api/app/records/batch`，服务端去重 | P0 |
| 手动刷新 | 仅刷新按钮 / 下拉 / 扫码 / 签到后查询，不轮询 | P0 |
| 限制访问 | 识别 `API_ACCESS_BLOCKED`，显示解除时间并暂停请求 | P1 |
| 刷新时自动签到 | 开关，仅手动刷新时提交普通签到 | P2 |
| UI | 深色 Linear 风格、极光背景、流光卡片、按压反馈 | P0 |
| 构建 | GitHub Actions macOS 未签名 IPA | P0 |

## 签到规则（与 Android 对齐）

1. 活动来源：`activelist`，字段 `id / otherId / status / startTime / endTime / nameFour`。
2. 组合签到判断：`getPPTActiveInfo` 的 `ifopenAddress == 1`。
   - `otherId=2` + `ifopenAddress=1` → 二维码 + 位置
   - `otherId=3` + `ifopenAddress=1` → 手势 + 位置
3. 普通/二维码/位置签到的位置参数：
   - `location` 与 `locationResult` 为 JSON 字符串，不是裸经纬度
   - 纯位置签到带 `address` 与 `ifTiJiao=1`
   - 二维码 + 位置时 `latitude/longitude` 固定 `-1`，真实位置放在 JSON
4. 手势：
   - 点位按行优先 1–9，按顺序直接拼接，例如 `258963`
   - 先 `checkSignCode`，`result == 1` 后才提交
   - 勿反复试错，失败次数过多会锁定
5. 多账号：
   - 一次操作只提交卡片上显示「待签」的账号
   - 已完成、被限制、当前账号不可见的活动都不提交
   - 每个账号使用独立 `deviceCode`
6. 限制访问：
   - 解析 `API_ACCESS_BLOCKED` 与「解除时间」
   - 限制期内不再请求该账号，解除后自动恢复

## 目录规划

```
ios/
  README.md
  design/preview.html
  project.yml                 # XcodeGen 工程描述
  ChaXingSign/
    App/                      # App 入口、路由
    Core/                     # 网络、存储、Keychain、Cookie
    Models/                   # 账号、活动、记录
    Features/
      Auth/                   # App 账号登录
      Login/                  # 学习通 WebView 登录
      Home/                   # 首页
      Sign/                   # 签到列表、扫码、手势、位置
      Records/                # 记录
      Profile/                # 我的
    Resources/                # Assets、Info.plist
  .github/workflows/ios.yml   # GitHub Actions 构建
```

## 构建与签名

Windows 无法直接编译 iOS。计划使用 GitHub Actions：

1. 推送代码或手动触发 workflow
2. macOS Runner 安装 XcodeGen，生成工程
3. `xcodebuild` 以 `CODE_SIGNING_ALLOWED=NO` 编译并打包 `Payload/`
4. 产出 `海棠校园签到通-unsigned.ipa` Artifact
5. 下载后用全能签导入并签名安装

## 安全约定

- 不提交 `data/`、`adminPassword`、Cookie、token、签名证书、描述文件
- App 内 App token 与学习通 Cookie 存 Keychain，不写明文日志
- 后台账号密码与服务器密钥只存在于服务器，不进入仓库
- GitHub PAT 仅用于本次初始化，使用后建议立即轮换

## 待确认

1. UI 设计是否按 `design/preview.html` 定稿
2. Bundle ID 是否使用 `com.kevin.haithang.signin`
3. 最低 iOS 版本是否接受 15.0
4. 是否需要保留「刷新时自动签到」开关
