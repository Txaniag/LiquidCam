import SwiftUI

struct PhotoSettingsSheet: View {
    @ObservedObject var camera: CameraEngine
    let onClose: () -> Void

    @State private var sheetOffset: CGFloat = 0

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .bottom) {
                Color.black.opacity(0.30)
                    .ignoresSafeArea()
                    .onTapGesture(perform: onClose)
                    .accessibilityHidden(true)

                panel
                    .frame(width: proxy.size.width)
                    .offset(y: max(0, sheetOffset))
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .ignoresSafeArea(edges: .bottom)
            }
        }
    }

    private var panel: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(spacing: 8) {
                Capsule()
                    .fill(.white.opacity(0.42))
                    .frame(width: 36, height: 5)

                HStack(spacing: 10) {
                    Text("照片设置")
                        .font(.system(size: 20, weight: .bold))
                        .tracking(-0.4)
                        .foregroundStyle(.white)

                    Spacer(minLength: 8)

                    Button(action: onClose) {
                        Text("完成")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(.black)
                            .padding(.horizontal, 14)
                            .frame(height: 32)
                            .background(.white, in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint("关闭设置并返回相机")
                }
                .frame(height: 32)
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
            .gesture(sheetDragGesture)

            section(title: "画质", subtitle: "像素越高，文件越大") {
                HStack(spacing: 8) {
                    ForEach(camera.qualityOptions) { option in
                        qualityChip(option)
                    }

                    if camera.qualityOptions.isEmpty {
                        Text("正在读取设备能力…")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.6))
                    }
                }
            }

            section(title: "格式", subtitle: "HEIF 体积更小，JPEG 兼容性更好") {
                HStack(spacing: 8) {
                    ForEach(CaptureFormat.allCases) { format in
                        formatChip(format)
                    }
                }
            }

            Text("双摄同拍使用后置与前置广角镜头，变焦和镜头切换在照片模式下生效。")
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(.white.opacity(0.52))
                .lineSpacing(2)
                .padding(.bottom, 4)
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
        .padding(.bottom, 22)
        .glassEffect(
            .regular.tint(.black.opacity(0.46)),
            in: UnevenRoundedRectangle(
                topLeadingRadius: 30,
                bottomLeadingRadius: 0,
                bottomTrailingRadius: 0,
                topTrailingRadius: 30,
                style: .continuous
            )
        )
        .shadow(color: .black.opacity(0.30), radius: 20, y: 10)
    }

    private func section<Content: View>(
        title: String,
        subtitle: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(.white.opacity(0.92))

                Text(subtitle)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.white.opacity(0.52))
            }

            content()
        }
    }

    private func qualityChip(_ option: QualityOption) -> some View {
        let isSelected = camera.selectedQuality == option.quality

        return Button {
            withAnimation(.spring(response: 0.3, dampingFraction: 0.86)) {
                camera.setQuality(option.quality)
            }
            UISelectionFeedbackGenerator().selectionChanged()
        } label: {
            VStack(spacing: 2) {
                Text(option.quality.title)
                    .font(.system(size: 13, weight: .bold))

                Text(option.label)
                    .font(.system(size: 10, weight: .semibold).monospacedDigit())
                    .opacity(0.66)
            }
            .foregroundStyle(isSelected ? Color.black : Color.white.opacity(0.88))
            .frame(maxWidth: .infinity)
            .frame(height: 50)
            .background {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(isSelected ? Color.white : Color.white.opacity(0.12))
            }
            .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("画质 \(option.quality.title)，\(option.label)")
        .accessibilityValue(isSelected ? "已选择" : "")
    }

    private func formatChip(_ format: CaptureFormat) -> some View {
        let isSelected = camera.captureFormat == format

        return Button {
            withAnimation(.spring(response: 0.3, dampingFraction: 0.86)) {
                camera.setCaptureFormat(format)
            }
            UISelectionFeedbackGenerator().selectionChanged()
        } label: {
            VStack(spacing: 2) {
                Text(format.title)
                    .font(.system(size: 13, weight: .bold))

                Text(format.subtitle)
                    .font(.system(size: 10, weight: .semibold))
                    .opacity(0.66)
            }
            .foregroundStyle(isSelected ? Color.black : Color.white.opacity(0.88))
            .frame(maxWidth: .infinity)
            .frame(height: 50)
            .background {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(isSelected ? Color.white : Color.white.opacity(0.12))
            }
            .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("格式 \(format.title)")
        .accessibilityValue(isSelected ? "已选择" : "")
    }

    private var sheetDragGesture: some Gesture {
        DragGesture(minimumDistance: 8)
            .onChanged { value in
                sheetOffset = max(0, value.translation.height)
            }
            .onEnded { value in
                if value.translation.height > 80 || value.predictedEndTranslation.height > 180 {
                    onClose()
                } else {
                    withAnimation(.spring(response: 0.34, dampingFraction: 0.86)) {
                        sheetOffset = 0
                    }
                }
            }
    }
}

