import SwiftUI

struct CameraScreen: View {
    @ObservedObject var camera: CameraEngine
    @Environment(\.scenePhase) private var scenePhase

    @State private var showStyleSheet = false
    @State private var showSettingsSheet = false
    @State private var showReview = false
    @State private var toastMessage: String?
    @State private var toastTask: Task<Void, Never>?

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            if camera.authorizationStatus == .authorized {
                Viewfinder(
                    camera: camera,
                    onOpenStyle: openStyleSheet,
                    onOpenReview: { showReview = true },
                    onOpenSettings: { showSettingsSheet = true }
                )
                .transition(.opacity)
            } else {
                PermissionView(camera: camera)
                    .transition(.opacity)
            }

            if let toastMessage {
                VStack {
                    Spacer()
                    ToastView(message: toastMessage)
                        .padding(.horizontal, 24)
                        .padding(.bottom, 224)
                }
                .allowsHitTesting(false)
                .transition(.move(edge: .bottom).combined(with: .opacity))
                .zIndex(5)
            }

            if showStyleSheet {
                StylePaletteSheet(camera: camera, onClose: closeStyleSheet)
                    .zIndex(10)
                    .transition(.opacity)
            }

            if showSettingsSheet {
                PhotoSettingsSheet(camera: camera, onClose: {
                    withAnimation(.spring(response: 0.38, dampingFraction: 0.88)) {
                        showSettingsSheet = false
                    }
                })
                .zIndex(12)
                .transition(.opacity)
            }

            if showReview, let photo = camera.lastCapture {
                PhotoReviewView(photo: photo, onDismiss: closeReview)
                    .zIndex(20)
                    .transition(.opacity.combined(with: .scale(scale: 1.02)))
            }
        }
        .preferredColorScheme(.dark)
        .onAppear {
            camera.prepare()
            if ProcessInfo.processInfo.arguments.contains("--demo-palette") {
                showStyleSheet = true
            }
        }
        .onDisappear {
            toastTask?.cancel()
        }
        .onChange(of: scenePhase) { _, phase in
            camera.handleScenePhase(phase)
        }
        .onChange(of: camera.statusMessage) { _, message in
            showToast(message)
        }
        .alert(
            "提示",
            isPresented: Binding(
                get: { camera.errorMessage != nil },
                set: { isPresented in
                    if !isPresented {
                        camera.errorMessage = nil
                    }
                }
            )
        ) {
            Button("好", role: .cancel) {
                camera.errorMessage = nil
            }
        } message: {
            Text(camera.errorMessage ?? "")
        }
    }

    private func openStyleSheet() {
        withAnimation(.spring(response: 0.42, dampingFraction: 0.86)) {
            showStyleSheet = true
        }
    }

    private func closeStyleSheet() {
        withAnimation(.spring(response: 0.38, dampingFraction: 0.88)) {
            showStyleSheet = false
        }
    }

    private func closeReview() {
        withAnimation(.easeOut(duration: 0.24)) {
            showReview = false
        }
    }

    private func showToast(_ message: String?) {
        guard let message, !message.isEmpty else { return }

        toastTask?.cancel()

        withAnimation(.spring(response: 0.38, dampingFraction: 0.86)) {
            toastMessage = message
        }

        toastTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 2_200_000_000)
            guard !Task.isCancelled else { return }

            withAnimation(.easeOut(duration: 0.24)) {
                toastMessage = nil
            }
            camera.clearStatusMessage()
        }
    }
}

private struct ToastView: View {
    let message: String

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "sparkles")
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(AppTheme.accent)

            Text(message)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.white)
                .lineLimit(2)
                .multilineTextAlignment(.leading)
        }
        .padding(.horizontal, 16)
        .frame(minHeight: 42)
        .glassEffect(.regular.tint(.black.opacity(0.34)), in: .capsule)
        .shadow(color: .black.opacity(0.25), radius: 16, y: 8)
    }
}
