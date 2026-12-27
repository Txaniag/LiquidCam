import SwiftUI
import UIKit

struct PermissionView: View {
    @ObservedObject var camera: CameraEngine
    @Environment(\.openURL) private var openURL

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            backgroundGlow
                .ignoresSafeArea()

            VStack(spacing: 24) {
                ZStack {
                    Circle()
                        .fill(.clear)
                        .frame(width: 96, height: 96)
                        .glassEffect(.regular.tint(.white.opacity(0.08)), in: .circle)

                    Image(systemName: "camera.aperture")
                        .font(.system(size: 42, weight: .medium))
                        .foregroundStyle(.white)
                }

                VStack(spacing: 8) {
                    Text(title)
                        .font(.system(size: 28, weight: .bold))
                        .tracking(-0.6)
                        .foregroundStyle(.white)
                        .multilineTextAlignment(.center)

                    Text(message)
                        .font(.system(size: 15, weight: .regular))
                        .foregroundStyle(.white.opacity(0.68))
                        .multilineTextAlignment(.center)
                        .lineSpacing(3)
                }

                Button(action: primaryAction) {
                    Text(buttonTitle)
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(.black)
                        .frame(width: 220, height: 52)
                        .background(.white, in: Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityHint("继续进入相机")

                Text("相机画面仅在本机处理，不会上传")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.white.opacity(0.46))
            }
            .padding(.horizontal, 28)
            .padding(.vertical, 32)
            .frame(maxWidth: 360)
            .glassEffect(
                .regular.tint(.black.opacity(0.30)),
                in: RoundedRectangle(cornerRadius: 36, style: .continuous)
            )
            .shadow(color: .black.opacity(0.35), radius: 30, y: 16)
            .padding(.horizontal, 24)
        }
    }

    private var backgroundGlow: some View {
        ZStack {
            Circle()
                .fill(Color(red: 0.14, green: 0.48, blue: 0.92).opacity(0.34))
                .frame(width: 340, height: 340)
                .blur(radius: 90)
                .offset(x: -130, y: -260)

            Circle()
                .fill(Color(red: 1.0, green: 0.48, blue: 0.22).opacity(0.26))
                .frame(width: 300, height: 300)
                .blur(radius: 90)
                .offset(x: 150, y: 290)
        }
        .clipped()
    }

    private var title: String {
        switch camera.authorizationStatus {
        case .denied, .restricted:
            return "需要相机权限"
        case .notDetermined:
            return "欢迎使用 Liquid Cam"
        default:
            return "正在准备相机"
        }
    }

    private var message: String {
        switch camera.authorizationStatus {
        case .denied, .restricted:
            return "请在系统设置中允许 Liquid Cam 使用相机，才能进行取景、双摄同拍与调色。"
        case .notDetermined:
            return "允许访问相机后，即可体验前后双摄同拍、实时调色盘与液态玻璃界面。"
        default:
            return "相机正在准备中。"
        }
    }

    private var buttonTitle: String {
        switch camera.authorizationStatus {
        case .denied, .restricted:
            return "前往设置"
        default:
            return "允许访问相机"
        }
    }

    private func primaryAction() {
        switch camera.authorizationStatus {
        case .denied, .restricted:
            if let url = URL(string: UIApplication.openSettingsURLString) {
                openURL(url)
            }
        default:
            camera.prepare()
        }
    }
}

