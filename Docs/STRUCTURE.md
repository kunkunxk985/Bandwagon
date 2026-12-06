# 项目结构

职责见各文件头注释与 `Tests/` 的回归断言；顶层布局见 README。

## 凭据辅助程序

真正安装的是 `ReleaseAssets/BandwagonCredentialBridge-v1` 这份冻结件（`Tests/SecurityRegression.swift` 锁定摘要三处一致）；要出新版本用 `scripts/build-credential-bridge.sh`，它绝不触碰已安装的辅助程序。

## 3X-UI 写操作

接口见 `Sources/Bandwagon/Services/XUIClient.swift`，请求体由 `Tests/HTTPRegression.swift` 逐字节校验。

## 视觉语言

硬编码颜色（`Color(` 字面量、0x 色值）由 `scripts/lint-no-hardcoded-colors.sh` 拦截，`Color.white` 仅允许在详情页二维码处。
