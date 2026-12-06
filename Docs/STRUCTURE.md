# 项目结构

职责见各文件头注释与 `Tests/` 的回归断言；新增文件时无需更新本文档。顶层布局见 README。

## 凭据辅助程序

主应用每次重新打包签名都会变，钥匙串 ACL 随之失效。辅助程序装在 `.app` 之外、发布后永不重建，ACL 绑定的是它的 cdhash，因此重新打包不再影响凭据读取。真正安装的是 `ReleaseAssets/BandwagonCredentialBridge-v1` 这份冻结件（`Tests/SecurityRegression.swift` 锁定摘要三处一致）；要出新版本用 `scripts/build-credential-bridge.sh`，它绝不触碰已安装的辅助程序。

## 3X-UI 写操作

接口见 `Sources/Bandwagon/Services/XUIClient.swift`，请求体由 `Tests/HTTPRegression.swift` 逐字节校验。v2 的 `/panel/api/inbounds/updateClient`、`resetClientTraffic` 和 `/panel/setting/*` 在 v3 已不存在。

## 已知的结构问题

1. **辅助程序的发布件不是逐字节可复现的**。`scripts/build-credential-bridge.sh` 能从源码产出并签名新版本，但原始 v1 的确切构建命令已不可考（同一份源码、同一个 SDK，重建出来的机器码仍与 v1 不同），加上签名本身每次不同，所以产物摘要必然变化。采用新版本要同步三处摘要，并重新输入一次凭据。
2. **状态未知时仍显示"运行中"**。`getLiveServiceInfo` 失败时回退到硬编码的 `"running"`，沿用部署版一直以来的行为。更诚实的做法是显示"未知"，但那会改变现有观感，未擅自改动。

## 视觉语言

新增 UI 从 `Theme` 取色与尺寸；硬编码颜色（`Color(` 字面量、0x 色值）由 `scripts/lint-no-hardcoded-colors.sh` 拦截，`Color.white` 仅允许在详情页二维码处。新增小字用 `Theme.secondaryText` / `tertiaryText`，不用系统 `.secondary` / `.tertiary`。
