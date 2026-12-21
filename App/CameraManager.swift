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
    @Published var authStatus: AVAuthorizationStatus =
        AVCaptureDevice.authorizationStatus(for: .video)
    @Published var isRunning = false
    @Published var hasInput = false
    @Published var lastError: String? = nil
    private var requestingAccess = false
    /// 期望的预览/成片旋转角度；只在 sessionQueue 上读写，
    /// 配置完成（connection 出现）后补设，避免配置前 updateRotation 落空。
    private var desiredRotationAngle: CGFloat? = nil
    private var notificationTokens: [NSObjectProtocol] = []
    @Published var iso: Float = 100
    @Published var exposureSeconds: Double = 1.0 / 120.0
    @Published var hasUltraWide = false
    @Published var hasTele = false
    @Published var isFront = false
    @Published var currentZoom: CGFloat = 1.0
    /// 镜头切换进行中（UI 禁用焦段钮防连点）；主线程发布。
    @Published var isSwitchingLens = false
    /// 以下三个只在 sessionQueue 上读写：切镜头后按期望值恢复，
    /// 避免手电/EV 状态随旧设备一起丢掉或残留。
    private var desiredTorch = false
    private var desiredEV: Double = 0
    /// 焦段连点合并：只有最后一次请求真正执行切换。
    private var switchGeneration = 0

    var exposureText: String {
        if exposureSeconds >= 1 { return String(format: "%.1f\"", exposureSeconds) }
        let denom = Int((1.0 / max(exposureSeconds, 0.0001)).rounded())
        return "1/\(denom)"
    }

    // MARK: 启动

    override init() {
        super.init()
        observeSessionNotifications()
    }

    deinit {
        for token in notificationTokens {
            NotificationCenter.default.removeObserver(token)
        }
    }

    /// 幂等：已授权且已配置时只确保 session 在跑。
    /// 每次回到前台、intro 结束都可安全重复调用。
    func start() {
        let status = AVCaptureDevice.authorizationStatus(for: .video)
        authStatus = status
        switch status {
        case .authorized:
            authorized = true
            configureAndRun()
        case .notDetermined:
            authorized = false
            guard !requestingAccess else { return }
            requestingAccess = true
            AVCaptureDevice.requestAccess(for: .video) { [weak self] granted in
                DispatchQueue.main.async {
                    guard let self else { return }
                    self.requestingAccess = false
                    self.authStatus = AVCaptureDevice.authorizationStatus(for: .video)
                    self.authorized = granted
                    if granted { self.configureAndRun() }
                }
            }
        default:
            // .denied / .restricted：界面显示去设置打开的入口，
            // 用户在设置里改完回前台时 start() 会重新检查。
            authorized = false
        }
    }

    // MARK: Session 通知（自动恢复）

    private func observeSessionNotifications() {
        let center = NotificationCenter.default
        let names: [Notification.Name] = [
            AVCaptureSession.runtimeErrorNotification,
            AVCaptureSession.wasInterruptedNotification,
            AVCaptureSession.interruptionEndedNotification,
            AVCaptureSession.didStartRunningNotification,
            AVCaptureSession.didStopRunningNotification
        ]
        for name in names {
            let token = center.addObserver(forName: name, object: session,
                                           queue: nil) { [weak self] note in
                self?.handleSessionNotification(note)
            }
            notificationTokens.append(token)
        }
    }

    private func handleSessionNotification(_ note: Notification) {
        switch note.name {
        case AVCaptureSession.didStartRunningNotification:
            DispatchQueue.main.async { self.isRunning = true }
        case AVCaptureSession.didStopRunningNotification:
            DispatchQueue.main.async { self.isRunning = false }
        case AVCaptureSession.runtimeErrorNotification:
            let error = note.userInfo?[AVCaptureSessionErrorKey] as? AVError
            DispatchQueue.main.async {
                self.lastError = error.map { "runtime \($0.code.rawValue)" }
                    ?? "runtime error"
            }
            restartSessionAfterError()
        case AVCaptureSession.wasInterruptedNotification:
            // 被电话/其他 App 占用等中断；interruptionEnded 时再拉起，
            // 这里也尝试一次，session 未真正停时 startRunning 是空操作。
            restartSessionAfterError()
        case AVCaptureSession.interruptionEndedNotification:
            restartSessionAfterError()
        default:
            break
        }
    }

    private func restartSessionAfterError() {
        guard AVCaptureDevice.authorizationStatus(for: .video) == .authorized
        else { return }
        // 延迟一拍再拉，避免错误风暴里反复 startRunning。
        sessionQueue.asyncAfter(deadline: .now() + 0.4) { [weak self] in
            guard let self else { return }
            if self.session.inputs.isEmpty || self.currentInput == nil {
                // 输入丢了就走完整配置路径（configureAndRun 内部再入队，
                // 这里直接调会与当前队列串行执行，无死锁）。
                self.configureSessionLocked()
            }
            if !self.session.inputs.isEmpty, !self.session.isRunning {
                self.session.startRunning()
            }
            self.publishState()
        }
    }

    /// 必须在 sessionQueue 上调用：已授权且有输入时确保 session 在跑。
    private func ensureRunningLocked() {
        guard AVCaptureDevice.authorizationStatus(for: .video) == .authorized,
              !session.inputs.isEmpty, !session.isRunning else { return }
        session.startRunning()
    }

    /// 在 sessionQueue 上把真实状态同步到 @Published（主线程）。
    private func publishState() {
        let running = session.isRunning
        let inputPresent = currentInput != nil && !session.inputs.isEmpty
        DispatchQueue.main.async {
            self.isRunning = running
            self.hasInput = inputPresent
            if running, inputPresent { self.lastError = nil }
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
            self.configureSessionLocked()
            if !self.session.inputs.isEmpty, !self.session.isRunning {
                self.session.startRunning()
            }
            // pickDevice 有广角回退，不能用它判断镜头是否存在。
            let ultra = AVCaptureDevice.default(.builtInUltraWideCamera,
                                                for: .video, position: .back) != nil
            let tele = AVCaptureDevice.default(.builtInTelephotoCamera,
                                               for: .video, position: .back) != nil
            self.publishState()
            DispatchQueue.main.async {
                self.hasUltraWide = ultra
                self.hasTele = tele
                self.startPolling()
            }
        }
    }

    /// 必须在 sessionQueue 上调用。幂等补齐配置：
    /// 不以 inputs.isEmpty 为总开关——switchLens 可能抢先加了输入，
    /// 那时 photoOutput 还没加，旧写法会整段跳过导致拍不了/状态错乱。
    private func configureSessionLocked() {
        let needsInput = currentInput == nil || session.inputs.isEmpty
        let needsPhotoOutput = !session.outputs.contains(photoOutput)
        // .photo preset 下常驻 movieOutput 可能让 session 起不来/
        // 录制失败；初始配置只保留 photoOutput，Live 时临时加。
        let hasMovieOutput = session.outputs.contains(movieOutput)
            && !movieOutput.isRecording
        let needsPreset = session.sessionPreset != .photo
        guard needsInput || needsPhotoOutput || hasMovieOutput || needsPreset else {
            applyRotationLocked()
            return
        }
        session.beginConfiguration()
        if session.canSetSessionPreset(.photo) {
            session.sessionPreset = .photo
        }
        if hasMovieOutput {
            session.removeOutput(movieOutput)
        }
        if needsInput {
            // 先按当前镜头/位置选，失败回退系统默认视频设备。
            let candidates: [AVCaptureDevice?] = [
                pickDevice(lens: lens, position: position),
                AVCaptureDevice.default(.builtInWideAngleCamera,
                                        for: .video, position: position),
                AVCaptureDevice.default(for: .video)
            ]
            var added = false
            for candidate in candidates {
                guard let dev = candidate,
                      let input = try? AVCaptureDeviceInput(device: dev),
                      session.canAddInput(input) else { continue }
                session.addInput(input)
                currentInput = input
                device = dev
                // 状态以实际加入的设备为准：回退广角/默认设备时
                // lens/position 必须跟着改，否则后续 zoom 映射错位。
                lens = Self.lensKind(for: dev)
                position = dev.position
                added = true
                break
            }
            if !added {
                DispatchQueue.main.async { self.lastError = "no camera input" }
            }
        }
        if needsPhotoOutput, session.canAddOutput(photoOutput) {
            session.addOutput(photoOutput)
            // maxPhotoQualityPrioritization 必须在加入 session 后设置。
            photoOutput.maxPhotoQualityPrioritization = .quality
        }
        session.commitConfiguration()
        // connection 到此刻才存在，补设之前保存的期望角度。
        applyRotationLocked()
    }

    /// 必须在 sessionQueue 上调用。
    private func applyRotationLocked() {
        guard let angle = desiredRotationAngle else { return }
        let connections = [
            previewLayer?.connection,
            photoOutput.connection(with: .video),
            session.outputs.contains(movieOutput)
                ? movieOutput.connection(with: .video) : nil
        ]
        for case let conn? in connections
        where conn.isVideoRotationAngleSupported(angle) {
            conn.videoRotationAngle = angle
        }
    }

    private func startPolling() {
        pollTimer?.invalidate()
        pollTimer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            // device 只在 sessionQueue 上写，读取也走同一队列，
            // 避免切镜头瞬间主线程读到半更新状态。
            self?.sessionQueue.async { [weak self] in
                guard let self, let dev = self.device else { return }
                let iso = dev.iso
                let seconds = CMTimeGetSeconds(dev.exposureDuration)
                DispatchQueue.main.async {
                    self.iso = iso
                    self.exposureSeconds = seconds
                }
            }
        }
    }

    /// 只返回精确匹配的物理镜头，没有就 nil。
    /// 旧版静默回退广角会让 lens 状态与实际设备不一致，
    /// 后续 zoom 按错镜头映射；回退逻辑改由调用方显式处理。
    private func pickDevice(lens: LensKind, position: AVCaptureDevice.Position) -> AVCaptureDevice? {
        let type: AVCaptureDevice.DeviceType
        switch lens {
        case .ultraWide: type = .builtInUltraWideCamera
        case .wide: type = .builtInWideAngleCamera
        case .tele: type = .builtInTelephotoCamera
        }
        return AVCaptureDevice.default(type, for: .video, position: position)
    }

    private static func lensKind(for dev: AVCaptureDevice) -> LensKind {
        switch dev.deviceType {
        case .builtInUltraWideCamera: return .ultraWide
        case .builtInTelephotoCamera: return .tele
        default: return .wide
        }
    }

    // MARK: 镜头 / 变焦 / 前后摄

    func switchLens(_ kind: LensKind, zoom: CGFloat) {
        DispatchQueue.main.async { self.isSwitchingLens = true }
        sessionQueue.async { [weak self] in
            guard let self else { return }
            // 连点合并：120ms 内多次点击只执行最后一次，
            // 避免 session 被反复 begin/commit 配置打崩。
            self.switchGeneration += 1
            let generation = self.switchGeneration
            self.sessionQueue.asyncAfter(deadline: .now() + 0.12) { [weak self] in
                guard let self, generation == self.switchGeneration else { return }
                self.performSwitchLens(kind, zoom: zoom)
                DispatchQueue.main.async { self.isSwitchingLens = false }
            }
        }
    }

    /// 必须在 sessionQueue 上调用。
    private func performSwitchLens(_ kind: LensKind, zoom: CGFloat) {
        let targetLens: LensKind = position == .front ? .wide : kind
        if targetLens != lens || device == nil {
            if let dev = pickDevice(lens: targetLens, position: position) {
                _ = replaceInputLocked(with: dev)
            }
            // 设备上没有这颗物理镜头：留在当前镜头只做数码变焦，
            // lens 状态保持与实际设备一致，不假装切过去了。
        }
        applyZoom(zoom)
    }

    func toggleFrontBack() {
        DispatchQueue.main.async { self.isSwitchingLens = true }
        sessionQueue.async { [weak self] in
            guard let self else { return }
            // 与焦段切换共用代次计数，互相取消未执行的请求。
            self.switchGeneration += 1
            let newPosition: AVCaptureDevice.Position =
                self.position == .back ? .front : .back
            let targetLens: LensKind = newPosition == .front ? .wide : self.lens
            // 前置只有广角；回后置时目标镜头不存在则退广角。
            let dev = self.pickDevice(lens: targetLens, position: newPosition)
                ?? self.pickDevice(lens: .wide, position: newPosition)
            if let dev {
                _ = self.replaceInputLocked(with: dev)
            }
            let front = self.position == .front
            DispatchQueue.main.async {
                self.isFront = front
                self.isSwitchingLens = false
            }
        }
    }

    /// 必须在 sessionQueue 上调用。统一的换输入路径（切焦段/前后摄共用）。
    /// 返回是否成功换到新设备；失败时尽量恢复旧输入且状态不变。
    @discardableResult
    private func replaceInputLocked(with dev: AVCaptureDevice) -> Bool {
        // 录 Live 中途换输入会让 movieOutput 连接失效，直接拒绝。
        guard !movieOutput.isRecording else { return false }
        // 同一设备重复加入 session 会抛异常，先挡掉。
        if dev.uniqueID == device?.uniqueID, currentInput != nil {
            return true
        }
        guard let newInput = try? AVCaptureDeviceInput(device: dev) else {
            return false
        }
        // 切换前清掉旧设备的手电/手动锁定，避免状态残留到下次用它时。
        if let old = device { resetDeviceToAuto(old) }

        let oldInput = currentInput
        session.beginConfiguration()
        if let oldInput { session.removeInput(oldInput) }
        // 注意 canAddInput 语义：旧输入还在时它对同类型新输入
        // 恒为 false，所以必须先移除旧的再预检，不能提前预检。
        var replaced = false
        if session.canAddInput(newInput) {
            session.addInput(newInput)
            replaced = true
        } else if let oldInput, session.canAddInput(oldInput) {
            // 回退也必须先 canAddInput 预检：无条件 addInput
            // 在 preset/格式不兼容时抛 NSException 直接闪退。
            session.addInput(oldInput)
        }
        if replaced {
            // 新镜头未必支持 .photo preset，不支持就退 .high，
            // 避免 commitConfiguration 时配置非法。
            if session.canSetSessionPreset(.photo) {
                session.sessionPreset = .photo
            } else if session.canSetSessionPreset(.high) {
                session.sessionPreset = .high
            }
            // photoOutput 可能在抢跑路径里还没加，顺手补齐；
            // maxPhotoQualityPrioritization 加入 session 后再设。
            if !session.outputs.contains(photoOutput),
               session.canAddOutput(photoOutput) {
                session.addOutput(photoOutput)
            }
            if session.outputs.contains(photoOutput) {
                photoOutput.maxPhotoQualityPrioritization = .quality
            }
            currentInput = newInput
            device = dev
            lens = Self.lensKind(for: dev)
            position = dev.position
        }
        session.commitConfiguration()

        if replaced {
            // 新设备先回自动，再恢复期望的 EV/手电。
            resetDeviceToAuto(dev)
            applyEVLocked(desiredEV)
            applyTorchLocked(desiredTorch)
        } else if session.inputs.isEmpty {
            // 新旧都加不回去：走完整配置兜底，别留无输入的黑屏。
            currentInput = nil
            device = nil
            configureSessionLocked()
        }
        // connection 换新后补设旋转角度（内部有 supported 守卫）。
        applyRotationLocked()
        ensureRunningLocked()
        publishState()
        return replaced
    }

    /// 关手电 + 曝光/对焦/白平衡回连续自动。必须在 sessionQueue 上调用。
    private func resetDeviceToAuto(_ dev: AVCaptureDevice) {
        do {
            try dev.lockForConfiguration()
            if dev.hasTorch, dev.isTorchModeSupported(.off) {
                dev.torchMode = .off
            }
            if dev.isExposureModeSupported(.continuousAutoExposure) {
                dev.exposureMode = .continuousAutoExposure
            }
            if dev.isFocusModeSupported(.continuousAutoFocus) {
                dev.focusMode = .continuousAutoFocus
            }
            if dev.isWhiteBalanceModeSupported(.continuousAutoWhiteBalance) {
                dev.whiteBalanceMode = .continuousAutoWhiteBalance
            }
            dev.unlockForConfiguration()
        } catch { }
    }

    func setZoom(_ zoom: CGFloat) {
        sessionQueue.async { [weak self] in self?.applyZoom(zoom) }
    }

    /// 必须在 sessionQueue 上调用。
    private func applyZoom(_ zoom: CGFloat) {
        guard let dev = device, zoom.isFinite else { return }
        do {
            try dev.lockForConfiguration()
            // 锁内再算范围：切镜头后 activeFormat 可能刚变，
            // videoZoomFactor 超出 [minAvailable, maxAvailable]
            // 会抛 NSException 闪退，必须双重 clamp。
            let lower = max(1.0, dev.minAvailableVideoZoomFactor)
            var upper = min(dev.maxAvailableVideoZoomFactor,
                            dev.activeFormat.videoMaxZoomFactor, 10.0)
            if upper < lower { upper = lower }
            let clamped = min(max(zoom, lower), upper)
            if abs(dev.videoZoomFactor - clamped) > 0.001 {
                dev.videoZoomFactor = clamped
            }
            dev.unlockForConfiguration()
            DispatchQueue.main.async { self.currentZoom = clamped }
        } catch { }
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
            guard let self else { return }
            self.desiredEV = ev
            self.applyEVLocked(ev)
        }
    }

    /// 必须在 sessionQueue 上调用；按当前设备范围 clamp。
    private func applyEVLocked(_ ev: Double) {
        guard let dev = device, ev.isFinite else { return }
        let clamped = Float(min(max(ev, Double(dev.minExposureTargetBias)),
                                Double(dev.maxExposureTargetBias)))
        do {
            try dev.lockForConfiguration()
            dev.setExposureTargetBias(clamped, completionHandler: nil)
            dev.unlockForConfiguration()
        } catch { }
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
            guard let self else { return }
            self.desiredTorch = on
            self.applyTorchLocked(on)
        }
    }

    /// 必须在 sessionQueue 上调用；无手电的镜头（前置/超广）静默跳过，
    /// 期望值保留，切回有手电的镜头时自动恢复。
    private func applyTorchLocked(_ on: Bool) {
        guard let dev = device, dev.hasTorch else { return }
        let mode: AVCaptureDevice.TorchMode = on ? .on : .off
        guard dev.isTorchModeSupported(mode) else { return }
        do {
            try dev.lockForConfiguration()
            dev.torchMode = mode
            dev.unlockForConfiguration()
        } catch { }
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
            // 先存期望角度：session 尚未配置时 connection 为 nil，
            // configureSessionLocked 完成后会用它补设。
            self.desiredRotationAngle = angle
            self.applyRotationLocked()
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
            // 切镜头后 connection 可能短暂不存在；无连接时
            // capturePhoto 会抛异常，先守卫再拍。
            guard self.session.isRunning, !self.session.inputs.isEmpty,
                  self.photoOutput.connection(with: .video) != nil else {
                DispatchQueue.main.async { completion(nil) }
                return
            }
            let settings = AVCapturePhotoSettings()
            if flashOn, let dev = self.device, dev.hasFlash,
               self.photoOutput.supportedFlashModes.contains(.on) {
                settings.flashMode = .on
            } else {
                settings.flashMode = .off
            }
            // 不能超过输出端上限，超了 capture 时抛异常；
            // 直接跟随 maxPhotoQualityPrioritization。
            settings.photoQualityPrioritization =
                self.photoOutput.maxPhotoQualityPrioritization
            let delegate = PhotoDelegate { [weak self] image in
                // delegates 只在 sessionQueue 上增删，避免回调队列竞态。
                self?.sessionQueue.async { [weak self] in
                    self?.delegates.removeAll(where: { $0.isFinished })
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
            // movieOutput 只在录 Live 时临时加入：.photo preset 下
            // 常驻它可能让 session 起不来。录制期间切 .high，录完恢复。
            self.configureSessionLocked()
            self.session.beginConfiguration()
            if self.session.canSetSessionPreset(.high) {
                self.session.sessionPreset = .high
            }
            var added = self.session.outputs.contains(self.movieOutput)
            if !added, self.session.canAddOutput(self.movieOutput) {
                self.session.addOutput(self.movieOutput)
                added = true
            }
            self.session.commitConfiguration()
            guard added else {
                self.configureSessionLocked()
                DispatchQueue.main.async { completion(nil) }
                return
            }
            self.applyRotationLocked()
            self.ensureRunningLocked()
            let url = FileManager.default.temporaryDirectory
                .appendingPathComponent("hasslekam-live-\(UUID().uuidString).mov")
            let delegate = MovieDelegate { [weak self] finishedURL in
                // 录完移除 movieOutput 并恢复 .photo 配置。
                self?.sessionQueue.async { [weak self] in
                    guard let self else { return }
                    self.session.beginConfiguration()
                    if self.session.outputs.contains(self.movieOutput) {
                        self.session.removeOutput(self.movieOutput)
                    }
                    if self.session.canSetSessionPreset(.photo) {
                        self.session.sessionPreset = .photo
                    }
                    self.session.commitConfiguration()
                    self.applyRotationLocked()
                    self.ensureRunningLocked()
                    self.publishState()
                }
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

    override func layoutSubviews() {
        super.layoutSubviews()
        // previewLayer 是 backing layer，frame 本应随 bounds；
        // 显式同步一次，排除 SwiftUI 尺寸变化时画面停在零尺寸的可能。
        previewLayer.frame = bounds
    }
}

struct CameraPreviewView: UIViewRepresentable {
    let camera: CameraManager

    func makeUIView(context: Context) -> PreviewUIView {
        let view = PreviewUIView()
        view.backgroundColor = .black
        view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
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
