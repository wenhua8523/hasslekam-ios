import AVFoundation
import SwiftUI
import UIKit

final class CameraManager: NSObject, ObservableObject {
    let session = AVCaptureSession()
    private let sessionQueue = DispatchQueue(label: "hasslekam.session")
    private let photoOutput = AVCapturePhotoOutput()
    private let movieOutput = AVCaptureMovieFileOutput()

    private var currentInput: AVCaptureDeviceInput?
    private(set) var device: AVCaptureDevice?
    private var position: AVCaptureDevice.Position = .back
    private var lens: LensKind = .wide
    private var delegates: [PhotoDelegate] = []
    private var movieDelegate: MovieDelegate?
    private var pollTimer: Timer?
    weak var previewLayer: AVCaptureVideoPreviewLayer?

    @Published var authorized = false
    @Published var isRunning = false
    @Published var iso: Float = 100
    @Published var exposureSeconds: Double = 1.0 / 120.0
    @Published var hasUltraWide = false
    @Published var hasTele = false
    @Published var isFront = false
    @Published var currentZoom: CGFloat = 1.0

    var exposureText: String {
        if exposureSeconds >= 1 { return String(format: "%.1f\"", exposureSeconds) }
        let denom = Int((1.0 / max(exposureSeconds, 0.0001)).rounded())
        return "1/\(denom)"
    }

    // MARK: 启动

    func start() {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            authorized = true
            configureAndRun()
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { [weak self] granted in
                DispatchQueue.main.async {
                    self?.authorized = granted
                    if granted { self?.configureAndRun() }
                }
            }
        default:
            authorized = false
        }
    }

    func stop() {
        sessionQueue.async { [weak self] in
            guard let self else { return }
            if self.session.isRunning { self.session.stopRunning() }
            DispatchQueue.main.async { self.isRunning = false }
        }
        pollTimer?.invalidate()
        pollTimer = nil
    }

    private func configureAndRun() {
        sessionQueue.async { [weak self] in
            guard let self else { return }
            if self.session.inputs.isEmpty {
                self.session.beginConfiguration()
                self.session.sessionPreset = .photo
                if let dev = self.pickDevice(lens: .wide, position: .back),
                   let input = try? AVCaptureDeviceInput(device: dev),
                   self.session.canAddInput(input) {
                    self.session.addInput(input)
                    self.currentInput = input
                    self.device = dev
                }
                if self.session.canAddOutput(self.photoOutput) {
                    self.session.addOutput(self.photoOutput)
                    self.photoOutput.maxPhotoQualityPrioritization = .quality
                }
                if self.session.canAddOutput(self.movieOutput) {
                    self.session.addOutput(self.movieOutput)
                }
                self.session.commitConfiguration()
            }
            if !self.session.isRunning { self.session.startRunning() }
            let ultra = self.pickDevice(lens: .ultraWide, position: .back) != nil
            let tele = self.pickDevice(lens: .tele, position: .back) != nil
            DispatchQueue.main.async {
                self.isRunning = true
                self.hasUltraWide = ultra
                self.hasTele = tele
                self.startPolling()
            }
        }
    }

    private func startPolling() {
        pollTimer?.invalidate()
        pollTimer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            guard let self, let dev = self.device else { return }
            self.iso = dev.iso
            self.exposureSeconds = CMTimeGetSeconds(dev.exposureDuration)
        }
    }

    private func pickDevice(lens: LensKind, position: AVCaptureDevice.Position) -> AVCaptureDevice? {
        let type: AVCaptureDevice.DeviceType
        switch lens {
        case .ultraWide: type = .builtInUltraWideCamera
        case .wide: type = .builtInWideAngleCamera
        case .tele: type = .builtInTelephotoCamera
        }
        if let dev = AVCaptureDevice.default(type, for: .video, position: position) {
            return dev
        }
        // 回退到广角
        return AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: position)
    }

    // MARK: 镜头 / 变焦 / 前后摄

    func switchLens(_ kind: LensKind, zoom: CGFloat) {
        sessionQueue.async { [weak self] in
            guard let self else { return }
            let targetLens: LensKind = self.position == .front ? .wide : kind
            if targetLens != self.lens || self.device == nil {
                guard let dev = self.pickDevice(lens: targetLens, position: self.position),
                      let input = try? AVCaptureDeviceInput(device: dev) else { return }
                self.session.beginConfiguration()
                if let old = self.currentInput { self.session.removeInput(old) }
                if self.session.canAddInput(input) {
                    self.session.addInput(input)
                    self.currentInput = input
                    self.device = dev
                    self.lens = targetLens
                } else if let old = self.currentInput {
                    self.session.addInput(old)
                }
                self.session.commitConfiguration()
            }
            self.applyZoom(zoom)
        }
    }

    func setZoom(_ zoom: CGFloat) {
        sessionQueue.async { [weak self] in self?.applyZoom(zoom) }
    }

    private func applyZoom(_ zoom: CGFloat) {
        guard let dev = device else { return }
        let maxZoom = min(dev.activeFormat.videoMaxZoomFactor, 10.0)
        let clamped = min(max(zoom, 1.0), maxZoom)
        do {
            try dev.lockForConfiguration()
            dev.videoZoomFactor = clamped
            dev.unlockForConfiguration()
            DispatchQueue.main.async { self.currentZoom = clamped }
        } catch { }
    }

    func toggleFrontBack() {
        sessionQueue.async { [weak self] in
            guard let self else { return }
            let newPosition: AVCaptureDevice.Position = self.position == .back ? .front : .back
            let targetLens: LensKind = newPosition == .front ? .wide : self.lens
            guard let dev = self.pickDevice(lens: targetLens, position: newPosition),
                  let input = try? AVCaptureDeviceInput(device: dev) else { return }
            self.session.beginConfiguration()
            if let old = self.currentInput { self.session.removeInput(old) }
            if self.session.canAddInput(input) {
                self.session.addInput(input)
                self.currentInput = input
                self.device = dev
                self.position = newPosition
                self.lens = targetLens
            } else if let old = self.currentInput {
                self.session.addInput(old)
            }
            self.session.commitConfiguration()
            DispatchQueue.main.async { self.isFront = newPosition == .front }
        }
    }

    // MARK: 对焦 / 曝光 / 白平衡

    /// point 为取景框内归一化坐标（0~1，左上原点，横屏）
    func focusAndExpose(at point: CGPoint) {
        sessionQueue.async { [weak self] in
            guard let dev = self?.device else { return }
            do {
                try dev.lockForConfiguration()
                let p = CGPoint(x: min(max(point.x, 0), 1), y: min(max(point.y, 0), 1))
                if dev.isFocusPointOfInterestSupported {
                    dev.focusPointOfInterest = p
                    if dev.isFocusModeSupported(.autoFocus) { dev.focusMode = .autoFocus }
                }
                if dev.isExposurePointOfInterestSupported {
                    dev.exposurePointOfInterest = p
                    if dev.isExposureModeSupported(.continuousAutoExposure) {
                        dev.exposureMode = .continuousAutoExposure
                    }
                }
                dev.unlockForConfiguration()
            } catch { }
        }
    }

    func setEV(_ ev: Double) {
        sessionQueue.async { [weak self] in
            guard let dev = self?.device else { return }
            let clamped = Float(min(max(ev, Double(dev.minExposureTargetBias)),
                                    Double(dev.maxExposureTargetBias)))
            do {
                try dev.lockForConfiguration()
                dev.setExposureTargetBias(clamped, completionHandler: nil)
                dev.unlockForConfiguration()
            } catch { }
        }
    }

    func setManualExposure(iso: Float?, shutterSeconds: Double?) {
        sessionQueue.async { [weak self] in
            guard let dev = self?.device else { return }
            do {
                try dev.lockForConfiguration()
                let useISO = min(max(iso ?? dev.iso, dev.activeFormat.minISO), dev.activeFormat.maxISO)
                var duration = dev.exposureDuration
                if let s = shutterSeconds {
                    let clamped = min(max(s, CMTimeGetSeconds(dev.activeFormat.minExposureDuration)),
                                      CMTimeGetSeconds(dev.activeFormat.maxExposureDuration))
                    duration = CMTime(seconds: clamped, preferredTimescale: 1000000)
                }
                dev.setExposureModeCustom(duration: duration, iso: useISO, completionHandler: nil)
                dev.unlockForConfiguration()
            } catch { }
        }
    }

    func setAutoExposure() {
        sessionQueue.async { [weak self] in
            guard let dev = self?.device else { return }
            do {
                try dev.lockForConfiguration()
                if dev.isExposureModeSupported(.continuousAutoExposure) {
                    dev.exposureMode = .continuousAutoExposure
                }
                dev.unlockForConfiguration()
            } catch { }
        }
    }

    func setWhiteBalance(temperature: Float, tint: Float) {
        sessionQueue.async { [weak self] in
            guard let dev = self?.device else { return }
            let values = AVCaptureDevice.WhiteBalanceTemperatureAndTintValues(
                temperature: temperature, tint: tint)
            var gains = dev.deviceWhiteBalanceGains(for: values)
            let maxGain = dev.maxWhiteBalanceGain
            gains.redGain = min(max(gains.redGain, 1.0), maxGain)
            gains.greenGain = min(max(gains.greenGain, 1.0), maxGain)
            gains.blueGain = min(max(gains.blueGain, 1.0), maxGain)
            do {
                try dev.lockForConfiguration()
                dev.setWhiteBalanceModeLocked(with: gains, completionHandler: nil)
                dev.unlockForConfiguration()
            } catch { }
        }
    }

    func setAutoWhiteBalance() {
        sessionQueue.async { [weak self] in
            guard let dev = self?.device else { return }
            do {
                try dev.lockForConfiguration()
                if dev.isWhiteBalanceModeSupported(.continuousAutoWhiteBalance) {
                    dev.whiteBalanceMode = .continuousAutoWhiteBalance
                }
                dev.unlockForConfiguration()
            } catch { }
        }
    }

    func setManualFocus(lensPosition: Float) {
        sessionQueue.async { [weak self] in
            guard let dev = self?.device, dev.isFocusModeSupported(.locked) else { return }
            do {
                try dev.lockForConfiguration()
                dev.setFocusModeLocked(lensPosition: min(max(lensPosition, 0), 1),
                                       completionHandler: nil)
                dev.unlockForConfiguration()
            } catch { }
        }
    }

    func setAutoFocus() {
        sessionQueue.async { [weak self] in
            guard let dev = self?.device else { return }
            do {
                try dev.lockForConfiguration()
                if dev.isFocusModeSupported(.continuousAutoFocus) {
                    dev.focusMode = .continuousAutoFocus
                }
                dev.unlockForConfiguration()
            } catch { }
        }
    }

    func setTorch(_ on: Bool) {
        sessionQueue.async { [weak self] in
            guard let dev = self?.device, dev.hasTorch else { return }
            do {
                try dev.lockForConfiguration()
                dev.torchMode = on ? .on : .off
                dev.unlockForConfiguration()
            } catch { }
        }
    }

    // MARK: 方向

    func updateRotation(interfaceOrientation: UIInterfaceOrientation) {
        let angle: CGFloat
        switch interfaceOrientation {
        case .landscapeLeft: angle = 180
        case .landscapeRight: angle = 0
        case .portraitUpsideDown: angle = 270
        default: angle = 90
        }
        sessionQueue.async { [weak self] in
            guard let self else { return }
            if let conn = self.previewLayer?.connection,
               conn.isVideoRotationAngleSupported(angle) {
                conn.videoRotationAngle = angle
            }
            if let conn = self.photoOutput.connection(with: .video),
               conn.isVideoRotationAngleSupported(angle) {
                conn.videoRotationAngle = angle
            }
            if let conn = self.movieOutput.connection(with: .video),
               conn.isVideoRotationAngleSupported(angle) {
                conn.videoRotationAngle = angle
            }
        }
    }

    // MARK: 拍照

    /// 连续拍 count 张；evOffsets 非空时逐张套用曝光补偿（相对 baseEV）
    func capturePhotos(count: Int,
                       interval: TimeInterval,
                       flashOn: Bool,
                       evOffsets: [Double]? = nil,
                       baseEV: Double = 0,
                       progress: ((Int, Int) -> Void)? = nil,
                       completion: @escaping ([UIImage]) -> Void) {
        var results: [UIImage] = []
        func step(_ index: Int) {
            if index >= count {
                if evOffsets != nil { setEV(baseEV) }
                DispatchQueue.main.async { completion(results) }
                return
            }
            let shoot = {
                self.captureSingle(flashOn: flashOn) { image in
                    if let image { results.append(image) }
                    DispatchQueue.main.async { progress?(index + 1, count) }
                    if interval > 0, index + 1 < count {
                        DispatchQueue.main.asyncAfter(deadline: .now() + interval) {
                            step(index + 1)
                        }
                    } else {
                        step(index + 1)
                    }
                }
            }
            if let offsets = evOffsets, index < offsets.count {
                setEV(baseEV + offsets[index])
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { shoot() }
            } else {
                shoot()
            }
        }
        step(0)
    }

    func captureSingle(flashOn: Bool, completion: @escaping (UIImage?) -> Void) {
        sessionQueue.async { [weak self] in
            guard let self else {
                DispatchQueue.main.async { completion(nil) }
                return
            }
            let settings = AVCapturePhotoSettings()
            if flashOn, let dev = self.device, dev.hasFlash {
                settings.flashMode = .on
            } else {
                settings.flashMode = .off
            }
            settings.photoQualityPrioritization = .quality
            let delegate = PhotoDelegate { [weak self] image in
                if let self {
                    self.delegates.removeAll(where: { $0.isFinished })
                }
                DispatchQueue.main.async { completion(image) }
            }
            self.delegates.append(delegate)
            self.photoOutput.capturePhoto(with: settings, delegate: delegate)
        }
    }

    // MARK: Live 短视频

    func recordVideo(duration: TimeInterval, completion: @escaping (URL?) -> Void) {
        sessionQueue.async { [weak self] in
            guard let self, !self.movieOutput.isRecording else {
                DispatchQueue.main.async { completion(nil) }
                return
            }
            let url = FileManager.default.temporaryDirectory
                .appendingPathComponent("hasslekam-live-\(UUID().uuidString).mov")
            let delegate = MovieDelegate { finishedURL in
                DispatchQueue.main.async { completion(finishedURL) }
            }
            self.movieDelegate = delegate
            self.movieOutput.startRecording(to: url, recordingDelegate: delegate)
            self.sessionQueue.asyncAfter(deadline: .now() + duration) { [weak self] in
                if self?.movieOutput.isRecording == true {
                    self?.movieOutput.stopRecording()
                }
            }
        }
    }
}

final class PhotoDelegate: NSObject, AVCapturePhotoCaptureDelegate {
    private let completion: (UIImage?) -> Void
    private(set) var isFinished = false

    init(completion: @escaping (UIImage?) -> Void) {
        self.completion = completion
    }

    func photoOutput(_ output: AVCapturePhotoOutput,
                     didFinishProcessingPhoto photo: AVCapturePhoto,
                     error: Error?) {
        isFinished = true
        guard error == nil, let data = photo.fileDataRepresentation(),
              let image = UIImage(data: data) else {
            completion(nil)
            return
        }
        completion(image)
    }
}

final class MovieDelegate: NSObject, AVCaptureFileOutputRecordingDelegate {
    private let completion: (URL?) -> Void

    init(completion: @escaping (URL?) -> Void) {
        self.completion = completion
    }

    func fileOutput(_ output: AVCaptureFileOutput,
                    didFinishRecordingTo outputFileURL: URL,
                    from connections: [AVCaptureConnection],
                    error: Error?) {
        completion(error == nil ? outputFileURL : nil)
    }
}

// MARK: - 预览视图

final class PreviewUIView: UIView {
    override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
    var previewLayer: AVCaptureVideoPreviewLayer {
        layer as! AVCaptureVideoPreviewLayer
    }
}

struct CameraPreviewView: UIViewRepresentable {
    let camera: CameraManager

    func makeUIView(context: Context) -> PreviewUIView {
        let view = PreviewUIView()
        view.backgroundColor = .black
        view.previewLayer.session = camera.session
        view.previewLayer.videoGravity = .resizeAspectFill
        camera.previewLayer = view.previewLayer
        return view
    }

    func updateUIView(_ uiView: PreviewUIView, context: Context) {
        if uiView.previewLayer.session !== camera.session {
            uiView.previewLayer.session = camera.session
        }
        camera.previewLayer = uiView.previewLayer
    }
}
