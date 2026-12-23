# HealthTimer

面向 macOS 的健康计时工具。你可以从「功能」窗口打开翻页时钟，也可以为每个健身动作设置独立的训练节奏、组数和次数。

## 功能概览

### 功能中心

「功能」窗口首张卡片是计时器，后面依次列出所有已保存的动作。每张动作卡片都显示图标、名称、总组数和每组次数。首次使用时会提供深蹲、俯卧撑、哑铃弯举和普通计数。

- **添加动作**。点击最后一张「＋ 添加功能」，输入名称（如「硬拉」），从 12 个图标中选择一个。点击「下一步」，设置动作阶段、每组次数、总组数、准备和组间休息时间，再点「保存并打开」。
- **打开训练**。点击卡片直接进入该动作的训练窗口。不同动作可同时计时，进度互相独立。再次点击已打开的动作会回到原窗口。
- **管理动作**。右键点击卡片可编辑、复制或删除动作。复制时可以修改名称、图标和训练参数，保存后会创建独立的动作。确认删除后会关闭对应的训练窗口。
- **调整顺序**。将动作拖到另一张动作卡片上，或从右键菜单选择「前移」「后移」。应用会记住卡片顺序。窗口较小时可以滚动查看其余卡片。

### 计时器

- 以 `HH:mm:ss` 格式显示当前系统时间
- 翻页数字动画，复古电子钟视觉风格
- **双击**时钟界面即可设置背景色、数字颜色和字号
- 设置通过 `UserDefaults` 持久化

### 动作训练

1. 在「功能」窗口点击要训练的动作。
2. 需要调整时，点击**动作设置**或双击训练区，可以更换图标、修改名称、调整阶段顺序和时长，以及设置训练参数。点击**保存**后应用修改。
3. 点击**开始**。准备和组间休息共用圆环倒计时页面，圆环上方显示即将开始的组号。例如，共 4 组时，准备阶段显示「即将开始第1/4组」，第一组后的休息阶段显示「即将开始第2/4组」。
4. 准备结束后，居中的三位翻页数字显示当前次数（如 001、010）。底部进度条按阶段时长分段，高亮当前阶段的名称和时长。窗口较窄时，进度条下方只显示当前阶段及其序号。

例如，深蹲模板包含下蹲 3 秒、底部停留 1 秒和起身 2 秒。第 1 次从下蹲开始显示，6 秒后翻至第 2 次。每组最后一次完整结束后才会进入组间休息，最后一组结束后直接显示训练完成。

- 可增删阶段和调整顺序。每个动作至少包含一个阶段，每阶段 0.5–999 秒，步进 0.5 秒。单次和每组的动作时长自动计算。
- 每组 1–999 次，训练 1–99 组。默认每组 10 次，共 3 组。
- 准备和组间休息独立设置，均为 0–999 秒，默认分别为 3 秒和 30 秒。设为 0 可跳过。倒计时使用圆环显示。
- 暂停后可从当前阶段继续。从训练窗口打开设置会暂停训练。修改阶段或训练参数并保存后，本轮进度会重置。仅改名、换图标或调整外观会保留进度。
- 从「功能」窗口右键编辑时，新训练参数在下次开始时生效，正在计时的动作会按原计划完成。
- 各动作共用训练窗口的外观设置，与计时器分开保存。首次打开时继承旧版外观。
- 升级时，已有动作按原顺序变成卡片，保留原有阶段和训练参数，自动补齐图标。旧版动作库保留在原存储位置。
- 旧版已保存的间隔、次数、组数和休息时间自动迁移为单阶段的「普通计数」。迁移时沿用原来的休息时间作为准备时间，之后可以分别调整。

## 系统要求

- macOS 26.5 或更高版本
- Xcode 26.5 或更高版本（含 Swift 5）

## 构建与运行

### 使用 Xcode（推荐）

```bash
open HealthTimer.xcodeproj
```

在 Xcode 中选择 **HealthTimer** scheme，按 `⌘R` 运行。

### 命令行构建

```bash
# Debug 构建
xcodebuild -project HealthTimer.xcodeproj -scheme HealthTimer -configuration Debug build

# Release 构建
xcodebuild -project HealthTimer.xcodeproj -scheme HealthTimer -configuration Release build
```

构建产物位于 Xcode DerivedData 目录，例如：

```
~/Library/Developer/Xcode/DerivedData/HealthTimer-*/Build/Products/Debug/HealthTimer.app
```

可直接双击 `.app` 启动，或用 `open` 命令运行：

```bash
open ~/Library/Developer/Xcode/DerivedData/HealthTimer-*/Build/Products/Debug/HealthTimer.app
```

## 回归检查

```bash
bash Scripts/run-regression-tests.sh
```

检查动作库迁移、图标、复制、排序、删除、多动作独立计时、分阶段计时、半秒边界、暂停恢复、零秒准备与休息、各组尾次的完整显示时间、重置及外观设置隔离。
测试使用独立的临时偏好设置，不会更改应用中的个人设置。

## 项目结构

```
HealthTimer/
├── HealthTimer.xcodeproj/     # Xcode 工程
├── HealthTimer/
│   ├── HealthTimerApp.swift   # 应用入口，多 WindowGroup 定义
│   ├── LauncherView.swift     # 功能卡片、排序和管理
│   ├── ExerciseIconPicker.swift # 动作图标选择
│   ├── TimerContentView.swift # 计时器窗口
│   ├── FlipCountView.swift    # 单个动作的训练窗口
│   ├── ExerciseReadout.swift  # 翻页次数、阶段提示和分段进度
│   ├── FlipCountSettings.swift # 动作模板与旧版设置迁移
│   ├── FlipCountSettingsView.swift # 动作、训练参数和外观编辑
│   ├── FlipCountSession.swift # 计数 / 休息状态机
│   ├── FlipClockView.swift    # 翻页时钟
│   ├── FlipDigitView.swift    # 单 digit 翻页动画
│   └── Assets.xcassets/       # 应用图标等资源
└── .gitignore
```

## 技术栈

- **语言**：Swift 5
- **UI 框架**：SwiftUI
- **平台**：macOS（`SDKROOT = macosx`）
- **架构**：多窗口（`WindowGroup`）+ `@Observable` 状态管理
- **持久化**：`UserDefaults`（颜色、字号、训练参数）

## 许可证

暂未指定开源许可证。
