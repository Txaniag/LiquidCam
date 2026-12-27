import SwiftUI

@main
struct LiquidCamApp: App {
    @StateObject private var camera = CameraEngine()

    var body: some Scene {
        WindowGroup {
            CameraScreen(camera: camera)
        }
    }
}

