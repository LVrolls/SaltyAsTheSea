# 咸得要死 · 失踪船长的星盘 v0.2

## 下载试玩

- **[下载 Windows 便携试玩包（约 95 MB）](https://github.com/LVrolls/SaltyAsTheSea/raw/refs/heads/downloads-v0.2/SaltySea-02-Win.zip)**
- **[下载 Godot 源项目（约 14 MB）](https://github.com/LVrolls/SaltyAsTheSea/raw/refs/heads/downloads-v0.2/SaltySea-02-Source.zip)**
- [浏览开发源码](https://github.com/LVrolls/SaltyAsTheSea/tree/demo-v0.2)

请在浏览器打开本页，点击上面的对应链接。ZIP 无需在 GitHub 中预览。也可以打开对应 ZIP 文件页，点击 **Download raw file**（下载图标）。

### Windows 试玩

1. 将整个 ZIP **全部解压**到新的文件夹，不要直接在压缩包内运行。
2. 双击 `Play.bat`。保留 `SaltyAsTheSea.exe` 与 `SaltyAsTheSea.pck` 在同一文件夹。
3. 游戏内选择“出港准备”。点击或拖拽卡牌出牌，空格结束回合，Esc 暂停，F11 全屏。

不需要另行安装 Godot。包内含经 SHA-512 校验的官方 Godot 4.6.3 程序，以及相应许可证。

### 开发源项目

解压后用 **Godot 4.6.3 标准版**导入 `project.godot`，按 F5 运行；不需要 .NET。

开发源码在 `demo-v0.2` 分支。这个下载分支只用于提供成品文件，不是开发工作目录。

## 验证范围

60 项逻辑测试通过；10 个固定种子的完整航次均能取回星盘并返港。游戏资源包已脱离源码目录，在 Linux Godot 中运行并验证画面、存档和导出。**Windows 官方程序尚未在 Windows 实机执行，需要实机确认。**

源码对应提交见 `SOURCE_COMMIT.txt`，下载文件校验值见 `SHA256SUMS.txt`。

文件沿用本仓库现有访问权限；私有仓库的下载需要登录有权限的 GitHub 账号。
