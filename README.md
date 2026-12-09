# Bandwagon

macOS 本地客户端，用来看三件事：**搬瓦工套餐流量会不会超额、VPS 是否健康、哪个 3X-UI 客户端需要处理**。

- 总览：用量环、超额预测与时间轴、近 7 天流量、用量最高的客户端
- 菜单栏常驻：不开窗口也能看到已用百分比和超额预测
- 客户端管理（3X-UI v3）：订阅链接（通用 / Clash）与二维码、启用 / 停用、改配额与到期、重置流量；每次写操作都先确认
- 连不上搬瓦工时，自动判断是不是本地代理（fake-ip）的问题

纯 SwiftUI，无第三方依赖，无后台服务。

## 下载（免本地编译）

在 [GitHub Releases](https://github.com/kunkunxk985/Bandwagon/releases) 下载最新的 `Bandwagon-*-macOS.dmg`。打开 DMG 后把应用拖进「应用程序」。首次若被拦截，请右键 **打开**。安装包为 CI 临时签名，未经 Apple 公证。

已安装到 **「应用程序」** 的 Bandwagon 可在 **设置 → 软件更新** 中 **检查更新**，再点 **安装更新并重启** 完成应用内升级（公开 GitHub Releases，无需令牌）。若未安装在「应用程序」，可改用失败时的 **手动下载安装包**。

## 构建与运行

```bash
./scripts/package-app.sh    # 构建 + 签名，产物在 ~/Desktop/Bandwagon.app
open ~/Desktop/Bandwagon.app
```

需要完整 Xcode 的 macOS SDK（脚本通过 `xcode-select` 或环境变量 `DEVELOPER_DIR` 解析工具链，默认再尝试 `/Applications/Xcode.app`）。仅 Command Line Tools 的 SDK 往往过旧，打包出的系统控件样式可能不对。

```bash
./scripts/test.sh           # 离线回归测试
./scripts/make-icon.sh      # 改了 packaging/MakeIcon.swift 后重新生成图标
```

检查界面改动（不需要屏幕录制权限，应用自己把各页面渲染成 PNG 后退出）：

```bash
open -n --env BANDWAGON_SNAPSHOT_DIR=/tmp/bandwagon-shots ~/Desktop/Bandwagon.app
```

可再加 `--env BANDWAGON_SNAPSHOT_APPEARANCE=dark`（深色）或 `--env BANDWAGON_SNAPSHOT_WIDTH=1700`（宽窗口）。

## 数据放在哪

| 内容 | 位置 |
| --- | --- |
| 设置与凭据（VEID、API Key、面板地址与账号等） | `~/Library/Application Support/Bandwagon/settings.json`（目录 700、文件 600） |
| 钥匙串（可选副本） | 登录钥匙串，经独立的凭据辅助程序尽力同步 |
| 上次成功数据快照 | `~/Library/Application Support/Bandwagon/cache.json` |
| 凭据辅助程序 | `~/Library/Application Support/Bandwagon/BandwagonCredentialBridge` |

**升级应用**：用新 DMG 里的 Bandwagon 拖进「应用程序」覆盖旧版本即可；上述 `Application Support/Bandwagon/` 目录会保留。不要把手动的「移到废纸篓」用在 `Application Support` 文件夹本身。

## 目录结构

```
Bandwagon/
├── Package.swift       SwiftPM 清单：主应用 + 凭据辅助程序
├── Sources/
│   ├── Bandwagon/      主应用（Models / Services / Views）
│   └── BandwagonCredentialBridge/
├── Tests/              回归测试与本地夹具
├── scripts/            构建、打包、测试、图标、凭据辅助程序
├── packaging/          图标源码与生成的 iconset
├── ReleaseAssets/      冻结的凭据辅助程序发布件
└── Docs/               设计、决策、结构、排查
```

| 文档 | 内容 |
| --- | --- |
| [`Docs/DESIGN.md`](Docs/DESIGN.md) | 无障碍基线由哪几个测试锁定 |
| [`Docs/DECISIONS.md`](Docs/DECISIONS.md) | 已定取舍的指针清单（每条指到锁定的测试或脚本） |
| [`Docs/STRUCTURE.md`](Docs/STRUCTURE.md) | 结构指针：凭据辅助程序、3X-UI 接口、视觉语言各指到锁定的测试/脚本 |
| [`Docs/TROUBLESHOOTING.md`](Docs/TROUBLESHOOTING.md) | 连不上搬瓦工时怎么排查 |
