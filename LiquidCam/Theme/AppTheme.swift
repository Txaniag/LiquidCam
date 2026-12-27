import SwiftUI

enum AppTheme {
    static let accent = Color(red: 1.0, green: 0.84, blue: 0.25)
    static let liveGreen = Color(red: 0.30, green: 0.90, blue: 0.52)
    static let textSecondary = Color.white.opacity(0.68)
    static let hairline = Color.white.opacity(0.20)
}

extension Color {
    static func rgb(_ red: Double, _ green: Double, _ blue: Double, opacity: Double = 1) -> Color {
        Color(red: red, green: green, blue: blue, opacity: opacity)
    }
}

