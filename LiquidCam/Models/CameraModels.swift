import AVFoundation
import SwiftUI
import UIKit

enum CaptureMode: String, CaseIterable, Identifiable {
    case photo
    case dual

    var id: String { rawValue }

    var title: String {
        switch self {
        case .photo: return "照片"
        case .dual: return "双摄同拍"
        }
    }
}

enum CameraPosition: String {
    case back
    case front

    var title: String {
        switch self {
        case .back: return "后置"
        case .front: return "前置"
        }
    }
}

enum PiPCorner: String, CaseIterable {
    case topLeading
    case topTrailing
    case bottomLeading
    case bottomTrailing
}

enum FlashSetting: String, CaseIterable {
    case off
    case auto
    case on

    var title: String {
        switch self {
        case .off: return "关闭"
        case .auto: return "自动"
        case .on: return "开启"
        }
    }

    var symbolName: String {
        switch self {
        case .off: return "bolt.slash.fill"
        case .auto: return "bolt.badge.automatic.fill"
        case .on: return "bolt.fill"
        }
    }
}

struct PhotoStyle: Equatable {
    var name: String
    var temperature: Double
    var tone: Double
    var intensity: Double
    var saturation: Double

    static let natural = PhotoStyle(
        name: "自然",
        temperature: 0,
        tone: 0,
        intensity: 0.75,
        saturation: 1.0
    )

    var displayName: String {
        saturation < 0.2 ? "黑白" : name
    }

    var isMonochrome: Bool {
        saturation < 0.2
    }

    func matches(_ preset: StylePreset) -> Bool {
        abs(temperature - preset.style.temperature) < 0.02
            && abs(tone - preset.style.tone) < 0.02
            && abs(saturation - preset.style.saturation) < 0.02
    }
}

enum StylePreset: String, CaseIterable, Identifiable {
    case vivid
    case natural
    case warm
    case cool
    case soft
    case film
    case noir

    var id: String { rawValue }

    var title: String {
        switch self {
        case .vivid: return "鲜明"
        case .natural: return "自然"
        case .warm: return "暖阳"
        case .cool: return "清透"
        case .soft: return "柔和"
        case .film: return "胶片"
        case .noir: return "黑白"
        }
    }

    var style: PhotoStyle {
        switch self {
        case .vivid:
            return PhotoStyle(name: "鲜明", temperature: 0.28, tone: 0.38, intensity: 0.82, saturation: 1.22)
        case .natural:
            return .natural
        case .warm:
            return PhotoStyle(name: "暖阳", temperature: 0.62, tone: 0.12, intensity: 0.78, saturation: 1.08)
        case .cool:
            return PhotoStyle(name: "清透", temperature: -0.58, tone: 0.18, intensity: 0.75, saturation: 1.05)
        case .soft:
            return PhotoStyle(name: "柔和", temperature: -0.08, tone: -0.55, intensity: 0.72, saturation: 0.86)
        case .film:
            return PhotoStyle(name: "胶片", temperature: 0.32, tone: -0.32, intensity: 0.80, saturation: 0.90)
        case .noir:
            return PhotoStyle(name: "黑白", temperature: 0, tone: 0.30, intensity: 0.82, saturation: 0.0)
        }
    }

    var swatchColors: [Color] {
        switch self {
        case .vivid:
            return [.rgb(1.00, 0.72, 0.30), .rgb(0.98, 0.36, 0.42), .rgb(0.18, 0.64, 0.96)]
        case .natural:
            return [.rgb(0.96, 0.90, 0.80), .rgb(0.74, 0.86, 0.94), .rgb(0.54, 0.68, 0.58)]
        case .warm:
            return [.rgb(1.00, 0.82, 0.42), .rgb(1.00, 0.50, 0.26), .rgb(0.82, 0.28, 0.22)]
        case .cool:
            return [.rgb(0.62, 0.94, 0.95), .rgb(0.26, 0.66, 0.98), .rgb(0.30, 0.42, 0.92)]
        case .soft:
            return [.rgb(0.94, 0.86, 0.96), .rgb(0.96, 0.72, 0.78), .rgb(0.76, 0.82, 0.92)]
        case .film:
            return [.rgb(0.72, 0.64, 0.38), .rgb(0.92, 0.58, 0.28), .rgb(0.20, 0.48, 0.44)]
        case .noir:
            return [.rgb(0.08, 0.08, 0.09), .rgb(0.42, 0.42, 0.45), .rgb(0.88, 0.88, 0.90)]
        }
    }
}

struct CapturedPhoto: Identifiable {
    let id: UUID
    let image: UIImage
    let primaryOriginal: UIImage
    let secondaryOriginal: UIImage?
    let styleName: String
    let formatName: String
    let qualityLabel: String
    let lensLabel: String
    let zoomLabel: String
    let mode: CaptureMode
    let createdAt: Date
    var savedToAlbum: Bool
}

enum CameraLens: String, CaseIterable, Identifiable {
    case ultraWide
    case wide
    case telephoto

    var id: String { rawValue }

    var deviceType: AVCaptureDevice.DeviceType {
        switch self {
        case .ultraWide: return .builtInUltraWideCamera
        case .wide: return .builtInWideAngleCamera
        case .telephoto: return .builtInTelephotoCamera
        }
    }
}

struct LensOption: Identifiable, Equatable {
    let lens: CameraLens
    let label: String
    let baseZoom: CGFloat

    var id: String { lens.rawValue }
}

enum CaptureFormat: String, CaseIterable, Identifiable {
    case heif
    case jpeg

    var id: String { rawValue }

    var title: String {
        switch self {
        case .heif: return "HEIF"
        case .jpeg: return "JPEG"
        }
    }

    var subtitle: String {
        switch self {
        case .heif: return "高效压缩"
        case .jpeg: return "兼容性最好"
        }
    }

    var codec: AVVideoCodecType {
        switch self {
        case .heif: return .hevc
        case .jpeg: return .jpeg
        }
    }

    var uniformTypeIdentifier: String {
        switch self {
        case .heif: return "public.heic"
        case .jpeg: return "public.jpeg"
        }
    }
}

enum CaptureQuality: String, CaseIterable, Identifiable {
    case standard
    case high
    case maximum

    var id: String { rawValue }

    var targetDimensions: CMVideoDimensions {
        switch self {
        case .standard: return CMVideoDimensions(width: 4032, height: 3024)
        case .high: return CMVideoDimensions(width: 5712, height: 4284)
        case .maximum: return CMVideoDimensions(width: 8064, height: 6048)
        }
    }

    var title: String {
        switch self {
        case .standard: return "标准"
        case .high: return "高画质"
        case .maximum: return "最高"
        }
    }
}

struct QualityOption: Identifiable, Equatable {
    let quality: CaptureQuality
    let dimensions: CMVideoDimensions

    var id: String { quality.rawValue }

    var label: String {
        let megapixels = Double(dimensions.width) * Double(dimensions.height) / 1_000_000
        return "\(Int(megapixels.rounded()))MP"
    }
}

struct FocusIndicator: Equatable, Identifiable {
    let id: UUID
    let point: CGPoint
    let locked: Bool
}
