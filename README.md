# HealthTimer

一款 macOS 多窗口训练计时器。打开「训练中心」后，可以选择单个动作或一套计划。训练时主要看翻页次数和分段节奏，结束后确认完成量并保存。

## 训练中心

- **动作**　点击卡片打开训练窗口。再次点击同一动作会回到原窗口。不同动作、不同计划可以独立计时。
- **管理**　点击卡片上的「…」或右键点击，编辑、复制、置顶或删除动作。拖动卡片可在同一置顶分组内排序。删除前要先从引用该动作的计划中移除它。
- **计划**　新建计划后添加动作，调整顺序和动作间休息时长。每个动作在同一计划中最多出现一次。计划仅在首个动作前准备，随后自动切换动作。
- **记录**　只显示确认保存的训练。今日统计汇总当天保存的次数和用时。清空记录前会要求确认。
- **翻页时钟**　点击右上角时钟图标打开独立时钟。双击时钟或点齿轮可调整配色和字号。

首次使用提供深蹲、俯卧撑、哑铃弯举、平板支撑、自由计数、间歇训练和两套示例计划。已有动作库会沿用原来的内容和顺序，保留旧版数据。新版将动作、计划和置顶状态写入独立的 `count.library.v3`。遇到部分损坏的动作库时，程序会单独保留原始副本，并尝试恢复可用数据。

## 训练方式

- **按次数**　中心数字从 001 开始，每个完整动作结束后翻页。下方用圆点或进度条显示本组进度。阶段条按时长划分，高亮当前阶段并标注设定时长。小窗口只显示当前阶段及序号。
- **按时间、间歇**　中心显示本组或本轮剩余分秒。平板支撑可设置每组保持时间，间歇训练可设置训练与休息时间。
- **准备和休息**　圆环提示剩余秒数和接下来的动作。准备、组间休息、动作间休息均可设为 0 秒。最后一组结束后直接进入完成页。
- **完成量**　提前结束一组只计已做完的整次，按时间训练只计完整组或轮。训练用时包括实际消耗的准备和休息，扣除暂停与跳过的时间。结束后可以修正完成量，再点「保存记录」。

点击「添加动作」选择图标、名称和训练方式。按次数的动作支持增删、排序和预览阶段。每个阶段 0.5–999 秒，以 0.5 秒为单位。每组 1–999 次，训练 1–99 组，准备和休息 0–999 秒。

## 操作与设置

| 操作 | 效果 |
| --- | --- |
| 空格键 | 开始、暂停或继续 |
| 方向键 → | 跳过准备或休息 |
| 方向键 ↑ | 延长休息 15 秒 |
| 训练时点右侧跳过按钮 | 提前结束本组 |
| 双击训练区或点击右上角展开图标 | 切换专注模式，移动指针可显示控制栏 |
| 右键点击展开图标 | 切换标准、专注或迷你置顶窗口 |
| Esc | 恢复标准窗口 |

训练中心与训练窗口共用浅色、深色和跟随系统三种外观，首次使用默认浅色。可单独配置训练和时钟配色，关闭数字翻页，开启阶段轻闪、系统提示音或时钟常亮。训练计时期间自动防止空闲休眠。

从训练窗口打开设置会暂停。仅更改外观会保留进度，在训练窗口保存节奏修改前会提示重置。通过训练中心编辑动作和计划时，当前训练会继续使用开始时的参数，新参数下次开始时生效。

暂停、关闭窗口、切换训练状态及训练期间每隔约 15 秒会在本机保存进度。重新打开后可从训练中心继续，恢复的训练默认暂停。已结束但尚未确认的训练可以重新打开并确认。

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

回归脚本使用独立的临时偏好设置，覆盖旧版迁移、损坏数据恢复、计划切换、分段计时、半秒边界、暂停和跳过、独立窗口、进度恢复、记录去重与外观设置。

## 项目结构

- `HealthTimerApp.swift`、`LauncherView.swift` 管理窗口和训练中心。
- `FlipCountSettings.swift`、`TrainingModels.swift` 管理动作库、计划、偏好和本地记录。
- `FlipCountSession.swift` 负责训练计时、状态切换及进度恢复。
- `FlipCountView.swift`、`ExerciseReadout.swift`、`TrainingSummaryView.swift` 呈现训练过程和完成页。
- `FlipCountSettingsView.swift`、`PlanEditor.swift`、`StudioStyle.swift` 负责动作编辑、计划编排和共享外观设置。
- `TimerContentView.swift`、`FlipDigitView.swift` 等实现独立时钟和翻页显示。

## 许可证

暂未指定开源许可证。
