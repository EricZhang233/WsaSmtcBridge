# WsaSmtcBridge

WsaSmtcBridge 是一款 Windows 后台程序。它将本机 WSA-Next 中 Android 应用的 Media Session 转为 Windows 系统媒体传输控件（SMTC）会话并发布，并将该会话上的媒体控制操作送回 Android。

## 功能

- 在 Windows 媒体面板中显示 Android 应用提供的播放状态、封面和时间轴。
- 支持播放、暂停、切歌和跳转进度等控制。可用操作由 Android 应用公开的 MediaSession 接口决定。
- 自动发现 WSA 的本机调试端口，使用单个后台进程直接连接 WSA。EXE 内含 Android 助手，无需另装 ADB 客户端。
- 桥接卡片发布后，隐藏 Windows 媒体面板中的 WSA 原生卡片。

## 运行要求

- Windows 11（x64）和 WSA-Next。
- 启用 WSA 的开发人员模式，让桥接程序可以通过本机 ADB 接口连接。若当前 WSA 配置首次要求授权，请在 Android 中确认。
- 使用当前 Windows 用户即可运行，无需管理员权限。

## 安装

新安装默认部署到 `%LocalAppData%\Programs\EricSoft\WsaSmtcBridge`。升级沿用已登记的安装目录。卸载会强制结束安装目录中仍在运行的进程以及阻止文件删除的占用进程，可保留或删除 `HKCU\Software\EricSoft\WsaSmtcBridge` 下的设置。

## 构建

### 单独生成便携 EXE

下载仓库源码 ZIP 并解压，在项目目录运行：

    .\build-dotnet-framework-csharp.ps1

脚本使用 Windows 自带的 .NET Framework C# 编译器及系统 WinRT 元数据。首次构建会从 NuGet 下载 Playhead 1.0.4。生成文件为项目目录中的 WsaSmtcBridge.exe。

### 发布构建

安装 .NET Framework 4.8 targeting pack、PowerShell 7、Visual Studio 的 C++ x64 构建工具和 Windows SDK。在 Visual Studio 打开 WsaSmtcBridge.csproj 后选择 Release 和 x64，或运行以下命令。

    dotnet build .\WsaSmtcBridge.csproj -c Release -p:Platform=x64

`Version.cs` 是应用和安装器的版本来源。Release 构建生成 `output/WsaSmtcBridge_Setup_<版本>.exe`，随后清理中间目录。Debug 构建用于调试，输出 EXE 到 `bin/Debug`。运行 `dotnet clean` 可清理构建目录。

发布时将安装包随源码提交到默认分支，并从该提交创建 `v<版本>` 的 GitHub Release。工作流将上传安装包、从 `.releasenote.md` 填写正文，并从默认分支清理已发布的安装包。

### 重建 Android 助手

WsaAndroidMedia.java 是 WsaAndroidMedia.dex 的源码。使用 Java 编译器，以 Android 35 SDK 的 android.jar 为依赖运行 javac --release 8。将所有生成的类交给 D8，指定 --min-api 31 和 --lib android.jar，通过 --output 指向一个已创建的空目录。将生成的 classes.dex 更名为 WsaAndroidMedia.dex 并放在项目根目录，再重新构建 Windows EXE。

## 启动与参数

双击 WsaSmtcBridge.exe 即可运行。程序没有主窗口，日志位于 %TEMP%\eric\WsaSmtcBridge\WsaSmtcBridge.log。桥接专用 ADB 私钥由 Windows DPAPI 为当前用户加密，保存在同一目录。

| 参数 | 作用 |
| --- | --- |
| `--runargs-no-control` | 仅显示媒体信息，关闭控制回传。 |
| `--runargs-no-timeline` | 关闭进度时间轴。 |
| `--runargs-keep-native-wsa-session` | 保留原生 WSA 媒体卡片。 |
| `--runargs-device=PORT` | 指定本机 ADB 端口，也可写为 `--runargs-device=127.0.0.1:PORT`。默认自动发现。 |
| `--runargs-disconnect-sec=N` | 仅本次运行使用指定的最大重试退避间隔。 |
| `--runargs-resume-session` | 启动后立即尝试接入现有会话，可用于替换正在运行的桥接版本。 |
| `--runargs-verbose` | 在日志之外将诊断信息写入标准错误。 |
| `--runargs-no-dialogs` | 关闭错误对话框。 |
| `--runargs-stop` | 通知后台实例退出并清理媒体卡片。 |

### 设置

| 参数 | 作用 |
| --- | --- |
| `--setting-startup=enable` | 为当前用户注册登录自启。 |
| `--setting-startup=disable` | 为当前用户取消登录自启。 |
| `--setting-disconnect-sec=N` | 设置重连的最大退避间隔，可设为 1–3600 秒，默认 30 秒。 |

以 `--setting` 开头的命令仅用于设置。每次执行一项，完成后退出，正在运行的后台实例会继续使用其启动时的设置。重试间隔保存在 `HKCU\Software\EricSoft\WsaSmtcBridge` 的 `DisconnectSeconds` 值中，下次启动时读取。`--runargs-` 参数只覆盖本次运行。

省略等号或留空等号后的值可查询当前设置。自启输出 `enable` 或 `disable`，重试间隔输出秒数。在 PowerShell 中可用以下命令查询。

~~~powershell
.\WsaSmtcBridge.exe --setting-startup | Out-Default
.\WsaSmtcBridge.exe --setting-disconnect-sec= | Out-Default
~~~

## 开机自启设置

首次使用 Setup 安装时，「登录 Windows 时启动」默认勾选，可以在安装界面关闭。静默安装可传入 `--no-startup`。升级沿用当前系统中的自启状态，也可以通过 `--startup` 或 `--no-startup` 显式设置。

在 PowerShell 中运行以下命令启用登录自启。

    .\WsaSmtcBridge.exe --setting-startup=enable

运行以下命令取消登录自启。

    .\WsaSmtcBridge.exe --setting-startup=disable

Setup 和主程序共用当前用户的 `HKCU\Software\Microsoft\Windows\CurrentVersion\Run` 下的 `WsaSmtcBridge.eric.app` 值。正常启动时，如果已注册的命令指向旧位置，程序会更新 EXE 路径并保留原有参数。卸载会检查并清除属于当前安装的自启值。

## 工作方式

- **唤醒**。优先监听 WSA 原生 SMTC 卡片及其播放事件。如果 WSA 已运行但漏报卡片，桥接会短暂探测 Android 媒体会话。探测间隔从 2 秒逐步延长到 12 秒。WSA 关闭时只检查进程状态。
- **桥接**。检测到会话后，Android 助手通过一条持续连接发送 MediaSession 变更。所有播放操作通过同一连接回传。
- **休眠**。Android 连续 2.5 秒没有可桥接的会话时，关闭持续连接。空闲探测如果没有发现媒体会话，会立即断开。

## 限制

- 曲目信息、时间轴和控制能力取决于 Android 应用公开的 MediaSession 数据。部分应用会忽略某些控制请求。
- 仅支持回环地址上的 WSA ADB 连接。桥接库提供媒体所需的 ADB 功能。
- 如果原生 SMTC 卡片漏报，Windows 媒体面板需要等到下一次探测才会显示 Android 会话。

## 项目文件

| 文件 | 用途 |
| --- | --- |
| WsaSmtcBridge.cs | Windows 桥接进程、SMTC 发布及 ADB 客户端。 |
| WsaAndroidMedia.java | Android MediaSession 助手源码。 |
| WsaAndroidMedia.dex | 构建时嵌入 EXE 的 Android 助手字节码。 |
| WsaSmtcBridge.csproj | x64 构建项目。 |
| Version.cs | 应用、安装器和发布包的版本来源。 |
| build-dotnet-framework-csharp.ps1 | 打包嵌入资源并生成单文件 EXE。 |
| wsa.ico、app.manifest | 应用图标及 Windows 清单。 |

## 许可证

项目源码采用 [GNU GPL v3.0](LICENSE)。

WSA 图标来自 Windows Subsystem for Android。ADB 客户端遵循 [AOSP ADB 协议](https://android.googlesource.com/platform/packages/modules/adb/+/refs/heads/android14-release/protocol.txt)。

### 第三方声明

Playhead 按 [MIT 许可证](LICENSE.Playhead)分发。安装器基于 EricSoftInstaller 的 `6906339bd84ccd9f2d2704a540c08b0cecf3847c` 提交，其源码和许可证位于 `installer/`。[上游项目](https://github.com/EricZhang233/EricToolBox/tree/main/EricSoftInstaller)
