import SwiftUI

struct StylePaletteSheet: View {
    @ObservedObject var camera: CameraEngine
    let onClose: () -> Void

    @State private var sheetOffset: CGFloat = 0

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .bottom) {
                Color.black.opacity(0.46)
                    .ignoresSafeArea()
                    .onTapGesture(perform: onClose)
                    .accessibilityHidden(true)

                panel
                    .frame(maxWidth: 440)
                    .padding(.horizontal, 12)
                    .padding(.bottom, max(proxy.safeAreaInsets.bottom, 12) + 4)
                    .offset(y: max(0, sheetOffset))
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
    }

    private var panel: some View {
        VStack(spacing: 0) {
            Capsule()
                .fill(.white.opacity(0.42))
                .frame(width: 36, height: 5)
                .padding(.top, 10)
                .padding(.bottom, 6)

            header
                .padding(.horizontal, 24)
                .padding(.bottom, 8)
                .contentShape(Rectangle())
                .gesture(sheetDragGesture)

            presetStrip
                .padding(.bottom, 6)

            PalettePad(camera: camera)
                .frame(width: 336, height: 336)

            IntensityControl(camera: camera)
                .padding(.horizontal, 24)
                .padding(.top, 2)
                .padding(.bottom, 14)

            Button(action: onClose) {
                Text("完成")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(.black)
                    .frame(maxWidth: .infinity)
                    .frame(height: 52)
                    .background(.white, in: Capsule())
            }
            .buttonStyle(.plain)
            .padding(.horizontal, 20)
            .padding(.bottom, 14)
            .accessibilityHint("关闭调色盘并返回相机")
        }
        .glassEffect(
            .regular.tint(.black.opacity(0.38)),
            in: RoundedRectangle(cornerRadius: 36, style: .continuous)
        )
        .shadow(color: .black.opacity(0.35), radius: 30, y: 16)
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text("摄影风格")
                    .font(.system(size: 22, weight: .bold))
                    .tracking(-0.5)
                    .foregroundStyle(.white)

                Text("拖动色盘，实时调整色温与影调")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(.white.opacity(0.64))
            }

            Spacer(minLength: 8)

            Button {
                withAnimation(.spring(response: 0.36, dampingFraction: 0.86)) {
                    camera.resetStyle()
                }
            } label: {
                Text("还原")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.92))
                    .padding(.horizontal, 14)
                    .frame(height: 36)
                    .background(.white.opacity(0.13), in: Capsule())
                    .overlay {
                        Capsule().strokeBorder(.white.opacity(0.14), lineWidth: 1)
                    }
            }
            .buttonStyle(.plain)
            .accessibilityLabel("还原为自然风格")
        }
    }

    private var presetStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(StylePreset.allCases) { preset in
                    let isSelected = camera.style.matches(preset)

                    Button {
                        withAnimation(.spring(response: 0.38, dampingFraction: 0.82)) {
                            camera.applyStylePreset(preset)
                        }
                    } label: {
                        VStack(spacing: 5) {
                            StylePresetSwatch(preset: preset, selected: isSelected)
                                .frame(width: 44, height: 44)

                            Text(preset.title)
                                .font(.system(size: 12, weight: isSelected ? .bold : .semibold))
                                .foregroundStyle(isSelected ? Color.white : Color.white.opacity(0.64))
                        }
                        .frame(width: 54)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(preset.title)风格")
                    .accessibilityValue(isSelected ? "已选择" : "")
                }
            }
            .padding(.horizontal, 22)
            .padding(.vertical, 2)
        }
    }

    private var sheetDragGesture: some Gesture {
        DragGesture(minimumDistance: 8)
            .onChanged { value in
                sheetOffset = max(0, value.translation.height)
            }
            .onEnded { value in
                if value.translation.height > 100 || value.predictedEndTranslation.height > 220 {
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
                        colors: [.white.opacity(0.68), .white.opacity(0)],
                        center: UnitPoint(x: 0.28, y: 0.22),
                        startRadius: 1,
                        endRadius: 32
                    )
                )

            Circle()
                .strokeBorder(.white.opacity(0.22), lineWidth: 1)
                .padding(4)
        }
        .overlay {
            Circle()
                .strokeBorder(
                    selected ? Color.white : Color.white.opacity(0.20),
                    lineWidth: selected ? 2.5 : 1
                )
        }
        .shadow(
            color: selected ? Color.white.opacity(0.28) : Color.black.opacity(0.20),
            radius: selected ? 10 : 5,
            y: selected ? 3 : 2
        )
        .scaleEffect(selected ? 1.06 : 1)
    }
}

private struct PalettePad: View {
    @ObservedObject var camera: CameraEngine

    private let canvas: CGFloat = 336
    private let side: CGFloat = 292
    private let inset: CGFloat = 22

    var body: some View {
        let center = canvas / 2

        ZStack {
            padSurface
                .frame(width: side, height: side)
                .position(x: center, y: center)

            axisLabel("浓郁", rotation: 0)
                .position(x: center, y: 10)
            axisLabel("柔和", rotation: 0)
                .position(x: center, y: canvas - 10)
            axisLabel("清冷", rotation: -90)
                .position(x: 10, y: center)
            axisLabel("暖调", rotation: 90)
                .position(x: canvas - 10, y: center)
        }
        .frame(width: canvas, height: canvas)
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

    private var padSurface: some View {
        let usable = side - inset * 2
        let normalizedX = min(max((camera.style.temperature + 1) / 2, 0), 1)
        let normalizedY = min(max(1 - (camera.style.tone + 1) / 2, 0), 1)
        let handlePoint = CGPoint(
            x: inset + CGFloat(normalizedX) * usable,
            y: inset + CGFloat(normalizedY) * usable
        )

        return ZStack {
            RoundedRectangle(cornerRadius: 30, style: .continuous)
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

            RoundedRectangle(cornerRadius: 30, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [.white.opacity(0.26), .clear, .black.opacity(0.18)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )

            Circle()
                .fill(
                    RadialGradient(
                        colors: [.white.opacity(0.26), .clear],
                        center: .center,
                        startRadius: 2,
                        endRadius: 86
                    )
                )
                .frame(width: 170, height: 170)
                .blur(radius: 8)

            Path { path in
                path.move(to: CGPoint(x: side / 2, y: 14))
                path.addLine(to: CGPoint(x: side / 2, y: side - 14))
                path.move(to: CGPoint(x: 14, y: side / 2))
                path.addLine(to: CGPoint(x: side - 14, y: side / 2))
            }
            .stroke(.white.opacity(0.24), style: StrokeStyle(lineWidth: 1, dash: [4, 5]))

            Circle()
                .strokeBorder(.white.opacity(0.44), lineWidth: 1)
                .frame(width: 20, height: 20)
                .position(x: side / 2, y: side / 2)

            cornerLabel("清冷鲜明")
                .position(x: 62, y: 24)
            cornerLabel("暖调鲜明")
                .position(x: side - 62, y: 24)
            cornerLabel("清冷柔和")
                .position(x: 62, y: side - 24)
            cornerLabel("暖调浓郁")
                .position(x: side - 62, y: side - 24)

            ZStack {
                Circle()
                    .fill(.white.opacity(0.24))
                    .frame(width: 42, height: 42)

                Circle()
                    .fill(.white)
                    .frame(width: 32, height: 32)
                    .shadow(color: .black.opacity(0.28), radius: 10, y: 4)

                Circle()
                    .strokeBorder(Color.black.opacity(0.28), lineWidth: 2)
                    .frame(width: 20, height: 20)

                Circle()
                    .fill(Color.black.opacity(0.72))
                    .frame(width: 6, height: 6)
            }
            .position(handlePoint)
        }
        .frame(width: side, height: side)
        .clipShape(RoundedRectangle(cornerRadius: 30, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 30, style: .continuous)
                .strokeBorder(.white.opacity(0.38), lineWidth: 1)
        }
        .shadow(color: .black.opacity(0.25), radius: 18, y: 10)
        .contentShape(RoundedRectangle(cornerRadius: 30, style: .continuous))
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
    }

    private func axisLabel(_ title: String, rotation: Double) -> some View {
        Text(title)
            .font(.system(size: 11, weight: .bold))
            .tracking(1.2)
            .foregroundStyle(.white.opacity(0.62))
            .rotationEffect(.degrees(rotation))
    }

    private func cornerLabel(_ title: String) -> some View {
        Text(title)
            .font(.system(size: 10, weight: .semibold))
            .foregroundStyle(.white.opacity(0.86))
            .shadow(color: .black.opacity(0.35), radius: 3, y: 1)
    }
}

private struct IntensityControl: View {
    @ObservedObject var camera: CameraEngine

    var body: some View {
        VStack(spacing: 10) {
            HStack {
                Label("强度", systemImage: "slider.horizontal.3")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.92))

                Spacer()

                Text("\(Int((camera.style.intensity * 100).rounded()))%")
                    .font(.system(size: 13, weight: .semibold).monospacedDigit())
                    .foregroundStyle(.white.opacity(0.68))
            }

            GeometryReader { proxy in
                let width = proxy.size.width
                let progress = CGFloat(min(max(camera.style.intensity, 0), 1))

                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(.white.opacity(0.16))
                        .frame(height: 8)

                    Capsule()
                        .fill(
                            LinearGradient(
                                colors: [.white.opacity(0.72), .white],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .frame(width: max(8, width * progress), height: 8)

                    Circle()
                        .fill(.white)
                        .frame(width: 26, height: 26)
                        .shadow(color: .black.opacity(0.25), radius: 6, y: 2)
                        .offset(x: max(0, min(width - 26, width * progress - 13)))
                }
                .frame(height: 32)
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { value in
                            let normalized = min(max(value.location.x / width, 0), 1)
                            camera.setStyleIntensity(Double(normalized))
                        }
                )
            }
            .frame(height: 32)
        }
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
