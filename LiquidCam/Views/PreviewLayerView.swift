import AVFoundation
import SwiftUI
import UIKit

final class PreviewContainerView: UIView {
    private var previewLayer: AVCaptureVideoPreviewLayer?

    func setPreviewLayer(_ newLayer: AVCaptureVideoPreviewLayer?, cornerRadius: CGFloat) {
        layer.cornerRadius = cornerRadius
        clipsToBounds = true

        guard previewLayer !== newLayer else { return }

        previewLayer?.removeFromSuperlayer()
        previewLayer = newLayer

        if let newLayer {
            newLayer.videoGravity = .resizeAspectFill
            layer.addSublayer(newLayer)
            setNeedsLayout()
        }
    }

    override func layoutSubviews() {
        super.layoutSubviews()

        CATransaction.begin()
        CATransaction.setDisableActions(true)
        previewLayer?.frame = bounds
        CATransaction.commit()
    }
}

struct PreviewLayerView: UIViewRepresentable {
    let layer: AVCaptureVideoPreviewLayer?
    var cornerRadius: CGFloat = 0

    func makeUIView(context: Context) -> PreviewContainerView {
        let view = PreviewContainerView()
        view.backgroundColor = .black
        view.clipsToBounds = true
        return view
    }

    func updateUIView(_ uiView: PreviewContainerView, context: Context) {
        uiView.setPreviewLayer(layer, cornerRadius: cornerRadius)
    }
}

struct StylePreviewOverlay: View {
    let style: PhotoStyle

    var body: some View {
        let strength = min(max(style.intensity, 0), 1)
        let temperature = min(max(style.temperature, -1), 1)
        let tone = min(max(style.tone, -1), 1)

        ZStack {
            if temperature > 0.001 {
                Color(red: 1.0, green: 0.56, blue: 0.22)
                    .opacity(temperature * 0.22 * strength)
                    .blendMode(.softLight)
            } else if temperature < -0.001 {
                Color(red: 0.22, green: 0.56, blue: 1.0)
                    .opacity(-temperature * 0.22 * strength)
                    .blendMode(.softLight)
            }

            if tone < -0.001 {
                Color(red: 0.96, green: 0.93, blue: 0.87)
                    .opacity(-tone * 0.14 * strength)
                    .blendMode(.screen)
            }

            if tone > 0.001 {
                RadialGradient(
                    colors: [.clear, .black.opacity(tone * 0.34 * strength)],
                    center: .center,
                    startRadius: 120,
                    endRadius: 560
                )
                .blendMode(.multiply)
            }

            if style.saturation < 0.2 {
                Color(white: 0.5)
                    .opacity((1 - style.saturation) * strength)
                    .blendMode(.saturation)
            } else if style.saturation > 1.001 {
                Color(red: 1.0, green: 0.72, blue: 0.34)
                    .opacity((style.saturation - 1) * 0.26 * strength)
                    .blendMode(.overlay)
            }
        }
        .animation(.linear(duration: 0.06), value: style)
    }
}

struct StyleMiniSwatch: View {
    let style: PhotoStyle

    var body: some View {
        ZStack {
            Circle()
                .fill(
                    LinearGradient(
                        colors: colors,
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
            Circle()
                .fill(
                    RadialGradient(
                        colors: [.white.opacity(0.75), .white.opacity(0)],
                        center: UnitPoint(x: 0.25, y: 0.2),
                        startRadius: 0.5,
                        endRadius: 20
                    )
                )
            Circle()
                .strokeBorder(.white.opacity(0.55), lineWidth: 1)
        }
        .shadow(color: .black.opacity(0.25), radius: 4, y: 2)
    }

    private var colors: [Color] {
        if style.isMonochrome {
            return [.rgb(0.05, 0.05, 0.06), .rgb(0.45, 0.45, 0.48), .rgb(0.95, 0.95, 0.96)]
        }

        let warmth = min(max(style.temperature, -1), 1)
        let vividness = min(max(style.tone, -1), 1)
        let warmA = (1.0, 0.54, 0.20)
        let warmB = (1.0, 0.82, 0.42)
        let coolA = (0.22, 0.62, 1.0)
        let coolB = (0.56, 0.90, 0.96)
        let neutralA = (0.95, 0.95, 0.96)
        let neutralB = (0.80, 0.84, 0.90)
        let amount = abs(warmth)
        let first = mix(neutralA, warmth >= 0 ? warmA : coolA, amount)
        let second = mix(neutralB, warmth >= 0 ? warmB : coolB, amount)
        let third = mix(first, (0.10, 0.12, 0.18), max(0, vividness) * 0.30)

        return [
            Color(red: first.0, green: first.1, blue: first.2),
            Color(red: second.0, green: second.1, blue: second.2),
            Color(red: third.0, green: third.1, blue: third.2)
        ]
    }

    private func mix(
        _ first: (Double, Double, Double),
        _ second: (Double, Double, Double),
        _ amount: Double
    ) -> (Double, Double, Double) {
        let value = min(max(amount, 0), 1)
        return (
            first.0 + (second.0 - first.0) * value,
            first.1 + (second.1 - first.1) * value,
            first.2 + (second.2 - first.2) * value
        )
    }
}

struct TopToolbar: View {
    @ObservedObject var camera: CameraEngine
    let onStyleTap: () -> Void

    var body: some View {
        GlassEffectContainer(spacing: 12) {
            ZStack {
                HStack(spacing: 12) {
                    flashButton
                    Spacer(minLength: 8)
                    styleButton
                }

                statusPill
            }
        }
    }

    private var flashButton: some View {
        Button(action: camera.cycleFlash) {
            Image(systemName: camera.flash.symbolName)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(
                    camera.canUseFlash && camera.flash != .off ? AppTheme.accent : Color.white
                )
                .frame(width: 44, height: 44)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .glassEffect(.regular.interactive(), in: .circle)
        .disabled(!camera.canUseFlash)
        .opacity(camera.canUseFlash ? 1 : 0.42)
        .accessibilityLabel("闪光灯：\(camera.flash.title)")
        .accessibilityHint(camera.canUseFlash ? "轻点切换关闭、自动和开启" : "前置摄像头不可用")
    }

    private var statusPill: some View {
        HStack(spacing: 7) {
            Circle()
                .fill(camera.isCapturing ? AppTheme.accent : AppTheme.liveGreen)
                .frame(width: 7, height: 7)
                .shadow(
                    color: (camera.isCapturing ? AppTheme.accent : AppTheme.liveGreen).opacity(0.8),
                    radius: 4
                )

            Text(camera.statusTitle)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.white)
                .lineLimit(1)
        }
        .padding(.horizontal, 14)
        .frame(height: 40)
        .glassEffect(.regular.tint(.black.opacity(0.24)), in: .capsule)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(camera.statusTitle)
    }

    private var styleButton: some View {
        Button(action: onStyleTap) {
            HStack(spacing: 8) {
                StyleMiniSwatch(style: camera.style)
                    .frame(width: 24, height: 24)

                Text(camera.style.displayName)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.white)
                    .lineLimit(1)

                Image(systemName: "chevron.up")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(.white.opacity(0.72))
            }
            .padding(.horizontal, 12)
            .frame(height: 44)
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .glassEffect(.regular.interactive(), in: .capsule)
        .accessibilityLabel("摄影风格：\(camera.style.displayName)")
        .accessibilityHint("打开调色盘")
    }
}
