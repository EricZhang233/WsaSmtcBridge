# WsaSmtcBridge

WsaSmtcBridge 是一款 Windows 后台程序。它读取本机 WSA-Next 中 Android 应用的媒体会话，将曲名、艺人、专辑、封面和播放进度显示在 Windows 系统媒体传输控件（SMTC）中，并将媒体控制操作送回 Android。

## 功能

- 在 Windows 媒体面板中显示 Android 应用提供的播放状态、封面和时间轴。
- 支持播放、暂停、切歌和跳转进度等控制。可用操作由 Android 应用公开的 MediaSession 接口决定。
- 自动发现 WSA 的本机调试端口，使用单个后台进程直接连接 WSA。EXE 内含 Android 助手，无需另装 ADB 客户端。
- 桥接卡片发布后，隐藏 Windows 媒体面板中的 WSA 原生卡片。

## 运行要求

- Windows 11（x64）和 WSA-Next。
- 启用 WSA 的开发人员模式，让桥接程序可以通过本机 ADB 接口连接。若当前 WSA 配置首次要求授权，请在 Android 中确认。
- 使用当前 Windows 用户即可运行，无需管理员权限。

## 构建

### 使用 Windows 自带编译器

下载仓库源码 ZIP 并解压，在项目目录运行：

    .\build-dotnet-framework-csharp.ps1

脚本使用 Windows 自带的 .NET Framework C# 编译器及系统 WinRT 元数据。首次构建会从 NuGet 下载 Playhead 1.0.4。生成文件为项目目录中的 WsaSmtcBridge.exe。

### Visual Studio 或 .NET CLI

安装 .NET Framework 4.8 targeting pack，并确保 PowerShell 7 可从 PATH 调用。在 Visual Studio 打开 WsaSmtcBridge.csproj 后选择 Release 和 x64，或运行：

    dotnet build .\WsaSmtcBridge.csproj -c Release -p:Platform=x64

生成文件位于 bin\Release\WsaSmtcBridge.exe。

### 重建 Android 助手

WsaAndroidMedia.java 是 WsaAndroidMedia.dex 的源码。使用 Java 编译器，以 Android 35 SDK 的 android.jar 为依赖运行 javac --release 8。将所有生成的类交给 D8，指定 --min-api 31 和 --lib android.jar，通过 --output 指向一个已创建的空目录。将生成的 classes.dex 更名为 WsaAndroidMedia.dex 并放在项目根目录，再重新构建 Windows EXE。

## 启动与参数

双击 WsaSmtcBridge.exe 即可运行。程序没有主窗口，日志位于 %TEMP%\eric\WsaSmtcBridge\WsaSmtcBridge.log。桥接专用 ADB 私钥由 Windows DPAPI 为当前用户加密，保存在同一目录。

| 参数 | 作用 |
| --- | --- |
| --no-control | 仅显示媒体信息，关闭控制回传。 |
| --no-timeline | 关闭进度时间轴。 |
| --keep-native-wsa-session | 保留原生 WSA 媒体卡片。 |
| --device=PORT | 指定本机 ADB 端口，也可写为 --device=127.0.0.1:PORT。默认自动发现。 |
| --disconnect-sec=N | 设置连接重试的最大退避间隔，默认 30 秒。 |
| --resume-session | 启动后立即尝试接入现有会话，可用于替换正在运行的桥接版本。 |
| --verbose | 在日志之外将诊断信息写入标准错误。 |
| --no-dialogs | 关闭错误对话框。 |
| --stop | 通知后台实例退出并清理媒体卡片。 |

## 开机自启设置

按 Win + R，输入 shell:startup，打开当前用户的启动文件夹。将 WsaSmtcBridge.exe 的快捷方式放入该目录，下次登录时会自动运行。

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
| build-dotnet-framework-csharp.ps1 | 打包嵌入资源并生成单文件 EXE。 |
| wsa.ico、app.manifest | 应用图标及 Windows 清单。 |

## 许可证

项目源码采用 [GNU GPL v3.0](LICENSE)。

WSA 图标来自 Windows Subsystem for Android。ADB 客户端遵循 [AOSP ADB 协议](https://android.googlesource.com/platform/packages/modules/adb/+/refs/heads/android14-release/protocol.txt)。

### 第三方声明

Playhead 按以下 MIT 许可证分发。

~~~text
MIT License

Copyright (c) 2026 Taiizor

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
~~~
