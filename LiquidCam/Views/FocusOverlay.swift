import SwiftUI

struct FocusOverlay: View {
    let indicator: FocusIndicator?
    let viewportSize: CGSize

    var body: some View {
        if let indicator {
            FocusSquare(locked: indicator.locked)
                .frame(width: 76, height: 76)
                .position(
                    x: min(max(indicator.point.x, 38), max(38, viewportSize.width - 38)),
                    y: min(max(indicator.point.y, 38), max(38, viewportSize.height - 38))
                )
                .transition(.scale(scale: 1.25).combined(with: .opacity))
                .ignoresSafeArea()
        }
        .allowsHitTesting(false)
        .animation(.spring(response: 0.28, dampingFraction: 0.78), value: indicator)
    }
}

private struct FocusSquare: View {
    let locked: Bool

    var body: some View {
        ZStack {
            FocusCorners()
                .stroke(
                    AppTheme.accent,
                    style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round)
                )
                .shadow(color: .black.opacity(0.35), radius: 2, y: 1)

            if locked {
                Image(systemName: "lock.fill")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(.white)
                    .padding(5)
                    .background(AppTheme.accent, in: Circle())
                    .offset(y: 44)
                    .transition(.scale.combined(with: .opacity))
            }
        }
        .scaleEffect(locked ? 0.92 : 1)
        .animation(.spring(response: 0.25, dampingFraction: 0.8), value: locked)
    }
}

private struct FocusCorners: Shape {
    var length: CGFloat = 20

    func path(in rect: CGRect) -> Path {
        let inset = rect.insetBy(dx: 1, dy: 1)
        let arm = min(length, inset.width / 2)
        var path = Path()

        path.move(to: CGPoint(x: inset.minX, y: inset.minY + arm))
        path.addLine(to: CGPoint(x: inset.minX, y: inset.minY))
        path.addLine(to: CGPoint(x: inset.minX + arm, y: inset.minY))

        path.move(to: CGPoint(x: inset.maxX - arm, y: inset.minY))
        path.addLine(to: CGPoint(x: inset.maxX, y: inset.minY))
        path.addLine(to: CGPoint(x: inset.maxX, y: inset.minY + arm))

        path.move(to: CGPoint(x: inset.maxX, y: inset.maxY - arm))
        path.addLine(to: CGPoint(x: inset.maxX, y: inset.maxY))
        path.addLine(to: CGPoint(x: inset.maxX - arm, y: inset.maxY))

        path.move(to: CGPoint(x: inset.minX + arm, y: inset.maxY))
        path.addLine(to: CGPoint(x: inset.minX, y: inset.maxY))
        path.addLine(to: CGPoint(x: inset.minX, y: inset.maxY - arm))

        return path
    }
}
