# WsaSmtcBridge

WsaSmtcBridge 在后台将 WSA-Next 中 Android 应用的 Media Session 转换为 Windows SMTC 会话，并将播放、暂停、切歌和进度调整等操作回传给 Android 应用。播放信息和可用操作由 Android 应用提供。

## 安装与运行

1. 在 Windows 11 x64 上安装 WSA-Next，开启其开发人员模式。如 WSA 提示授权本机 ADB 连接，请确认授权。
2. 从 [GitHub Releases](https://github.com/EricZhang233/WsaSmtcBridge/releases) 下载并运行 `WsaSmtcBridge_Setup_<版本>.exe`。
3. 在开始菜单启动 WsaSmtcBridge，再在 Android 应用中播放媒体。桥接程序会自动连接 WSA，将曲目信息、封面和播放进度显示在 Windows 媒体面板中。

默认安装目录为 `%LocalAppData%\Programs\EricSoft\WsaSmtcBridge`。程序使用内置的 ADB 客户端和 Android 助手，在当前用户下运行。发布桥接会话后，程序会隐藏对应的 WSA 原生媒体卡片。可用 `--runargs-keep-native-wsa-session` 保留原生卡片。

升级沿用已登记的安装目录。可在 Windows 设置中卸载，并选择是否保留重连设置。卸载会清除产品的登录自启项，并强制结束安装目录内仍在运行的进程或经确认占用待删除文件的进程。

## 登录自启与重连设置

首次安装默认勾选「登录 Windows 时启动」。可在安装界面取消，静默安装时可用 `--startup` 或 `--no-startup` 指定。升级默认沿用系统中现有的自启状态。

在安装目录中通过 PowerShell 运行设置命令。每次执行一项，正在运行的桥接实例继续使用它启动时的设置。

| 参数 | 作用 |
| --- | --- |
| `--setting-startup=enable` | 为当前 Windows 用户启用登录自启。 |
| `--setting-startup=disable` | 取消当前用户的登录自启。 |
| `--setting-disconnect-sec=N` | 保存最大重连退避间隔，范围为 1–3600 秒，默认 30 秒。 |

省略等号或留空等号后的值可查询设置。自启返回 `enable` 或 `disable`，重连间隔返回秒数。

~~~powershell
.\WsaSmtcBridge.exe --setting-startup | Out-Default
.\WsaSmtcBridge.exe --setting-disconnect-sec= | Out-Default
~~~

登录自启以 `HKCU\Software\Microsoft\Windows\CurrentVersion\Run` 中的 `WsaSmtcBridge` 为准。程序正常启动时会修正该项中的 EXE 路径并保留参数。重连间隔保存在 `HKCU\Software\EricSoft\WsaSmtcBridge` 的 `DisconnectSeconds` 值中。

## 单次运行参数

以下参数只影响本次运行。可在安装目录运行 `WsaSmtcBridge.exe` 并附加所需参数。

| 参数 | 作用 |
| --- | --- |
| `--runargs-device=PORT` | 指定本机 ADB 端口，也可写成 `--runargs-device=127.0.0.1:PORT`。默认自动发现。 |
| `--runargs-disconnect-sec=N` | 临时覆盖最大重连退避间隔。 |
| `--runargs-no-control` | 关闭媒体控制回传。 |
| `--runargs-no-timeline` | 关闭进度时间轴。 |
| `--runargs-keep-native-wsa-session` | 保留 WSA 原生媒体卡片。 |
| `--runargs-resume-session` | 启动后立即尝试接入现有会话。 |
| `--runargs-stop` | 让后台实例退出并清理桥接会话。 |
| `--runargs-verbose` | 同时将诊断信息写入标准错误。 |
| `--runargs-no-dialogs` | 关闭错误对话框。 |

## 排查

- 播放后未出现媒体卡片时，确认 WSA 已运行、开发人员模式已开启，并检查 ADB 授权。WSA 偶尔会漏报原生卡片，桥接可能要等到下一次探测才显示会话。
- 媒体面板中的控制缺失或无效时，检查 Android 应用是否在其 Media Session 中公开了对应操作。
- 日志和经 DPAPI 加密的 ADB 密钥放在 `%TEMP%\EricSoft\WsaSmtcBridge`。清理缓存后，WSA 可能会要求重新授权 ADB。

## 源码与发布

Windows 桥接程序位于 `WsaSmtcBridge.cs`，Android 助手源码位于 `WsaAndroidMedia.java`，安装器配置位于 `installer/installer.yaml`。项目构建时会用 Java 编译器和 D8 生成并嵌入 DEX。构建环境需要 JDK 17 或更新版本，以及包含 Android 35 平台和 Build Tools 36.0.0 的 Android SDK。

应用和安装器版本由 `Version.cs` 统一定义。发布与之匹配的小写 `v<版本>` 标签后，GitHub Actions 构建 Android 助手和 Windows 桥接程序，再上传 x64 Setup。上传成功后，`.releasenote.md` 第一行写入 Release 标题，第二行起写入正文。

本地构建使用同一个入口。生成 Setup 还需要 PowerShell 7.3 或更新版本、Visual Studio C++ 构建工具和 Windows SDK。

```powershell
pwsh.exe -NoProfile -File .\installer\build.ps1 -DestinationDirectory .\dist
```

## 许可证

项目采用 [GNU GPL v3.0](LICENSE)。Playhead 采用 [MIT 许可证](LICENSE.Playhead)。安装器源码与许可证位于 [installer](installer)。上游版本为 [EricSoftInstaller v1.0.0](https://github.com/EricZhang233/EricSoftInstaller/tree/8ff650f8fcbe345c71547ad5b26c95340a313953)。

WSA 图标来自 Windows Subsystem for Android。桥接程序使用 [AOSP ADB 协议](https://android.googlesource.com/platform/packages/modules/adb/+/refs/heads/android14-release/protocol.txt)。
