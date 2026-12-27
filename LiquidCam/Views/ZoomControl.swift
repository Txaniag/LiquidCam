import SwiftUI

struct LensZoomBar: View {
    @ObservedObject var camera: CameraEngine
    let onOpenSettings: () -> Void

    private var zoomSteps: [CGFloat] {
        if camera.zoomFactor > 5.1 {
            return [3, 5, 10]
        }
        if camera.zoomFactor > 2.6 {
            return [2, 3, 5]
        }
        if camera.zoomFactor > 1.4 {
            return [1, 2, 3]
        }
        return [0.5, 1, 2]
    }

    var body: some View {
        GlassEffectContainer(spacing: 12) {
            ZStack {
                HStack(spacing: 10) {
                    ForEach(zoomSteps, id: \.self) { step in
                        zoomButton(step)
                    }
                }
                .padding(.horizontal, 6)
                .frame(height: 52)
                .glassEffect(.regular.tint(.black.opacity(0.28)), in: .capsule)

                HStack {
                    Spacer()

                    Button(action: onOpenSettings) {
                        HStack(spacing: 4) {
                            Image(systemName: "slider.horizontal.3")
                                .font(.system(size: 12, weight: .bold))
                            Text(camera.captureFormat.title)
                                .font(.system(size: 11, weight: .bold))
                        }
                        .foregroundStyle(.white.opacity(0.88))
                        .padding(.horizontal, 10)
                        .frame(height: 34)
                        .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .glassEffect(.regular.interactive(), in: .capsule)
                    .accessibilityLabel("照片设置：格式 \(camera.captureFormat.title)")
                }
                .padding(.horizontal, 4)
            }
        }
        .padding(.horizontal, 20)
    }

    private func zoomButton(_ step: CGFloat) -> some View {
        let isActive = abs(camera.zoomFactor - step) < 0.06

        return Button {
            withAnimation(.spring(response: 0.32, dampingFraction: 0.82)) {
                camera.setZoom(step)
            }
            UISelectionFeedbackGenerator().selectionChanged()
        } label: {
            Text(zoomLabel(step))
                .font(.system(size: 13, weight: isActive ? .bold : .semibold).monospacedDigit())
                .foregroundStyle(isActive ? Color.black : Color.white.opacity(0.84))
                .frame(width: 44, height: 44)
                .background {
                    if isActive {
                        Circle()
                            .fill(.white)
                            .shadow(color: .black.opacity(0.16), radius: 6, y: 2)
                    }
                }
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("变焦 \(zoomLabel(step))")
        .accessibilityValue(isActive ? "已选择" : "")
    }

    private func zoomLabel(_ step: CGFloat) -> String {
        if step < 1 {
            return String(format: "%.1f", step)
        }
        return "\(Int(step))"
    }
}

struct LensSwitcher: View {
    @ObservedObject var camera: CameraEngine

    var body: some View {
        let options = camera.availableLenses

        if options.count > 1 {
            HStack(spacing: 4) {
                ForEach(options) { option in
                    Button {
                        withAnimation(.spring(response: 0.32, dampingFraction: 0.84)) {
                            camera.setLens(option.lens)
                        }
                    } label: {
                        Text(option.label)
                            .font(.system(size: 12, weight: camera.selectedLens == option.lens ? .bold : .semibold).monospacedDigit())
                            .foregroundStyle(camera.selectedLens == option.lens ? Color.black : Color.white.opacity(0.86))
                            .frame(width: 36, height: 36)
                            .background {
                                if camera.selectedLens == option.lens {
                                    Circle().fill(.white)
                                }
                            }
                            .contentShape(Circle())
                    }
                    .buttonStyle(.plain)
                    .disabled(camera.isConfiguring || camera.isCapturing)
                    .accessibilityLabel("\(option.label) 镜头")
                    .accessibilityValue(camera.selectedLens == option.lens ? "已选择" : "")
                }
            }
            .padding(4)
            .glassEffect(.regular.tint(.black.opacity(0.30)), in: .capsule)
        }
    }
}

