<img width="120" src="./Shared/Assets.xcassets/AppIcon.appiconset/sitbreak256w.png" />

# 起身

Mac 和 iPhone 共用的久坐提醒。默认坐 30 分钟后提醒起身，休息 3 分钟。



<img width="4056" height="3042" alt="macos-notification" src="https://github.com/user-attachments/assets/0b598016-e136-4a56-9c31-7edab9c7bf36" />
<img width="4056" height="3042" alt="macos-working" src="https://github.com/user-attachments/assets/4f3aef11-ed9f-4762-b4f9-9e30a2ea123e" />

<img width="400" alt="ios-notification" src="https://github.com/user-attachments/assets/6b5cd946-4599-4e8c-8430-13100958610a" />
<img width="400" alt="ios-resting" src="https://github.com/user-attachments/assets/a2704376-af5c-4674-925f-634299eb71d0" />


## 功能

- Mac 在有键盘输入或鼠标点按后开始计时。连续坐到设定时长后提醒。
- 键鼠停止满 3 分钟，视为已经离开座位，计时清零。回来后要再有键盘输入或鼠标点按，才会重新计时。
- 提醒方式可选全屏或系统通知。
- 可设置久坐时长和休息时长。
- 统计今天、昨天的休息次数和休息时长，并按天显示工作和休息的具体时段。
- 「今天先不用」之后可以点「恢复提醒」重新开始。
- Mac 关闭主窗口后，Dock 图标会收起，程序只留在状态栏继续计时。真正退出用状态栏菜单里的「退出起身」。
- 同一局域网下，Mac 和 iPhone 会附近直连同步；同一 Apple ID 且 iCloud 可用时，也会走 iCloud。

## 运行

1. 用 Xcode 打开 `SitBreak.xcodeproj`。
2. 运行 `SitBreakMac` 和 `SitBreakiOS`。
3. 第一次启动时允许通知和本地网络。

如果改了 `project.yml`，先执行：

```bash
xcodegen generate
```

## 使用

- Mac 上有键盘输入或鼠标点按后开始计时。单纯移动鼠标不会开始。
- 提醒出现后可选：这就去、稍后、今天先不用。
- 点「这就去」或「已活动」开始休息后，屏幕会全屏显示休息倒计时。
- iPhone 会显示同一份状态，也可以在手机上确认。
- 设置里可以改时长、提醒方式，并试用一次提醒。
- 首页只显示今天的工作/休息进度条。点统计后，可以查看今天和昨天的休息次数、休息时长，以及每天每一段工作和休息。

## 权限

- 通知：系统提醒需要允许通知。
- 本地网络：用于 Mac 和 iPhone 附近同步。
- iCloud：用于跨网络同步。模拟器或未登录 iCloud 时，仍可用附近直连。

## 目录

- `Mac/`：Mac 计时、状态栏、全屏提醒
- `iOS/`：iPhone 界面
- `Shared/`：计时状态、同步、设置和共用界面
- `project.yml`：XcodeGen 工程配置
