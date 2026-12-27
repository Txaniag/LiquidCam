import CoreImage
import UIKit

enum StyleRenderer {
    private static let context = CIContext(options: nil)

    static func render(image: UIImage, style: PhotoStyle) -> UIImage {
        guard style.intensity > 0.001 else {
            return image.normalizedUp()
        }

        let normalized = image.normalizedUp()
        guard let input = CIImage(image: normalized) else {
            return normalized
        }

        let intensity = CGFloat(min(max(style.intensity, 0), 1))
        let temperature = CGFloat(min(max(style.temperature, -1), 1))
        let tone = CGFloat(min(max(style.tone, -1), 1))
        var output = input

        if abs(temperature) > 0.001, let temperatureFilter = CIFilter(name: "CITemperatureAndTint") {
            let neutral = CIVector(x: 6500, y: 0)
            let target = CIVector(
                x: 6500 + temperature * 1900 * intensity,
                y: 0
            )
            temperatureFilter.setValue(output, forKey: kCIInputImageKey)
            temperatureFilter.setValue(neutral, forKey: "inputNeutral")
            temperatureFilter.setValue(target, forKey: "inputTargetNeutral")
            if let filtered = temperatureFilter.outputImage {
                output = filtered
            }
        }

        if let controls = CIFilter(name: "CIColorControls") {
            let saturationBase = max(0, style.saturation)
            let saturationBoost = 1 + Double(tone) * 0.08 * Double(intensity)
            let saturation = max(0, min(1.6, saturationBase * saturationBoost))
            let contrast = max(0.72, min(1.36, 1 + Double(tone) * 0.24 * Double(intensity)))
            let brightness = max(-0.14, min(0.16, -Double(tone) * 0.03 * Double(intensity)))

            controls.setValue(output, forKey: kCIInputImageKey)
            controls.setValue(saturation, forKey: kCIInputSaturationKey)
            controls.setValue(contrast, forKey: kCIInputContrastKey)
            controls.setValue(brightness, forKey: kCIInputBrightnessKey)
            if let filtered = controls.outputImage {
                output = filtered
            }
        }

        if tone < -0.001, let exposure = CIFilter(name: "CIExposureAdjust") {
            exposure.setValue(output, forKey: kCIInputImageKey)
            exposure.setValue(-Double(tone) * 0.12 * Double(intensity), forKey: kCIInputEVKey)
            if let filtered = exposure.outputImage {
                output = filtered
            }
        }

        if tone > 0.001, let vignette = CIFilter(name: "CIVignette") {
            vignette.setValue(output, forKey: kCIInputImageKey)
            vignette.setValue(Double(tone) * 0.55 * Double(intensity), forKey: kCIInputIntensityKey)
            vignette.setValue(1.7, forKey: kCIInputRadiusKey)
            if let filtered = vignette.outputImage {
                output = filtered
            }
        }

        let extent = input.extent
        guard let cgImage = context.createCGImage(output, from: extent) else {
            return normalized
        }

        return UIImage(cgImage: cgImage, scale: 1, orientation: .up)
    }
}

