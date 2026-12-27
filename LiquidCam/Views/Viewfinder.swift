import AVFoundation
import SwiftUI

struct Viewfinder: View {
    @ObservedObject var camera: CameraEngine
    let onOpenStyle: () -> Void
    let onOpenReview: () -> Void
    let onOpenSettings: () -> Void

    @State private var flashOpacity: Double = 0
    @State private var lastFlashToken = 0
    @State private var pinchStartZoom: CGFloat?
    @State private var viewportSize: CGSize = .zero

    private var mainLayer: AVCaptureVideoPreviewLayer? {
        if camera.captureMode == .dual {
            return camera.primaryPosition == .back
                ? camera.backPreviewLayer
                : camera.frontPreviewLayer
        }
        return camera.backPreviewLayer
    }

    private var pipLayer: AVCaptureVideoPreviewLayer? {
        guard camera.captureMode == .dual else { return nil }
        return camera.primaryPosition == .back
            ? camera.frontPreviewLayer
            : camera.backPreviewLayer
    }

    var body: some View {
        GeometryReader { proxy in
            content(viewport: proxy.size)
                .onAppear {
                    viewportSize = proxy.size
                }
                .onChange(of: proxy.size) { _, newValue in
                    viewportSize = newValue
                }
        }
    }

    private func content(viewport: CGSize) -> some View {
        ZStack {
            Color.black

            PreviewLayerView(layer: mainLayer)
                .ignoresSafeArea()
                .contentShape(Rectangle())
                .gesture(previewGestures(viewport: viewport))

            StylePreviewOverlay(style: camera.style)
                .ignoresSafeArea()
                .allowsHitTesting(false)

            VStack(spacing: 0) {
                LinearGradient(
                    colors: [.black.opacity(0.64), .black.opacity(0.20), .clear],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .frame(height: 170)

                Spacer()

                LinearGradient(
                    colors: [.clear, .black.opacity(0.42), .black.opacity(0.84)],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .frame(height: 300)
            }
            .ignoresSafeArea()
            .allowsHitTesting(false)

            if !camera.isSessionRunning && !camera.isConfiguring {
                standbyPlaceholder
            }

            if camera.captureMode == .dual,
               let layer = pipLayer,
               let position = camera.pipPosition {
                PiPWindow(camera: camera, layer: layer, pipPosition: position)
            }

            FocusOverlay(indicator: camera.focusIndicator, viewportSize: viewport)

            VStack(spacing: 0) {
                TopToolbar(camera: camera, onStyleTap: onOpenStyle)
                    .padding(.horizontal, 16)
                    .padding(.top, 8)

                LensSwitcher(camera: camera)
                    .padding(.top, 10)
                    .transition(.opacity)

                Spacer()

                if camera.captureMode == .photo {
                    LensZoomBar(camera: camera, onOpenSettings: onOpenSettings)
                        .padding(.bottom, 12)
                }

                BottomControls(camera: camera, onReviewTap: onOpenReview)
                    .padding(.horizontal, 20)
                    .padding(.bottom, 8)
            }

            Color.white
                .opacity(flashOpacity)
                .ignoresSafeArea()
                .allowsHitTesting(false)

            if camera.isConfiguring {
                ConfiguringOverlay()
            }
        }
        .onChange(of: camera.shutterFlashToken) { _, newValue in
            guard newValue != lastFlashToken else { return }
            lastFlashToken = newValue
            flashOpacity = 0.72
            withAnimation(.easeOut(duration: 0.28)) {
                flashOpacity = 0
            }
        }
        .onAppear {
            lastFlashToken = camera.shutterFlashToken
        }
    }

    private func previewGestures(viewport: CGSize) -> some Gesture {
        SimultaneousGesture(
            SpatialTapGesture()
                .onEnded { value in
                    guard camera.captureMode == .photo else { return }
                    camera.focus(
                        atPreviewPoint: value.location,
                        previewSize: viewport
                    )
                },
            pinchToZoom
        )
    }

    private var pinchToZoom: some Gesture {
        MagnifyGesture()
            .onChanged { value in
                guard camera.captureMode == .photo else { return }
                let start = pinchStartZoom ?? camera.zoomFactor
                if pinchStartZoom == nil {
                    pinchStartZoom = start
                }
                camera.setZoom(start * value.magnification)
            }
            .onEnded { _ in
                pinchStartZoom = nil
            }
    }

    private var standbyPlaceholder: some View {
        #if targetEnvironment(simulator)
        let symbolName = "iphone"
        let title = "请在 iPhone 真机上体验"
        let subtitle = "模拟器没有摄像头；双摄同拍、实时取景与调色成片请连接真机"
        #else
        let symbolName = camera.errorMessage == nil ? "camera.aperture" : "camera.fill"
        let title = camera.errorMessage == nil ? "正在启动相机…" : "相机暂不可用"
        let subtitle = camera.errorMessage == nil
            ? "首次启动可能需要一点时间"
            : "请确认在 iPhone 真机上运行并允许相机权限"
        #endif

        return VStack(spacing: 10) {
            Image(systemName: symbolName)
                .font(.system(size: 30, weight: .medium))
                .foregroundStyle(.white.opacity(0.84))

            Text(title)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(.white)

            Text(subtitle)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.white.opacity(0.62))
                .multilineTextAlignment(.center)
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 20)
        .frame(maxWidth: 300)
        .glassEffect(
            .regular.tint(.black.opacity(0.30)),
            in: RoundedRectangle(cornerRadius: 28, style: .continuous)
        )
        .allowsHitTesting(false)
        .accessibilityElement(children: .combine)
    }
}

private struct ConfiguringOverlay: View {
    var body: some View {
        ZStack {
            Color.black.opacity(0.34)
                .ignoresSafeArea()

            VStack(spacing: 12) {
                ProgressView()
                    .tint(.white)

                Text("正在切换摄像头…")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.92))
            }
            .padding(.horizontal, 24)
            .frame(height: 92)
            .glassEffect(
                .regular.tint(.black.opacity(0.30)),
                in: RoundedRectangle(cornerRadius: 28, style: .continuous)
            )
        }
        .transition(.opacity)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("正在切换摄像头")
    }
}
