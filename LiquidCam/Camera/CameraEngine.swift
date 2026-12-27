import AVFoundation
import Combine
import Photos
import SwiftUI
import UIKit

enum CameraEngineError: LocalizedError {
    case cameraUnavailable
    case multiCamUnsupported
    case configurationFailed(String)
    case photoDataUnavailable
    case missingCaptureOutput
    case captureIncomplete

    var errorDescription: String? {
        switch self {
        case .cameraUnavailable:
            return "未找到可用摄像头，请在 iPhone 真机上运行。"
        case .multiCamUnsupported:
            return "此设备不支持前后双摄同拍。"
        case .configurationFailed(let message):
            return "相机配置失败：\(message)"
        case .photoDataUnavailable:
            return "无法读取拍摄数据，请重试。"
        case .missingCaptureOutput:
            return "相机输出尚未就绪，请稍候再试。"
        case .captureIncomplete:
            return "拍摄未完成，请重试。"
        }
    }
}

private final class PendingCapture {
    let id = UUID()
    let mode: CaptureMode
    let primaryPosition: CameraPosition
    let style: PhotoStyle
    let pipCorner: PiPCorner
    let flash: FlashSetting
    let format: CaptureFormat
    let quality: CaptureQuality
    let lensLabel: String
    let zoomLabel: String
    let expectedCount: Int
    var primaryImage: UIImage?
    var secondaryImage: UIImage?
    var receivedCount = 0

    init(
        mode: CaptureMode,
        primaryPosition: CameraPosition,
        style: PhotoStyle,
        pipCorner: PiPCorner,
        flash: FlashSetting,
        format: CaptureFormat,
        quality: CaptureQuality,
        lensLabel: String,
        zoomLabel: String
    ) {
        self.mode = mode
        self.primaryPosition = primaryPosition
        self.style = style
        self.pipCorner = pipCorner
        self.flash = flash
        self.format = format
        self.quality = quality
        self.lensLabel = lensLabel
        self.zoomLabel = zoomLabel
        self.expectedCount = mode == .dual ? 2 : 1
    }
}

final class CameraEngine: NSObject, ObservableObject {
    @Published private(set) var authorizationStatus: AVAuthorizationStatus
    @Published private(set) var captureMode: CaptureMode = .photo
    @Published private(set) var singlePosition: CameraPosition = .back
    @Published private(set) var primaryPosition: CameraPosition = .back
    @Published private(set) var pipCorner: PiPCorner = .topLeading
    @Published var flash: FlashSetting = .off
    @Published var style: PhotoStyle = .natural
    @Published private(set) var lastCapture: CapturedPhoto?
    @Published private(set) var isConfiguring = false
    @Published private(set) var isSessionRunning = false
    @Published private(set) var isCapturing = false
    @Published private(set) var backPreviewLayer: AVCaptureVideoPreviewLayer?
    @Published private(set) var frontPreviewLayer: AVCaptureVideoPreviewLayer?
    @Published private(set) var shutterFlashToken = 0
    @Published private(set) var statusMessage: String?
    @Published var errorMessage: String?
    @Published private(set) var isMultiCamSupported = AVCaptureMultiCamSession.isMultiCamSupported
    @Published private(set) var availableLenses: [LensOption] = []
    @Published private(set) var selectedLens: CameraLens = .wide
    @Published private(set) var qualityOptions: [QualityOption] = []
    @Published private(set) var selectedQuality: CaptureQuality = .standard
    @Published var captureFormat: CaptureFormat = .heif
    @Published private(set) var zoomFactor: CGFloat = 1
    @Published private(set) var focusIndicator: FocusIndicator?
    @Published private(set) var focusMode: AVCaptureDevice.FocusMode = .continuousAutoFocus

    var zoomDisplayLabel: String {
        if zoomFactor < 1.05 {
            return String(format: "%.1fx", zoomFactor)
        }
        return "\(Int(zoomFactor.rounded()))x"
    }

    var selectedQualityOption: QualityOption? {
        qualityOptions.first { $0.quality == selectedQuality }
    }

    var selectedLensLabel: String {
        availableLenses.first { $0.lens == selectedLens }?.label ?? "1x"
    }

    private let sessionQueue = DispatchQueue(label: "com.txaniag.liquidcam.session")
    private let photoQueue = DispatchQueue(label: "com.txaniag.liquidcam.photo", qos: .userInitiated)
    private let captureLock = NSLock()

    private var session: AVCaptureSession?
    private var backInput: AVCaptureDeviceInput?
    private var frontInput: AVCaptureDeviceInput?
    private var backPhotoOutput: AVCapturePhotoOutput?
    private var frontPhotoOutput: AVCapturePhotoOutput?
    private var singlePhotoOutput: AVCapturePhotoOutput?
    private var pendingCapture: PendingCapture?
    private var observers: [NSObjectProtocol] = []
    private var activePreviewLayer: AVCaptureVideoPreviewLayer?

    private struct DualSetupResult {
        let backInput: AVCaptureDeviceInput
        let frontInput: AVCaptureDeviceInput
        let backPhoto: AVCapturePhotoOutput
        let frontPhoto: AVCapturePhotoOutput
        let backPreview: AVCaptureVideoPreviewLayer
        let frontPreview: AVCaptureVideoPreviewLayer
    }

    private struct SingleSetupResult {
        let input: AVCaptureDeviceInput
        let photo: AVCapturePhotoOutput
        let preview: AVCaptureVideoPreviewLayer
    }

    override init() {
        authorizationStatus = AVCaptureDevice.authorizationStatus(for: .video)
        super.init()
        installObservers()
    }

    deinit {
        observers.forEach { NotificationCenter.default.removeObserver($0) }
    }

    var mainPosition: CameraPosition {
        captureMode == .dual ? primaryPosition : singlePosition
    }

    var pipPosition: CameraPosition? {
        guard captureMode == .dual else { return nil }
        return primaryPosition == .back ? .front : .back
    }

    var statusTitle: String {
        switch captureMode {
        case .dual:
            return "双摄同拍"
        case .photo:
            return singlePosition == .back ? "后置" : "前置"
        }
    }

    var canUseFlash: Bool {
        captureMode == .dual || singlePosition == .back
    }

    func prepare() {
        refreshAuthorization(requestIfNeeded: true)
    }

    func refreshAuthorization(requestIfNeeded: Bool = false) {
        let status = AVCaptureDevice.authorizationStatus(for: .video)
        authorizationStatus = status

        switch status {
        case .authorized:
            if session == nil && !isConfiguring {
                reconfigure()
            }
        case .notDetermined:
            guard requestIfNeeded else { return }
            AVCaptureDevice.requestAccess(for: .video) { [weak self] granted in
                DispatchQueue.main.async {
                    guard let self else { return }
                    self.authorizationStatus = granted ? .authorized : .denied
                    if granted {
                        self.reconfigure()
                    }
                }
            }
        case .denied, .restricted:
            break
        @unknown default:
            break
        }
    }

    func handleScenePhase(_ phase: ScenePhase) {
        switch phase {
        case .active:
            let status = AVCaptureDevice.authorizationStatus(for: .video)
            authorizationStatus = status
            if status == .authorized {
                guard !isConfiguring else { return }
                if session == nil {
                    reconfigure()
                } else {
                    startExistingSession()
                }
            }
        case .background:
            stopSession()
        case .inactive:
            break
        @unknown default:
            break
        }
    }

    func setCaptureMode(_ mode: CaptureMode) {
        guard mode != captureMode, !isConfiguring, !isCapturing else { return }
        if mode == .dual && !isMultiCamSupported {
            errorMessage = CameraEngineError.multiCamUnsupported.localizedDescription
            return
        }

        captureMode = mode
        reconfigure()
    }

    func swapCameras() {
        guard !isConfiguring, !isCapturing else { return }

        if captureMode == .dual {
            primaryPosition = primaryPosition == .back ? .front : .back
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
        } else {
            singlePosition = singlePosition == .back ? .front : .back
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            reconfigure()
        }
    }

    func cycleFlash() {
        guard canUseFlash else { return }

        switch flash {
        case .off:
            flash = .auto
        case .auto:
            flash = .on
        case .on:
            flash = .off
        }
        UISelectionFeedbackGenerator().selectionChanged()
    }

    func movePiP(to corner: PiPCorner) {
        guard captureMode == .dual, pipCorner != corner else { return }
        pipCorner = corner
        UISelectionFeedbackGenerator().selectionChanged()
    }

    func applyStylePreset(_ preset: StylePreset) {
        style = preset.style
        UISelectionFeedbackGenerator().selectionChanged()
    }

    func updatePalette(temperature: Double, tone: Double) {
        var updated = style
        updated.temperature = min(max(temperature, -1), 1)
        updated.tone = min(max(tone, -1), 1)
        if updated.saturation < 0.2 {
            updated.saturation = 1.0
        }
        updated.name = "自定义"
        style = updated
    }

    func setStyleIntensity(_ intensity: Double) {
        var updated = style
        updated.intensity = min(max(intensity, 0), 1)
        style = updated
    }

    func resetStyle() {
        style = .natural
        UISelectionFeedbackGenerator().selectionChanged()
    }

    func clearStatusMessage() {
        statusMessage = nil
    }

    func focus(atPreviewPoint point: CGPoint, previewSize: CGSize) {
        guard previewSize.width > 0, previewSize.height > 0 else { return }
        guard let devicePoint = previewPointToDevicePoint(point, previewSize: previewSize) else {
            return
        }
        focusOnDevicePoint(devicePoint, previewSize: previewSize)
    }

    private func focusOnDevicePoint(_ devicePoint: CGPoint, previewSize: CGSize) {
        guard captureMode == .photo, !isConfiguring else { return }

        sessionQueue.async { [weak self] in
            guard let self,
                  let device = self.backInput?.device,
                  device.isFocusPointOfInterestSupported else {
                return
            }

            do {
                try device.lockForConfiguration()
                if device.isFocusModeSupported(.autoFocus) {
                    device.focusMode = .autoFocus
                }
                device.focusPointOfInterest = devicePoint

                if device.isExposurePointOfInterestSupported {
                    device.exposurePointOfInterest = devicePoint
                    if device.isExposureModeSupported(.autoExposure) {
                        device.exposureMode = .autoExposure
                    }
                }
                device.unlockForConfiguration()

                DispatchQueue.main.async {
                    self.focusMode = .autoFocus
                    self.showFocusIndicator(
                        FocusIndicator(
                            id: UUID(),
                            point: self.indicatorPoint(for: devicePoint, previewSize: previewSize),
                            locked: false
                        )
                    )
                }
            } catch {
                return
            }
        }
    }

    func lockFocus() {
        guard captureMode == .photo else { return }

        sessionQueue.async { [weak self] in
            guard let self, let device = self.backInput?.device else { return }

            do {
                try device.lockForConfiguration()
                if device.isFocusModeSupported(.locked) {
                    device.focusMode = .locked
                }
                if device.isExposureModeSupported(.locked) {
                    device.exposureMode = .locked
                }
                device.unlockForConfiguration()

                DispatchQueue.main.async {
                    self.focusMode = .locked
                    if let current = self.focusIndicator {
                        self.showFocusIndicator(
                            FocusIndicator(id: current.id, point: current.point, locked: true)
                        )
                    }
                }
            } catch {
                return
            }
        }
    }

    func setLens(_ lens: CameraLens) {
        guard captureMode == .photo,
              !isConfiguring,
              !isCapturing,
              selectedLens != lens,
              availableLenses.contains(where: { $0.lens == lens }) else {
            return
        }

        selectedLens = lens
        zoomFactor = 1
        UISelectionFeedbackGenerator().selectionChanged()
        reconfigure()
    }

    func setZoom(_ requested: CGFloat) {
        guard captureMode == .photo, !isConfiguring, let device = backInput?.device else { return }
        let value = min(max(requested, 1), min(device.maxAvailableVideoZoomFactor, 10))
        zoomFactor = value

        sessionQueue.async { [weak self] in
            guard let self, let device = self.backInput?.device else { return }
            do {
                try device.lockForConfiguration()
                device.videoZoomFactor = value
                device.unlockForConfiguration()
            } catch {
                return
            }
        }
    }

    func stepZoom() {
        let steps: [CGFloat] = [1, 2, 3, 5, 10]
        let next = steps.first { $0 > zoomFactor + 0.2 } ?? 1
        setZoom(next)
        UISelectionFeedbackGenerator().selectionChanged()
    }

    func setQuality(_ quality: CaptureQuality) {
        guard quality != selectedQuality else { return }
        selectedQuality = quality
        applyQualityToActiveOutput()
    }

    func setCaptureFormat(_ format: CaptureFormat) {
        guard format != captureFormat else { return }
        guard captureFormatAvailable(format) else {
            errorMessage = "当前设备不支持 \(format.title)"
            return
        }
        captureFormat = format
    }

    func capturePhoto() {
        guard !isCapturing, !isConfiguring else { return }
        guard isSessionRunning else {
            errorMessage = "相机尚未就绪，请稍候再试。"
            return
        }

        let mode = captureMode
        let primary = mainPosition
        let pending = PendingCapture(
            mode: mode,
            primaryPosition: primary,
            style: style,
            pipCorner: pipCorner,
            flash: flash,
            format: captureFormat,
            quality: selectedQuality,
            lensLabel: mode == .dual ? "广角" : selectedLensLabel,
            zoomLabel: zoomDisplayLabel
        )

        captureLock.lock()
        pendingCapture = pending
        captureLock.unlock()

        isCapturing = true
        shutterFlashToken += 1
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()

        let flashSnapshot = flash

        sessionQueue.async { [weak self] in
            guard let self else { return }

            if mode == .dual {
                guard let backOutput = self.backPhotoOutput,
                      let frontOutput = self.frontPhotoOutput else {
                    self.finishCaptureFailure(CameraEngineError.missingCaptureOutput)
                    return
                }

                let backSettings = self.makePhotoSettings(for: backOutput)
                self.applyFlash(
                    flashSnapshot,
                    to: backSettings,
                    output: backOutput
                )
                let frontSettings = self.makePhotoSettings(for: frontOutput)

                backOutput.capturePhoto(with: backSettings, delegate: self)
                frontOutput.capturePhoto(with: frontSettings, delegate: self)
            } else {
                guard let output = self.singlePhotoOutput else {
                    self.finishCaptureFailure(CameraEngineError.missingCaptureOutput)
                    return
                }

                let settings = self.makePhotoSettings(for: output)
                self.applyFlash(
                    flashSnapshot,
                    to: settings,
                    output: output
                )
                output.capturePhoto(with: settings, delegate: self)
            }
        }
    }

    private func makePhotoSettings(for output: AVCapturePhotoOutput) -> AVCapturePhotoSettings {
        if captureFormat == .heif,
           output.availablePhotoFileTypes.contains(.heic),
           output.availablePhotoCodecTypes.contains(.hevc) {
            return AVCapturePhotoSettings(
                format: [
                    AVVideoCodecKey: AVVideoCodecType.hevc,
                    AVVideoCompressionPropertiesKey: [
                        AVVideoQualityKey: selectedQuality == .maximum ? 1.0 : 0.92
                    ]
                ]
            )
        }

        return AVCapturePhotoSettings(
            format: [
                AVVideoCodecKey: AVVideoCodecType.jpeg,
                AVVideoCompressionPropertiesKey: [
                    AVVideoQualityKey: 0.95
                ]
            ]
        )
    }

    private func applyQualityToActiveOutput() {
        let dimensions = selectedQualityOption?.dimensions ?? CaptureQuality.standard.targetDimensions

        sessionQueue.async { [weak self] in
            guard let self else { return }
            self.singlePhotoOutput?.maxPhotoDimensions = dimensions
            self.backPhotoOutput?.maxPhotoDimensions = dimensions
            self.frontPhotoOutput?.maxPhotoDimensions = dimensions
        }
    }

    private func captureFormatAvailable(_ format: CaptureFormat) -> Bool {
        guard let output = activePhotoOutput() else { return format == .jpeg }
        let fileType: AVFileType = format == .heif ? .heic : .jpeg
        return output.availablePhotoFileTypes.contains(fileType)
    }

    private func activePhotoOutput() -> AVCapturePhotoOutput? {
        if captureMode == .dual {
            return mainPosition == .back ? backPhotoOutput : frontPhotoOutput
        }
        return singlePhotoOutput
    }

    private func indicatorPoint(for devicePoint: CGPoint, previewSize: CGSize) -> CGPoint {
        guard previewSize.width > 0, previewSize.height > 0 else {
            return CGPoint(x: previewSize.width / 2, y: previewSize.height / 2)
        }

        if captureMode == .photo, let layer = activePreviewLayer {
            return layer.layerPoint(
                forCaptureDevicePointOfInterest: devicePoint
            )
        }

        return CGPoint(
            x: devicePoint.x * previewSize.width,
            y: devicePoint.y * previewSize.height
        )
    }

    private func previewPointToDevicePoint(_ point: CGPoint, previewSize: CGSize) -> CGPoint? {
        if captureMode == .photo, let layer = activePreviewLayer {
            let devicePoint = layer.captureDevicePointConverted(fromLayerPoint: point)
            return CGPoint(
                x: min(max(devicePoint.x, 0), 1),
                y: min(max(devicePoint.y, 0), 1)
            )
        }

        let x = min(max(point.x / previewSize.width, 0), 1)
        let y = min(max(point.y / previewSize.height, 0), 1)
        return CGPoint(x: x, y: y)
    }

    private func showFocusIndicator(_ indicator: FocusIndicator) {
        focusIndicator = indicator

        Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 1_600_000_000)
            guard let self,
                  self.focusIndicator?.id == indicator.id,
                  self.focusMode == .autoFocus else {
                return
            }
            withAnimation(.easeOut(duration: 0.22)) {
                self.focusIndicator = nil
            }
        }
    }

    private func applyFlash(
        _ flash: FlashSetting,
        to settings: AVCapturePhotoSettings,
        output: AVCapturePhotoOutput
    ) {
        let desiredMode: AVCaptureDevice.FlashMode
        switch flash {
        case .off:
            desiredMode = .off
        case .auto:
            desiredMode = .auto
        case .on:
            desiredMode = .on
        }

        guard output.supportedFlashModes.contains(desiredMode) else { return }
        settings.flashMode = desiredMode
    }

    private func installObservers() {
        let center = NotificationCenter.default

        observers.append(
            center.addObserver(
                forName: AVCaptureSession.runtimeErrorNotification,
                object: nil,
                queue: .main
            ) { [weak self] notification in
                guard let self,
                      let failedSession = notification.object as? AVCaptureSession,
                      failedSession === self.session else {
                    return
                }

                let error = notification.userInfo?[AVCaptureSessionErrorKey] as? Error
                self.isSessionRunning = false
                self.errorMessage = "相机运行异常：\(error?.localizedDescription ?? "请重试")"
                self.reconfigure()
            }
        )

        observers.append(
            center.addObserver(
                forName: AVCaptureSession.wasInterruptedNotification,
                object: nil,
                queue: .main
            ) { [weak self] notification in
                guard let self,
                      let interruptedSession = notification.object as? AVCaptureSession,
                      interruptedSession === self.session else {
                    return
                }

                self.isSessionRunning = false
                self.statusMessage = "相机暂时不可用"
            }
        )

        observers.append(
            center.addObserver(
                forName: AVCaptureSession.interruptionEndedNotification,
                object: nil,
                queue: .main
            ) { [weak self] notification in
                guard let self,
                      let endedSession = notification.object as? AVCaptureSession,
                      endedSession === self.session else {
                    return
                }

                self.reconfigure()
            }
        )
    }

    private func stopSession() {
        sessionQueue.async { [weak self] in
            guard let self, let session = self.session, session.isRunning else { return }
            session.stopRunning()
            DispatchQueue.main.async {
                self.isSessionRunning = false
            }
        }
    }

    private func startExistingSession() {
        sessionQueue.async { [weak self] in
            guard let self, let session = self.session, !session.isRunning else { return }
            session.startRunning()
            DispatchQueue.main.async {
                self.isSessionRunning = session.isRunning
            }
        }
    }

    private func reconfigure() {
        guard authorizationStatus == .authorized, !isConfiguring else { return }

        let mode = captureMode
        let single = singlePosition
        isConfiguring = true
        errorMessage = nil

        sessionQueue.async { [weak self] in
            self?.configureSession(mode: mode, singlePosition: single)
        }
    }

    private func configureSession(mode: CaptureMode, singlePosition: CameraPosition) {
        if let existing = session {
            if existing.isRunning {
                existing.stopRunning()
            }
            existing.beginConfiguration()
            existing.inputs.forEach { existing.removeInput($0) }
            existing.outputs.forEach { existing.removeOutput($0) }
            existing.commitConfiguration()
        }

        session = nil
        backInput = nil
        frontInput = nil
        backPhotoOutput = nil
        frontPhotoOutput = nil
        singlePhotoOutput = nil
        activePreviewLayer = nil

        let newSession: AVCaptureSession
        if mode == .dual {
            newSession = AVCaptureMultiCamSession()
        } else {
            newSession = AVCaptureSession()
        }

        newSession.beginConfiguration()

        var newBackLayer: AVCaptureVideoPreviewLayer?
        var newFrontLayer: AVCaptureVideoPreviewLayer?
        var newBackInput: AVCaptureDeviceInput?
        var newFrontInput: AVCaptureDeviceInput?
        var newBackPhoto: AVCapturePhotoOutput?
        var newFrontPhoto: AVCapturePhotoOutput?
        var newSinglePhoto: AVCapturePhotoOutput?

        do {
            if mode == .dual {
                let result = try configureDualSession(newSession)
                newBackLayer = result.backPreview
                newFrontLayer = result.frontPreview
                newBackInput = result.backInput
                newFrontInput = result.frontInput
                newBackPhoto = result.backPhoto
                newFrontPhoto = result.frontPhoto
            } else {
                let result = try configureSingleSession(newSession, position: singlePosition)
                newBackLayer = result.preview
                newSinglePhoto = result.photo
                if singlePosition == .back {
                    newBackInput = result.input
                } else {
                    newFrontInput = result.input
                }
            }
            newSession.commitConfiguration()
        } catch {
            newSession.commitConfiguration()
            let message = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
            DispatchQueue.main.async { [weak self] in
                self?.isConfiguring = false
                self?.isSessionRunning = false
                #if targetEnvironment(simulator)
                self?.errorMessage = nil
                #else
                self?.errorMessage = message
                #endif
            }
            return
        }

        session = newSession
        backInput = newBackInput
        frontInput = newFrontInput
        backPhotoOutput = newBackPhoto
        frontPhotoOutput = newFrontPhoto
        singlePhotoOutput = newSinglePhoto
        activePreviewLayer = newBackLayer

        let lensOptions = discoverBackLenses()
        if !lensOptions.contains(where: { $0.lens == selectedLens }) {
            selectedLens = .wide
        }
        let optionDimensions = qualityOptionsFor(singlePhotoOutput: newSinglePhoto, backOutput: newBackPhoto)
        if !optionDimensions.contains(where: { $0.quality == selectedQuality }) {
            selectedQuality = optionDimensions.last?.quality ?? .standard
        }
        newSinglePhoto?.maxPhotoDimensions = optionDimensions
            .first { $0.quality == selectedQuality }?
            .dimensions ?? CaptureQuality.standard.targetDimensions

        applyZoomOnQueue(to: selectedLens == .wide ? zoomFactor : 1, device: newBackInput?.device)

        newSession.startRunning()

        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.backPreviewLayer = newBackLayer
            self.frontPreviewLayer = newFrontLayer
            self.availableLenses = lensOptions
            self.qualityOptions = optionDimensions
            self.zoomFactor = self.selectedLens == .wide ? self.zoomFactor : 1
            self.isConfiguring = false
            self.isSessionRunning = newSession.isRunning
            self.statusMessage = nil
        }
    }

    private func discoverBackLenses() -> [LensOption] {
        let discovery = AVCaptureDevice.DiscoverySession(
            deviceTypes: [.builtInUltraWideCamera, .builtInWideAngleCamera, .builtInTelephotoCamera],
            mediaType: .video,
            position: .back
        )
        let types = Set(discovery.devices.map(\.deviceType))

        var options: [LensOption] = []
        if types.contains(.builtInUltraWideCamera) {
            options.append(LensOption(lens: .ultraWide, label: ".5", baseZoom: 1))
        }
        options.append(LensOption(lens: .wide, label: "1x", baseZoom: 1))
        if types.contains(.builtInTelephotoCamera) {
            options.append(LensOption(lens: .telephoto, label: "2x", baseZoom: 1))
        }
        return options
    }

    private func qualityOptionsFor(singlePhotoOutput: AVCapturePhotoOutput?, backOutput: AVCapturePhotoOutput?) -> [QualityOption] {
        guard let output = singlePhotoOutput ?? backOutput else {
            return [QualityOption(quality: .standard, dimensions: CaptureQuality.standard.targetDimensions)]
        }
        let supported = output.supportedMaxPhotoDimensions
        return CaptureQuality.allCases.compactMap { quality in
            if let match = supported.first(where: { $0.width == quality.targetDimensions.width && $0.height == quality.targetDimensions.height }) {
                return QualityOption(quality: quality, dimensions: match)
            }
            if quality == .standard, let fallback = supported.min(by: { $0.width < $1.width }) {
                return QualityOption(quality: quality, dimensions: fallback)
            }
            return nil
        }
    }

    private func applyZoomOnQueue(to factor: CGFloat, device: AVCaptureDevice?) {
        guard let device else { return }
        do {
            try device.lockForConfiguration()
            device.videoZoomFactor = min(max(factor, 1), min(device.maxAvailableVideoZoomFactor, 10))
            device.unlockForConfiguration()
        } catch {
            return
        }
    }

    private func configureDualSession(_ session: AVCaptureSession) throws -> DualSetupResult {
        guard let multiSession = session as? AVCaptureMultiCamSession else {
            throw CameraEngineError.configurationFailed("双摄会话不可用")
        }

        multiSession.sessionPreset = .inputPriority

        guard let backDevice = AVCaptureDevice.default(
            .builtInWideAngleCamera,
            for: .video,
            position: .back
        ), let frontDevice = AVCaptureDevice.default(
            .builtInWideAngleCamera,
            for: .video,
            position: .front
        ) else {
            throw CameraEngineError.cameraUnavailable
        }

        try selectMultiCamFormat(
            for: backDevice,
            preferredSizes: [(1920, 1080), (1280, 720), (3840, 2160)]
        )
        try selectMultiCamFormat(
            for: frontDevice,
            preferredSizes: [(1280, 720), (1920, 1080), (3840, 2160)]
        )

        let backInput = try AVCaptureDeviceInput(device: backDevice)
        let frontInput = try AVCaptureDeviceInput(device: frontDevice)

        guard multiSession.canAddInput(backInput) else {
            throw CameraEngineError.configurationFailed("无法添加后置摄像头")
        }
        multiSession.addInputWithNoConnections(backInput)

        guard multiSession.canAddInput(frontInput) else {
            throw CameraEngineError.configurationFailed("无法添加前置摄像头")
        }
        multiSession.addInputWithNoConnections(frontInput)

        let backPhoto = AVCapturePhotoOutput()
        backPhoto.maxPhotoQualityPrioritization = .quality
        let frontPhoto = AVCapturePhotoOutput()
        frontPhoto.maxPhotoQualityPrioritization = .quality

        guard multiSession.canAddOutput(backPhoto) else {
            throw CameraEngineError.configurationFailed("无法添加后置照片输出")
        }
        multiSession.addOutputWithNoConnections(backPhoto)

        guard multiSession.canAddOutput(frontPhoto) else {
            throw CameraEngineError.configurationFailed("无法添加前置照片输出")
        }
        multiSession.addOutputWithNoConnections(frontPhoto)

        guard let backPort = backInput.ports(
            for: .video,
            sourceDeviceType: backDevice.deviceType,
            sourceDevicePosition: .back
        ).first,
        let frontPort = frontInput.ports(
            for: .video,
            sourceDeviceType: frontDevice.deviceType,
            sourceDevicePosition: .front
        ).first else {
            throw CameraEngineError.configurationFailed("无法获取摄像头端口")
        }

        try addConnection(
            AVCaptureConnection(inputPorts: [backPort], output: backPhoto),
            to: multiSession,
            mirrored: false
        )
        try addConnection(
            AVCaptureConnection(inputPorts: [frontPort], output: frontPhoto),
            to: multiSession,
            mirrored: true
        )

        let backPreview = AVCaptureVideoPreviewLayer(sessionWithNoConnection: multiSession)
        backPreview.videoGravity = .resizeAspectFill
        let frontPreview = AVCaptureVideoPreviewLayer(sessionWithNoConnection: multiSession)
        frontPreview.videoGravity = .resizeAspectFill

        try addConnection(
            AVCaptureConnection(inputPort: backPort, videoPreviewLayer: backPreview),
            to: multiSession,
            mirrored: false
        )
        try addConnection(
            AVCaptureConnection(inputPort: frontPort, videoPreviewLayer: frontPreview),
            to: multiSession,
            mirrored: true
        )

        return DualSetupResult(
            backInput: backInput,
            frontInput: frontInput,
            backPhoto: backPhoto,
            frontPhoto: frontPhoto,
            backPreview: backPreview,
            frontPreview: frontPreview
        )
    }

    private func configureSingleSession(
        _ session: AVCaptureSession,
        position: CameraPosition
    ) throws -> SingleSetupResult {
        session.sessionPreset = .photo

        let avPosition: AVCaptureDevice.Position = position == .back ? .back : .front
        guard let device = captureDevice(for: position) else {
            throw CameraEngineError.cameraUnavailable
        }

        let input = try AVCaptureDeviceInput(device: device)
        guard session.canAddInput(input) else {
            throw CameraEngineError.configurationFailed("无法添加摄像头")
        }
        session.addInputWithNoConnections(input)

        let photo = AVCapturePhotoOutput()
        photo.maxPhotoQualityPrioritization = .quality
        guard session.canAddOutput(photo) else {
            throw CameraEngineError.configurationFailed("无法添加照片输出")
        }
        session.addOutputWithNoConnections(photo)

        guard let port = input.ports(
            for: .video,
            sourceDeviceType: device.deviceType,
            sourceDevicePosition: avPosition
        ).first else {
            throw CameraEngineError.configurationFailed("无法获取摄像头端口")
        }

        let mirrored = position == .front

        try addConnection(
            AVCaptureConnection(inputPorts: [port], output: photo),
            to: session,
            mirrored: mirrored
        )

        let preview = AVCaptureVideoPreviewLayer(sessionWithNoConnection: session)
        preview.videoGravity = .resizeAspectFill
        try addConnection(
            AVCaptureConnection(inputPort: port, videoPreviewLayer: preview),
            to: session,
            mirrored: mirrored
        )

        return SingleSetupResult(input: input, photo: photo, preview: preview)
    }

    private func captureDevice(for position: CameraPosition) -> AVCaptureDevice? {
        if position == .back {
            return AVCaptureDevice.default(
                selectedLens.deviceType,
                for: .video,
                position: .back
            ) ?? AVCaptureDevice.default(
                .builtInWideAngleCamera,
                for: .video,
                position: .back
            )
        }

        return AVCaptureDevice.default(
            .builtInWideAngleCamera,
            for: .video,
            position: .front
        )
    }

    private func addConnection(
        _ connection: AVCaptureConnection,
        to session: AVCaptureSession,
        mirrored: Bool
    ) throws {
        guard session.canAddConnection(connection) else {
            throw CameraEngineError.configurationFailed("无法建立摄像头连接")
        }

        session.addConnection(connection)

        if connection.isVideoRotationAngleSupported(90) {
            connection.videoRotationAngle = 90
        }

        if connection.isVideoMirroringSupported {
            connection.automaticallyAdjustsVideoMirroring = false
            connection.isVideoMirrored = mirrored
        }
    }

    private func selectMultiCamFormat(
        for device: AVCaptureDevice,
        preferredSizes: [(Int32, Int32)]
    ) throws {
        let candidates = device.formats.filter { format in
            guard format.isMultiCamSupported else { return false }

            let dimensions = CMVideoFormatDescriptionGetDimensions(format.formatDescription)
            let shortSide = min(dimensions.width, dimensions.height)
            guard shortSide >= 720 else { return false }

            return format.videoSupportedFrameRateRanges.contains { $0.maxFrameRate >= 29.0 }
        }

        func matches(_ format: AVCaptureDevice.Format, width: Int32, height: Int32) -> Bool {
            let dimensions = CMVideoFormatDescriptionGetDimensions(format.formatDescription)
            return (dimensions.width == width && dimensions.height == height)
                || (dimensions.width == height && dimensions.height == width)
        }

        var selected: AVCaptureDevice.Format?

        for size in preferredSizes {
            if let match = candidates.first(where: { matches($0, width: size.0, height: size.1) }) {
                selected = match
                break
            }
        }

        if selected == nil {
            let sorted = candidates.sorted { pixelCount($0) < pixelCount($1) }
            selected = sorted.first(where: { pixelCount($0) >= 1280 * 720 }) ?? sorted.first
        }

        guard let format = selected else {
            throw CameraEngineError.configurationFailed("摄像头没有可用的双摄格式")
        }

        try device.lockForConfiguration()
        defer { device.unlockForConfiguration() }
        device.activeFormat = format
    }

    private func pixelCount(_ format: AVCaptureDevice.Format) -> Int32 {
        let dimensions = CMVideoFormatDescriptionGetDimensions(format.formatDescription)
        return dimensions.width * dimensions.height
    }

    private func processCapture(_ capture: PendingCapture) {
        photoQueue.async { [weak self] in
            guard let self else { return }
            guard let primaryOriginal = capture.primaryImage else {
                self.finishCaptureFailure(CameraEngineError.captureIncomplete)
                return
            }

            let rawComposite: UIImage
            if capture.mode == .dual, let secondaryOriginal = capture.secondaryImage {
                rawComposite = PhotoCompositor.compose(
                    primary: primaryOriginal,
                    secondary: secondaryOriginal,
                    corner: capture.pipCorner
                )
            } else {
                rawComposite = primaryOriginal
            }

            let styled = StyleRenderer.render(image: rawComposite, style: capture.style)
            let photo = CapturedPhoto(
                id: capture.id,
                image: styled,
                primaryOriginal: primaryOriginal,
                secondaryOriginal: capture.secondaryImage,
                styleName: capture.style.displayName,
                formatName: capture.format.title,
                qualityLabel: self.qualityLabel(for: capture.quality),
                lensLabel: capture.lensLabel,
                zoomLabel: capture.zoomLabel,
                mode: capture.mode,
                createdAt: Date(),
                savedToAlbum: false
            )

            self.saveToLibrary(photo)
        }
    }

    private func qualityLabel(for quality: CaptureQuality) -> String {
        qualityOptions.first { $0.quality == quality }?.label ?? quality.title
    }

    private func saveToLibrary(_ photo: CapturedPhoto) {
        var images: [UIImage] = [photo.image, photo.primaryOriginal]
        if let secondary = photo.secondaryOriginal {
            images.append(secondary)
        }

        PHPhotoLibrary.requestAuthorization(for: .readWrite) { [weak self] status in
            guard let self else { return }
            guard status == .authorized || status == .limited else {
                DispatchQueue.main.async {
                    self.lastCapture = photo
                    self.isCapturing = false
                    self.statusMessage = "已拍摄，但未获相册权限，仅保存在预览中"
                    UINotificationFeedbackGenerator().notificationOccurred(.warning)
                }
                return
            }

            self.fetchOrCreateAlbum { album in
                if let album {
                    self.saveImages(images, to: album, format: self.captureFormat) { success in
                        self.completeSaving(photo: photo, saved: success)
                    }
                } else {
                    self.saveImagesWithoutAlbum(images, format: self.captureFormat) { success in
                        self.completeSaving(photo: photo, saved: success)
                    }
                }
            }
        }
    }

    private func fetchOrCreateAlbum(completion: @escaping (PHAssetCollection?) -> Void) {
        let options = PHFetchOptions()
        options.predicate = NSPredicate(format: "title = %@", "Liquid Cam")
        let collections = PHAssetCollection.fetchAssetCollections(
            with: .album,
            subtype: .albumRegular,
            options: options
        )

        if let existing = collections.firstObject {
            completion(existing)
            return
        }

        var placeholder: PHObjectPlaceholder?

        PHPhotoLibrary.shared().performChanges {
            let request = PHAssetCollectionChangeRequest.creationRequestForAssetCollection(
                withTitle: "Liquid Cam"
            )
            placeholder = request.placeholderForCreatedAssetCollection
        } completionHandler: { success, _ in
            guard success, let localIdentifier = placeholder?.localIdentifier else {
                completion(nil)
                return
            }

            let album = PHAssetCollection.fetchAssetCollections(
                withLocalIdentifiers: [localIdentifier],
                options: nil
            ).firstObject
            completion(album)
        }
    }

    private func saveImages(
        _ images: [UIImage],
        to album: PHAssetCollection,
        format: CaptureFormat,
        completion: @escaping (Bool) -> Void
    ) {
        let encoded = encode(images, format: format)
        PHPhotoLibrary.shared().performChanges {
            guard let albumRequest = PHAssetCollectionChangeRequest(for: album) else { return }

            var placeholders: [PHObjectPlaceholder] = []
            for (data, _) in encoded {
                let request = PHAssetCreationRequest.forAsset()
                request.addResource(
                    with: .photo,
                    data: data,
                    options: PHAssetResourceCreationOptions()
                )
                if let placeholder = request.placeholderForCreatedAsset {
                    placeholders.append(placeholder)
                }
            }

            albumRequest.addAssets(placeholders as NSArray)
        } completionHandler: { success, _ in
            completion(success)
        }
    }

    private func saveImagesWithoutAlbum(
        _ images: [UIImage],
        format: CaptureFormat,
        completion: @escaping (Bool) -> Void
    ) {
        let encoded = encode(images, format: format)
        PHPhotoLibrary.shared().performChanges {
            for (data, _) in encoded {
                let request = PHAssetCreationRequest.forAsset()
                request.addResource(with: .photo, data: data, options: nil)
            }
        } completionHandler: { success, _ in
            completion(success)
        }
    }

    private func encode(_ images: [UIImage], format: CaptureFormat) -> [(Data, String)] {
        images.compactMap { image in
            if format == .heif, let data = image.heifData(quality: 0.94) {
                return (data, "public.heic")
            }
            if let data = image.jpegData(compressionQuality: 0.96) {
                return (data, "public.jpeg")
            }
            return nil
        }
    }

    private func completeSaving(photo: CapturedPhoto, saved: Bool) {
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }

            var updated = photo
            updated.savedToAlbum = saved
            self.lastCapture = updated
            self.isCapturing = false
            self.statusMessage = saved ? "已存入「Liquid Cam」相册" : "照片保存失败，仅保留在预览中"
            UINotificationFeedbackGenerator().notificationOccurred(saved ? .success : .warning)
        }
    }

    private func finishCaptureFailure(_ error: Error) {
        captureLock.lock()
        pendingCapture = nil
        captureLock.unlock()

        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.isCapturing = false
            self.errorMessage = "拍摄失败：\(error.localizedDescription)"
            UINotificationFeedbackGenerator().notificationOccurred(.error)
        }
    }
}

extension CameraEngine: AVCapturePhotoCaptureDelegate {
    func photoOutput(
        _ output: AVCapturePhotoOutput,
        didFinishProcessingPhoto photo: AVCapturePhoto,
        error: Error?
    ) {
        if let error {
            finishCaptureFailure(error)
            return
        }

        guard let data = photo.fileDataRepresentation(),
              let image = UIImage(data: data) else {
            finishCaptureFailure(CameraEngineError.photoDataUnavailable)
            return
        }

        let normalized = image.normalizedUp()

        let completed: PendingCapture? = {
            captureLock.lock()
            defer { captureLock.unlock() }

            guard let pending = pendingCapture else { return nil }

            let position: CameraPosition
            if pending.mode == .dual {
                if output === frontPhotoOutput {
                    position = .front
                } else if output === backPhotoOutput {
                    position = .back
                } else {
                    return nil
                }
            } else {
                position = pending.primaryPosition
            }

            if position == pending.primaryPosition {
                if pending.primaryImage == nil {
                    pending.primaryImage = normalized
                    pending.receivedCount += 1
                }
            } else {
                if pending.secondaryImage == nil {
                    pending.secondaryImage = normalized
                    pending.receivedCount += 1
                }
            }

            if pending.receivedCount >= pending.expectedCount {
                pendingCapture = nil
                return pending
            }

            return nil
        }()

        if let completed {
            processCapture(completed)
        }
    }
}
