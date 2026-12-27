import SwiftUI

struct StylePaletteSheet: View {
    @ObservedObject var camera: CameraEngine
    let onClose: () -> Void

    @State private var sheetOffset: CGFloat = 0

    var body: some View {
        GeometryReader { proxy in
            let sheetWidth = proxy.size.width
            let maxSheetHeight = proxy.size.height * 0.54
            let widthCap = sheetWidth - 96
            let heightCap = maxSheetHeight - 180
            let padSize = max(160, min(widthCap, heightCap, 244))

            ZStack(alignment: .bottom) {
                Color.black.opacity(0.30)
                    .ignoresSafeArea()
                    .onTapGesture(perform: onClose)
                    .accessibilityHidden(true)

                panel(padSize: padSize)
                    .frame(width: sheetWidth)
                    .offset(y: max(0, sheetOffset))
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .ignoresSafeArea(edges: .bottom)
            }
        }
    }

    private func panel(padSize: CGFloat) -> some View {
        VStack(spacing: 8) {
            VStack(spacing: 8) {
                Capsule()
                    .fill(.white.opacity(0.42))
                    .frame(width: 36, height: 5)

                header
            }
            .padding(.top, 8)
            .contentShape(Rectangle())
            .gesture(sheetDragGesture)

            presetStrip

            PalettePad(camera: camera, size: padSize)

            IntensityControl(camera: camera)
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 20)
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

    private var header: some View {
        HStack(spacing: 10) {
            Text("摄影风格")
                .font(.system(size: 20, weight: .bold))
                .tracking(-0.4)
                .foregroundStyle(.white)

            Spacer(minLength: 8)

            Button {
                withAnimation(.spring(response: 0.36, dampingFraction: 0.86)) {
                    camera.resetStyle()
                }
            } label: {
                Text("还原")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.78))
                    .padding(.horizontal, 10)
                    .frame(height: 32)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("还原为自然风格")

            Button(action: onClose) {
                Text("完成")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(.black)
                    .padding(.horizontal, 14)
                    .frame(height: 32)
                    .background(.white, in: Capsule())
            }
            .buttonStyle(.plain)
            .accessibilityHint("关闭调色盘并返回相机")
        }
        .frame(height: 32)
    }

    private var presetStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 3) {
                ForEach(StylePreset.allCases) { preset in
                    let isSelected = camera.style.matches(preset)

                    Button {
                        withAnimation(.spring(response: 0.38, dampingFraction: 0.82)) {
                            camera.applyStylePreset(preset)
                        }
                    } label: {
                        VStack(spacing: 4) {
                            StylePresetSwatch(preset: preset, selected: isSelected)
                                .frame(width: 38, height: 38)

                            Text(preset.title)
                                .font(.system(size: 11, weight: isSelected ? .bold : .semibold))
                                .foregroundStyle(isSelected ? Color.white : Color.white.opacity(0.62))
                                .lineLimit(1)
                        }
                        .frame(width: 46)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(preset.title)风格")
                    .accessibilityValue(isSelected ? "已选择" : "")
                }
            }
            .padding(.horizontal, 2)
            .padding(.vertical, 1)
        }
        .frame(height: 58)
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

private struct StylePresetSwatch: View {
    let preset: StylePreset
    let selected: Bool

    var body: some View {
        ZStack {
            Circle()
                .fill(
                    LinearGradient(
                        colors: preset.swatchColors,
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )

            Circle()
                .fill(
                    RadialGradient(
                        colors: [.white.opacity(0.62), .white.opacity(0)],
                        center: UnitPoint(x: 0.28, y: 0.22),
                        startRadius: 1,
                        endRadius: 26
                    )
                )
        }
        .overlay {
            Circle()
                .strokeBorder(
                    selected ? Color.white : Color.white.opacity(0.20),
                    lineWidth: selected ? 2.5 : 1
                )
        }
        .shadow(
            color: selected ? Color.white.opacity(0.24) : Color.black.opacity(0.18),
            radius: selected ? 8 : 4,
            y: 2
        )
        .scaleEffect(selected ? 1.06 : 1)
    }
}

private struct PalettePad: View {
    @ObservedObject var camera: CameraEngine
    let size: CGFloat

    private var cornerRadius: CGFloat { max(20, size * 0.10) }

    var body: some View {
        let inset = max(14, size * 0.075)
        let usable = size - inset * 2
        let normalizedX = min(max((camera.style.temperature + 1) / 2, 0), 1)
        let normalizedY = min(max(1 - (camera.style.tone + 1) / 2, 0), 1)
        let handlePoint = CGPoint(
            x: inset + CGFloat(normalizedX) * usable,
            y: inset + CGFloat(normalizedY) * usable
        )

        ZStack {
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .fill(
                    MeshGradient(
                        width: 2,
                        height: 2,
                        points: [
                            [0, 0], [1, 0],
                            [0, 1], [1, 1]
                        ],
                        colors: [
                            Color(red: 0.20, green: 0.72, blue: 0.98),
                            Color(red: 1.00, green: 0.55, blue: 0.28),
                            Color(red: 0.62, green: 0.70, blue: 0.88),
                            Color(red: 0.82, green: 0.43, blue: 0.44)
                        ]
                    )
                )

            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [.white.opacity(0.24), .clear, .black.opacity(0.16)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )

            Path { path in
                path.move(to: CGPoint(x: size / 2, y: 12))
                path.addLine(to: CGPoint(x: size / 2, y: size - 12))
                path.move(to: CGPoint(x: 12, y: size / 2))
                path.addLine(to: CGPoint(x: size - 12, y: size / 2))
            }
            .stroke(.white.opacity(0.22), style: StrokeStyle(lineWidth: 1, dash: [4, 5]))

            Circle()
                .strokeBorder(.white.opacity(0.40), lineWidth: 1)
                .frame(width: size * 0.06, height: size * 0.06)

            ZStack {
                Circle()
                    .fill(.white.opacity(0.22))
                    .frame(width: size * 0.11, height: size * 0.11)

                Circle()
                    .fill(.white)
                    .frame(width: size * 0.083, height: size * 0.083)
                    .shadow(color: .black.opacity(0.28), radius: 6, y: 2)

                Circle()
                    .strokeBorder(Color.black.opacity(0.26), lineWidth: 1.5)
                    .frame(width: size * 0.05, height: size * 0.05)

                Circle()
                    .fill(Color.black.opacity(0.70))
                    .frame(width: size * 0.016, height: size * 0.016)
            }
            .position(handlePoint)

            cornerLabel("清冷鲜明")
                .position(x: size * 0.27, y: 16)
            cornerLabel("暖调鲜明")
                .position(x: size * 0.73, y: 16)
            cornerLabel("清冷柔和")
                .position(x: size * 0.27, y: size - 16)
            cornerLabel("暖调浓郁")
                .position(x: size * 0.73, y: size - 16)

            axisLabel("浓郁")
                .position(x: size / 2, y: size * 0.10)
            axisLabel("柔和")
                .position(x: size / 2, y: size * 0.90)
            axisLabel("清冷")
                .rotationEffect(.degrees(-90))
                .position(x: size * 0.10, y: size / 2)
            axisLabel("暖调")
                .rotationEffect(.degrees(90))
                .position(x: size * 0.90, y: size / 2)
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .strokeBorder(.white.opacity(0.34), lineWidth: 1)
        }
        .shadow(color: .black.opacity(0.22), radius: 14, y: 8)
        .contentShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { value in
                    let rawX = (value.location.x - inset) / usable
                    let rawY = (value.location.y - inset) / usable
                    let x = min(max(rawX, 0), 1)
                    let y = min(max(rawY, 0), 1)
                    camera.updatePalette(
                        temperature: Double(x) * 2 - 1,
                        tone: 1 - Double(y) * 2
                    )
                }
        )
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("调色盘")
        .accessibilityValue(
            "\(camera.style.displayName)，色温 \(Int(camera.style.temperature * 100))，影调 \(Int(camera.style.tone * 100))"
        )
        .accessibilityHint("左右拖动调整色温，上下拖动调整影调")
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment:
                camera.updatePalette(
                    temperature: min(camera.style.temperature + 0.1, 1),
                    tone: camera.style.tone
                )
            case .decrement:
                camera.updatePalette(
                    temperature: max(camera.style.temperature - 0.1, -1),
                    tone: camera.style.tone
                )
            @unknown default:
                break
            }
        }
    }

    private func axisLabel(_ title: String) -> some View {
        Text(title)
            .font(.system(size: max(8, size * 0.038), weight: .bold))
            .tracking(0.6)
            .foregroundStyle(.white.opacity(0.52))
    }

    private func cornerLabel(_ title: String) -> some View {
        Text(title)
            .font(.system(size: max(8, size * 0.038), weight: .semibold))
            .foregroundStyle(.white.opacity(0.88))
            .shadow(color: .black.opacity(0.35), radius: 3, y: 1)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
    }
}

private struct IntensityControl: View {
    @ObservedObject var camera: CameraEngine

    var body: some View {
        HStack(spacing: 10) {
            Text("强度")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.white.opacity(0.78))

            GeometryReader { proxy in
                let width = proxy.size.width
                let progress = CGFloat(min(max(camera.style.intensity, 0), 1))

                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(.white.opacity(0.16))
                        .frame(height: 6)

                    Capsule()
                        .fill(.white)
                        .frame(width: max(6, width * progress), height: 6)

                    Circle()
                        .fill(.white)
                        .frame(width: 18, height: 18)
                        .shadow(color: .black.opacity(0.24), radius: 4, y: 1)
                        .offset(x: max(0, min(width - 18, width * progress - 9)))
                }
                .frame(height: 24)
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { value in
                            let normalized = min(max(value.location.x / width, 0), 1)
                            camera.setStyleIntensity(Double(normalized))
                        }
                )
            }
            .frame(height: 24)

            Text("\(Int((camera.style.intensity * 100).rounded()))%")
                .font(.system(size: 11, weight: .semibold).monospacedDigit())
                .foregroundStyle(.white.opacity(0.62))
                .frame(width: 32, alignment: .trailing)
        }
        .frame(height: 26)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("调色强度")
        .accessibilityValue("\(Int((camera.style.intensity * 100).rounded()))%")
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment:
                camera.setStyleIntensity(camera.style.intensity + 0.05)
            case .decrement:
                camera.setStyleIntensity(camera.style.intensity - 0.05)
            @unknown default:
                break
            }
        }
    }
}
