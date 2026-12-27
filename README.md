# Liquid Cam

面向 iOS 26+ 的原生 SwiftUI 相机，带 Liquid Glass 界面、前后双摄同拍和实时摄影风格调色盘。

![App Icon](LiquidCam/Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png)

## 功能

- **前后双摄同拍**：使用 `AVCaptureMultiCamSession` 同时采集后置与前置摄像头；前置小窗可拖动到四个角并自动吸附；拍摄后自动合成为一张照片，同时保留前后两颗摄像头的原片。
- **实时摄影风格调色盘**：二维色盘控制色温（清冷 ↔ 暖调）与影调（柔和 ↔ 浓郁），支持强度滑杆和 7 个预设：鲜明、自然、暖阳、清透、柔和、胶片、黑白。预览实时变化，成片通过 Core Image 渲染。
- **原生相机式界面**：照片 / 双摄同拍模式切换、闪光灯、前后摄像头切换、快门、最近照片预览、分享面板。
- **Liquid Glass**：顶部工具条、模式切换、快门底座、底部按钮、权限卡片与调色盘面板全部使用 iOS 26 的 `glassEffect` / `GlassEffectContainer`。
- **相册归档**：成片、后置原片、前置原片写入系统相册中的「Liquid Cam」相册。
- **设备能力检测**：不支持多摄的机型会锁定“双摄同拍”入口，但单摄照片、调色盘和全部界面仍可使用。

## 系统要求

- iOS 26.0 或更高版本
- iPhone（仅 iPhone，竖屏）
- 双摄同拍需要 `AVCaptureMultiCamSession.isMultiCamSupported == true`
- 真机才能使用摄像头；模拟器只用于编译检查

## GitHub Actions 构建

每次推送到 `main`（跳过仅文档和设计稿改动）都会生成一个新的未签名 IPA Release，标签格式为 `build-<7位提交SHA>`，并自动设为 Latest。

最新成品：[Releases · Latest](https://github.com/Txaniag/LiquidCam/releases/latest)

在 Releases 页面按发布时间选择需要的版本；文件名包含短 SHA，便于对应源码提交。每个 Release 附带 `SHA-256` 校验文件和归档 Info.plist。

仓库包含两套工作流：

| 工作流 | 用途 | 产物 |
| --- | --- | --- |
| `Build Liquid Cam IPA` | 每次推送 `main` 自动构建，无需任何密钥 | `LiquidCam-unsigned-<短SHA>.ipa` + SHA-256 + 独立 GitHub Release |
| `Build Signed IPA (optional)` | 手动触发，使用自己的 Apple 证书和描述文件签名 | `LiquidCam-development.ipa` / `ad-hoc` / `app-store-connect` |
| `Simulator Smoke Test` | 手动触发，在 iOS 26 模拟器启动 App 并截图 | `simulator-smoke.png`、`simulator-palette.png` |

主工作流运行在 `macos-26`，使用 Xcode 26.6 与 iOS 26.5 SDK，最低部署版本为 iOS 26.0。

模拟器没有摄像头，所以只验证编译、启动和 Liquid Glass 界面渲染；双摄会话、闪光灯和调色成片必须在真机上验证。

未签名 IPA 不能直接安装到普通 iPhone，需要用 Sideloadly、AltStore、ESign、爱思助手等工具，使用你自己的 Apple ID 或开发者证书重签。

### 配置自动签名（可选）

在仓库 `Settings → Secrets and variables → Actions` 添加：

| Secret | 内容 |
| --- | --- |
| `APPLE_TEAM_ID` | Apple Developer Team ID |
| `BUILD_CERTIFICATE_BASE64` | `.p12` 证书的 Base64 |
| `P12_PASSWORD` | `.p12` 密码 |
| `PROVISIONING_PROFILE_BASE64` | `.mobileprovision` 的 Base64 |
| `KEYCHAIN_PASSWORD` | 临时钥匙串密码（任意强密码） |

描述文件的 Bundle ID 必须是 `com.txaniag.liquidcam`。`development` / `ad-hoc` 描述文件必须包含目标 iPhone 的 UDID；`app-store-connect` 用于上传 App Store Connect，不能直接侧载。

Windows 下生成 Base64：

```powershell
[Convert]::ToBase64String([IO.File]::ReadAllBytes("C:\path\cert.p12"))
[Convert]::ToBase64String([IO.File]::ReadAllBytes("C:\path\profile.mobileprovision"))
```

## 本地构建（macOS）

```bash
brew install xcodegen
xcodegen generate
open LiquidCam.xcodeproj
```

真机运行前在 Xcode 的 Signing & Capabilities 里选择自己的 Team，并确认 Info.plist 中的权限文案已随系统弹窗展示。

## 使用说明

1. 首次启动允许相机权限。
2. 底部模式条选择“照片”或“双摄同拍”。
3. 双摄模式下拖动小窗到喜欢的角落；点右下角切换按钮可交换主画面与小窗。
4. 点右上角风格胶囊打开调色盘，拖动色盘或选择预设，成片会应用当前风格。
5. 首次保存时允许相册权限，成片和原片会进入「Liquid Cam」相册。

## 实现说明

- 双摄会话预设固定为 `.inputPriority`，App 会从 `isMultiCamSupported` 的格式中优先选择后置 1080p / 前置 720p，并保持 30fps 可用。
- 预览层使用 `AVCaptureVideoPreviewLayer`，风格预览由 SwiftUI 混合层近似实现；保存时用 `CITemperatureAndTint`、`CIColorControls`、`CIExposureAdjust`、`CIVignette` 渲染真实成片。
- 双摄成片按照预览中小窗所在角落，以主画面宽度的 26.5% 合成 4:3 小窗。
- 工程不依赖第三方库。

## 目录

```text
LiquidCam/
├─ .github/workflows/          # GitHub Actions
├─ LiquidCam/
│  ├─ App/                     # App 入口
│  ├─ Camera/                  # 多摄会话、拍摄、合成、滤镜
│  ├─ Models/                  # 模式、风格与成片模型
│  ├─ Theme/                   # 颜色
│  ├─ Views/                   # Liquid Glass 界面
│  └─ Assets.xcassets/         # App 图标与颜色
├─ design/app-icon.html        # 图标矢量源文件
├─ scripts/render-icon.ps1     # 重新导出 1024 图标
└─ project.yml                 # XcodeGen 配置
```
