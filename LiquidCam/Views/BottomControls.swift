import SwiftUI
import UIKit

struct BottomControls: View {
    @ObservedObject var camera: CameraEngine
    let onReviewTap: () -> Void

    var body: some View {
        VStack(spacing: 12) {
            ModeSwitcher(camera: camera)

            GlassEffectContainer(spacing: 24) {
                HStack(spacing: 0) {
                    Button(action: onReviewTap) {
                        ThumbnailView(image: camera.lastCapture?.image)
                    }
                    .buttonStyle(.plain)
                    .disabled(camera.lastCapture == nil)
                    .accessibilityLabel("查看最近拍摄的照片")
                    .frame(maxWidth: .infinity, alignment: .leading)

                    ShutterButton(
                        isCapturing: camera.isCapturing,
                        action: camera.capturePhoto
                    )

                    VStack(spacing: 8) {
                        Button(action: camera.swapCameras) {
                            Image(systemName: "arrow.triangle.2.circlepath.camera.fill")
                                .font(.system(size: 20, weight: .semibold))
                                .foregroundStyle(.white)
                                .frame(width: 52, height: 52)
                                .contentShape(Circle())
                        }
                        .buttonStyle(.plain)
                        .glassEffect(.regular.interactive(), in: .circle)
                        .disabled(camera.isConfiguring || camera.isCapturing)
                        .opacity(camera.isConfiguring || camera.isCapturing ? 0.55 : 1)
                        .accessibilityLabel(
                            camera.captureMode == .dual ? "交换主画面与小窗" : "切换前后摄像头"
                        )

                        if camera.captureMode == .photo {
                            Button(action: camera.stepZoom) {
                                Text(camera.zoomDisplayLabel)
                                    .font(.system(size: 12, weight: .bold).monospacedDigit())
                                    .foregroundStyle(.white)
                                    .frame(width: 52, height: 26)
                                    .contentShape(Capsule())
                            }
                            .buttonStyle(.plain)
                            .glassEffect(.regular.tint(.black.opacity(0.24)), in: .capsule)
                            .accessibilityLabel("当前变焦 \(camera.zoomDisplayLabel)，轻点循环切换")
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .trailing)
                }
                .padding(.horizontal, 4)
            }
        }
    }
}

struct ModeSwitcher: View {
    @ObservedObject var camera: CameraEngine

    var body: some View {
        HStack(spacing: 4) {
            ForEach(CaptureMode.allCases) { mode in
                modeButton(mode)
            }
        }
        .padding(4)
        .glassEffect(.regular.tint(.black.opacity(0.24)), in: .capsule)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("拍摄模式")
    }

    private func modeButton(_ mode: CaptureMode) -> some View {
        let isSelected = camera.captureMode == mode
        let isLocked = mode == .dual && !camera.isMultiCamSupported

        return Button {
            camera.setCaptureMode(mode)
        } label: {
            HStack(spacing: 5) {
                if isLocked {
                    Image(systemName: "lock.fill")
                        .font(.system(size: 9, weight: .bold))
                }

                Text(mode.title)
                    .font(.system(size: 14, weight: .semibold))
            }
            .foregroundStyle(isSelected ? Color.black : Color.white.opacity(0.82))
            .padding(.horizontal, 18)
            .frame(height: 40)
            .background {
                if isSelected {
                    Capsule()
                        .fill(.white)
                        .shadow(color: .black.opacity(0.18), radius: 8, y: 3)
                }
            }
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .disabled(isLocked || camera.isConfiguring || camera.isCapturing)
        .opacity(isLocked ? 0.42 : 1)
        .accessibilityLabel(mode.title)
        .accessibilityValue(isSelected ? "已选择" : "")
        .accessibilityHint(isLocked ? "当前设备不支持前后双摄同拍" : "")
    }
}

struct ShutterButton: View {
    let isCapturing: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack {
                Circle()
                    .fill(.white.opacity(0.16))
                    .frame(width: 88, height: 88)
                    .overlay {
                        Circle()
                            .strokeBorder(.white.opacity(0.28), lineWidth: 1)
                    }

                Circle()
                    .strokeBorder(.white, lineWidth: 4)
                    .frame(width: 76, height: 76)

                Circle()
                    .fill(.white)
                    .frame(width: 62, height: 62)
                    .shadow(color: .black.opacity(0.18), radius: 6, y: 2)
                    .overlay {
                        if isCapturing {
                            ProgressView()
                                .progressViewStyle(.circular)
                                .tint(.black)
                            .scaleEffect(1.15)
                        }
                    }
            }
            .contentShape(Circle())
        }
        .buttonStyle(ShutterButtonStyle())
        .disabled(isCapturing)
        .accessibilityLabel(isCapturing ? "正在拍摄" : "拍照")
    }
}

struct ShutterButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.92 : 1)
            .animation(
                .spring(response: 0.25, dampingFraction: 0.72),
                value: configuration.isPressed
            )
    }
}

struct ThumbnailView: View {
    let image: UIImage?

    var body: some View {
        Group {
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 52, height: 52)
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .strokeBorder(.white.opacity(0.35), lineWidth: 1)
                    }
                    .shadow(color: .black.opacity(0.28), radius: 10, y: 4)
            } else {
                ZStack {
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(.white.opacity(0.10))

                    Image(systemName: "photo.on.rectangle.angled")
                        .font(.system(size: 20, weight: .medium))
                        .foregroundStyle(.white.opacity(0.72))
                }
                .frame(width: 52, height: 52)
                .glassEffect(
                    .regular,
                    in: RoundedRectangle(cornerRadius: 16, style: .continuous)
                )
            }
        }
        .frame(width: 52, height: 52)
        .opacity(image == nil ? 0.85 : 1)
    }
}
