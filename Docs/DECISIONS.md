# 决策与约定

以下条目由回归测试或脚本锁定，文字只留指针。

## 界面（测试锁定）

- 用量主环取色跟预测：`Tests/UICompositionRegression.swift`。
- 客户端进度条风险着色阈值：`Tests/UsagePolicyRegression.swift`。
- 总览中间两栏等高（图表随行高伸展）：`Tests/UICompositionRegression.swift`。
- 客户端列顺序：`Tests/ClientColumnRegression.swift`。
- 点表头排序（无排序菜单）：`Tests/UICompositionRegression.swift`。
- 超额预测时间轴结构：`Tests/UICompositionRegression.swift`。

## 流程与工程（测试 / 脚本锁定）

- 尺寸用像素扫描量：`scripts/measure-screenshot.py`。
- 工程自包含、无外部依赖：`Tests/BuildConfigRegression.swift`。
- 凭据只走辅助程序：`Tests/SecurityRegression.swift`。
- 3X-UI 写操作夹具与请求体校验：`Tests/http_fixture.py`、`Tests/HTTPRegression.swift`。
- macOS 26 SDK 产物标记（`-platform_version … 27.0`）：`Tests/BuildConfigRegression.swift`。
