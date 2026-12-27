import AVFoundation
import SwiftUI

struct PiPWindow: View {
    @ObservedObject var camera: CameraEngine
    let layer: AVCaptureVideoPreviewLayer
    let pipPosition: CameraPosition

    @GestureState private var dragTranslation: CGSize = .zero

    private let pipSize = CGSize(width: 108, height: 144)
    private let horizontalInset: CGFloat = 16
    private let topInset: CGFloat = 112
    private let bottomInset: CGFloat = 250

    var body: some View {
        GeometryReader { proxy in
            let base = baseCenter(in: proxy.size)
            let current = CGPoint(
                x: base.x + dragTranslation.width,
                y: base.y + dragTranslation.height
            )

            PiPContent(layer: layer, position: pipPosition)
                .frame(width: pipSize.width, height: pipSize.height)
                .position(current)
                .gesture(
                    DragGesture(minimumDistance: 2)
                        .updating($dragTranslation) { value, state, _ in
                            state = value.translation
                        }
                        .onEnded { value in
                            let proposed = CGPoint(
                                x: base.x + value.translation.width,
                                y: base.y + value.translation.height
                            )
                            let corner = nearestCorner(to: proposed, in: proxy.size)
                            withAnimation(.spring(response: 0.38, dampingFraction: 0.82)) {
                                camera.movePiP(to: corner)
                            }
                        }
                )
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(pipPosition.title)摄像头小窗，可拖动到四个角")
                .accessibilityHint("松手后吸附到最近的角落")
                .accessibilityAddTraits(.isButton)
        }
    }

    private func baseCenter(in size: CGSize) -> CGPoint {
        let leftX = horizontalInset + pipSize.width / 2
        let rightX = size.width - horizontalInset - pipSize.width / 2
        let topY = topInset + pipSize.height / 2
        let bottomY = max(topY, size.height - bottomInset - pipSize.height / 2)

        switch camera.pipCorner {
        case .topLeading:
            return CGPoint(x: leftX, y: topY)
        case .topTrailing:
            return CGPoint(x: rightX, y: topY)
        case .bottomLeading:
            return CGPoint(x: leftX, y: bottomY)
        case .bottomTrailing:
            return CGPoint(x: rightX, y: bottomY)
        }
    }

    private func nearestCorner(to point: CGPoint, in size: CGSize) -> PiPCorner {
        let isLeft = point.x < size.width / 2
        let isTop = point.y < size.height / 2

        switch (isTop, isLeft) {
        case (true, true):
            return .topLeading
        case (true, false):
            return .topTrailing
        case (false, true):
            return .bottomLeading
        case (false, false):
            return .bottomTrailing
        }
    }
}

private struct PiPContent: View {
    let layer: AVCaptureVideoPreviewLayer
    let position: CameraPosition

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            PreviewLayerView(layer: layer, cornerRadius: 24)

            LinearGradient(
                colors: [.white.opacity(0.16), .clear, .black.opacity(0.30)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .allowsHitTesting(false)

            HStack(spacing: 4) {
                Image(systemName: position == .front ? "person.fill" : "camera.fill")
                    .font(.system(size: 9, weight: .bold))
                Text(position.title)
                    .font(.system(size: 10, weight: .bold))
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 8)
            .frame(height: 22)
            .background(.black.opacity(0.38), in: Capsule())
            .padding(8)
        }
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .strokeBorder(.white.opacity(0.90), lineWidth: 2)
        }
        .shadow(color: .black.opacity(0.38), radius: 18, y: 8)
    }
}
