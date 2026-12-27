import UIKit

enum PhotoCompositor {
    static func compose(
        primary: UIImage,
        secondary: UIImage,
        corner: PiPCorner
    ) -> UIImage {
        let base = primary.normalizedUp()
        let overlay = secondary.normalizedUp()
        let canvasSize = base.size

        guard canvasSize.width > 0, canvasSize.height > 0 else {
            return base
        }

        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true

        let renderer = UIGraphicsImageRenderer(size: canvasSize, format: format)
        return renderer.image { context in
            base.draw(in: CGRect(origin: .zero, size: canvasSize))

            let pipWidth = canvasSize.width * 0.265
            let pipHeight = pipWidth * 4.0 / 3.0
            let margin = canvasSize.width * 0.035
            let origin: CGPoint

            switch corner {
            case .topLeading:
                origin = CGPoint(x: margin, y: margin)
            case .topTrailing:
                origin = CGPoint(x: canvasSize.width - margin - pipWidth, y: margin)
            case .bottomLeading:
                origin = CGPoint(x: margin, y: canvasSize.height - margin - pipHeight)
            case .bottomTrailing:
                origin = CGPoint(
                    x: canvasSize.width - margin - pipWidth,
                    y: canvasSize.height - margin - pipHeight
                )
            }

            let pipRect = CGRect(origin: origin, size: CGSize(width: pipWidth, height: pipHeight))
            let cornerRadius = pipWidth * 0.19
            let pipPath = UIBezierPath(roundedRect: pipRect, cornerRadius: cornerRadius)

            context.cgContext.saveGState()
            pipPath.addClip()

            let drawSize = overlay.size.aspectFillSize(fitting: pipRect.size)
            let drawRect = CGRect(
                x: pipRect.midX - drawSize.width / 2,
                y: pipRect.midY - drawSize.height / 2,
                width: drawSize.width,
                height: drawSize.height
            )
            overlay.draw(in: drawRect)

            let shade = UIColor.black.withAlphaComponent(0.12)
            shade.setFill()
            UIRectFillUsingBlendMode(pipRect, .normal)

            context.cgContext.restoreGState()

            let borderWidth = max(2.5, canvasSize.width * 0.007)
            let borderRect = pipRect.insetBy(dx: borderWidth / 2, dy: borderWidth / 2)
            let borderPath = UIBezierPath(
                roundedRect: borderRect,
                cornerRadius: max(0, cornerRadius - borderWidth / 2)
            )
            borderPath.lineWidth = borderWidth
            UIColor.white.withAlphaComponent(0.94).setStroke()
            borderPath.stroke()
        }
    }
}

extension UIImage {
    func normalizedUp() -> UIImage {
        guard imageOrientation != .up || scale != 1 else {
            return self
        }

        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true

        let renderer = UIGraphicsImageRenderer(size: size, format: format)
        return renderer.image { _ in
            draw(in: CGRect(origin: .zero, size: size))
        }
    }
}

extension CGSize {
    func aspectFillSize(fitting target: CGSize) -> CGSize {
        guard width > 0, height > 0, target.width > 0, target.height > 0 else {
            return target
        }

        let scale = max(target.width / width, target.height / height)
        return CGSize(width: width * scale, height: height * scale)
    }
}

