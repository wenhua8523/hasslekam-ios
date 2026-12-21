import AVFoundation
import MediaPlayer
import SwiftUI

struct ContentView: View {
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var settings = SettingsStore()
    @StateObject private var camera = CameraManager()
    @StateObject private var snowModel = SnowModel()

    enum Panel { case none, filters, edit, mode }

    @State private var showIntro: Bool
    @State private var introRewatch = false
    @State private var bootState: X2DBootState = .none
    @State private var panel: Panel = .none
    @State private var showSettings = false
    @State private var focalID: String
    @State private var thumbnail: UIImage? = nil
    @State private var reviewImage: UIImage? = nil
    @State private var showReview = false

    @State private var busy = false
    @State private var processingText: String? = nil
    @State private var processingProgress: Double = 0
    @State private var countdown: Int? = nil
    @State private var curtainOpacity: Double = 0
    @State private var toast: String? = nil

    @State private var longActive = false
    @State private var longImage: UIImage? = nil
    @State private var longCount = 0
    @State private var doubleFirst: UIImage? = nil

    @State private var exitBlackOpacity: Double = 0
    @State private var snowOverlay = false
    @State private var snowFlakeOpacity: Double = 1
    @State private var snowGroundOpacity: Double = 1

    @State private var batteryLevel: Double = 0.8
    @State private var remaining: Int = 999

    init() {
        // 冷启动仪式感：每次进程冷启动都完整播 intro，
        // intro_seen 只记录不拦截。热启动回前台走 scenePhase，
        // 只恢复相机，不触发任何动画（见下方 onChange）。
        _showIntro = State(initialValue: true)
        let body = UserDefaults.standard.string(forKey: "bodyMode") ?? "xpan"
        _focalID = State(initialValue: body == "x2d" ? "60" : "23")
    }

    var body: some View {
        GeometryReader { geo in
            ZStack {
                mainBody
                    .offset(x: panel == .filters && settings.bodyMode == .xpan ? -150 : 0)
                    .animation(.spring(response: 0.42, dampingFraction: 0.86), value: panel)

                if panel != .none {
                    Color.black.opacity(settings.bodyMode == .x2d ? 0.32 : 0.12)
                        .ignoresSafeArea()
                        .onTapGesture { panel = .none }
                    HStack {
                        Spacer()
                        panelContent
                            .padding(.trailing, 14)
                            .padding(.vertical, 14)
                    }
                    .transition(.move(edge: .trailing).combined(with: .opacity))
                }

                if showSettings {
                    SettingsView(settings: settings,
                                 onClose: { showSettings = false },
                                 onReplayIntro: {
                                     showSettings = false
                                     introRewatch = true
                                     showIntro = true
                                 },
                                 onReplayBoot: {
                                     showSettings = false
                                     UserDefaults.standard.removeObject(forKey: "x2d_boot_seen")
                                     settings.bodyMode = .x2d
                                     bootState = .waitingPower
                                 })
                    .transition(.opacity)
                }

                if curtainOpacity > 0.01 {
                    Color.black.opacity(curtainOpacity)
                        .ignoresSafeArea()
                        .allowsHitTesting(false)
                }

                if let countdown {
                    Text("\(countdown)")
                        .font(.system(size: 120, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                        .shadow(color: .black.opacity(0.6), radius: 16)
                        .transition(.scale.combined(with: .opacity))
                }

                if let processingText {
                    VStack(spacing: 14) {
                        ZStack {
                            Circle()
                                .stroke(Color.white.opacity(0.22), lineWidth: 4)
                                .frame(width: 64, height: 64)
                            Circle()
                                .trim(from: 0, to: max(processingProgress, 0.04))
                                .stroke(hexColor(0xFF8A2A),
                                        style: StrokeStyle(lineWidth: 4, lineCap: .round))
                                .frame(width: 64, height: 64)
                                .rotationEffect(.degrees(-90))
                            Text("\(Int(processingProgress * 100))%")
                                .font(.system(size: 13, weight: .bold, design: .monospaced))
                                .foregroundColor(.white)
                        }
                        Text(processingText)
                            .font(.system(size: 14, weight: .medium))
                            .foregroundColor(.white)
                        if longActive {
                            Text(settings.t("再按快门结束", "Press shutter to stop"))
                                .font(.system(size: 12))
                                .foregroundColor(.white.opacity(0.65))
                        }
                    }
                    .padding(26)
                    .background(RoundedRectangle(cornerRadius: 22).fill(Color.black.opacity(0.72)))
                }

                if longActive, processingText == nil {
                    VStack {
                        HStack {
                            Label(settings.t("长曝光 · \(longCount) 帧", "Long exposure · \(longCount) frames"),
                                  systemImage: "record.circle")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundColor(.white)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 8)
                                .background(Capsule().fill(hexColor(0xD62027).opacity(0.9)))
                            Spacer()
                        }
                        Spacer()
                    }
                    .padding(18)
                }

                if showReview, let reviewImage {
                    ReviewLayer(settings: settings, image: reviewImage,
                                onClose: { showReview = false },
                                onSaveFramed: { saveFramed(reviewImage) })
                    .transition(.opacity)
                }

                if snowOverlay {
                    SnowView(model: snowModel,
                             groundOpacity: snowGroundOpacity,
                             flakeOpacity: snowFlakeOpacity)
                        .ignoresSafeArea()
                }

                Color.black
                    .opacity(exitBlackOpacity)
                    .ignoresSafeArea()
                    .allowsHitTesting(exitBlackOpacity > 0.01)

                if showIntro {
                    IntroView(settings: settings, isRewatch: introRewatch) { mode in
                        introFinished(mode: mode, size: geo.size)
                    }
                    .transition(.opacity)
                }

                if let toast {
                    VStack {
                        Spacer()
                        Text(toast)
                            .font(.system(size: 13.5, weight: .medium))
                            .foregroundColor(.white)
                            .padding(.horizontal, 18)
                            .padding(.vertical, 10)
                            .background(Capsule().fill(Color.black.opacity(0.78)))
                            .overlay(Capsule().stroke(Color.white.opacity(0.2), lineWidth: 0.8))
                            .padding(.bottom, 26)
                    }
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .allowsHitTesting(false)
                }

                VolumeShutterView(enabled: settings.volumeShutter && !showIntro) {
                    shutterTapped()
                }
                .frame(width: 1, height: 1)
                .opacity(0.01)
                .position(x: 2, y: 2)
            }
            .animation(.easeInOut(duration: 0.3), value: panel)
            .animation(.easeInOut(duration: 0.3), value: showSettings)
            .animation(.easeInOut(duration: 0.3), value: showReview)
            .onAppear { onAppear(size: geo.size) }
            .onChange(of: geo.size) { _, _ in updateRotation() }
        }
        .statusBarHidden(true)
        .onChange(of: settings.evBias) { _, newValue in
            camera.setEV(newValue)
        }
        .onChange(of: settings.flash) { _, newValue in
            camera.setTorch(newValue == .torch)
        }
        .onChange(of: scenePhase) { _, phase in
            // 从设置改完权限回来、或被其他 App 中断后回前台：
            // 重新检查权限并确保 session 在跑（start 幂等）。
            if phase == .active {
                camera.start()
                updateRotation()
            }
        }
    }

    // MARK: 主界面

    private var mainBody: some View {
        Group {
            if settings.bodyMode == .xpan {
                XPanView(camera: camera, settings: settings, actions: makeActions(),
                         thumbnail: thumbnail, focalID: focalID,
                         doubleOverlay: doubleFirst)
                    .transition(.opacity)
            } else {
                X2DView(camera: camera, settings: settings, actions: makeActions(),
                        thumbnail: thumbnail, focalID: focalID,
                        doubleOverlay: doubleFirst, bootState: bootState,
                        batteryLevel: batteryLevel, remaining: remaining)
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.35), value: settings.bodyMode)
    }

    @ViewBuilder
    private var panelContent: some View {
        switch panel {
        case .filters:
            FilterPanel(settings: settings) { panel = .none }
        case .edit:
            EditPanel(settings: settings, camera: camera) { panel = .none }
        case .mode:
            ModeMenu(settings: settings) { panel = .none }
        case .none:
            EmptyView()
        }
    }

    private func makeActions() -> CameraActions {
        CameraActions(
            shutter: { shutterTapped() },
            openFilters: { panel = panel == .filters ? .none : .filters },
            openEdit: { panel = panel == .edit ? .none : .edit },
            openSettings: { showSettings = true },
            openModeMenu: { panel = panel == .mode ? .none : .mode },
            openReview: {
                if reviewImage != nil {
                    showReview = true
                } else if let thumbnail {
                    reviewImage = thumbnail
                    showReview = true
                } else {
                    showToast(settings.t("还没有照片，先拍一张", "No photos yet"))
                }
            },
            switchBody: { mode in switchBody(mode) },
            toggleFront: {
                camera.toggleFrontBack()
                showToast(camera.isFront ? settings.t("后置摄像头", "Rear camera")
                                         : settings.t("前置摄像头", "Front camera"))
            },
            selectFocal: { option in
                focalID = option.id
                camera.switchLens(option.lens, zoom: option.zoom)
                showToast("\(option.mmLabel)mm")
            },
            focusDone: {
                if settings.focusSound {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.28) {
                        SoundEngine.shared.focusBeep(respectSilent: settings.respectSilent)
                    }
                }
            },
            powerLongPress: { powerOn() }
        )
    }

    // MARK: 生命周期

    private func onAppear(size: CGSize) {
        UIDevice.current.isBatteryMonitoringEnabled = true
        let level = UIDevice.current.batteryLevel
        batteryLevel = level >= 0 ? Double(level) : 0.8
        remaining = ImagePipeline.estimatedRemaining()
        // 已授权直接启动取景（intro 期间预热）；未决定时不弹权限框
        // 打断启动仪式，等 introFinished 的 camera.start() 再请求。
        // 已授权后每次冷启动都不会再弹。
        if AVCaptureDevice.authorizationStatus(for: .video) == .authorized {
            camera.start()
        }
        camera.setEV(settings.evBias)
        camera.setTorch(settings.flash == .torch)
        updateRotation()
        // X2D 开机动画由 introFinished 在选 X2D 后触发，
        // 这里不再按 x2d_boot_seen 拦截冷启动这一次。
        snowModel.size = size
    }

    private func updateRotation() {
        let scene = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }.first
        if let orientation = scene?.interfaceOrientation {
            camera.updateRotation(interfaceOrientation: orientation)
        }
    }

    private func introFinished(mode: BodyMode, size: CGSize) {
        UserDefaults.standard.set("8.0 Noel", forKey: "intro_seen")
        // 先 start 再 switchLens：保证 configure 排在切镜头前面入队，
        // 末尾还有一次 start 兜底（幂等）。
        camera.start()
        settings.bodyMode = mode
        focalID = mode == .x2d ? "60" : "23"
        if let option = focalOptions.first(where: { $0.id == focalID }) {
            camera.switchLens(option.lens, zoom: option.zoom)
        }
        showIntro = false
        introRewatch = false
        exitBlackOpacity = 1
        // 雪在主界面上继续飘约 1.75s 消散
        snowModel.size = size
        snowModel.intensity = 0.7
        snowOverlay = true
        snowFlakeOpacity = 1
        snowGroundOpacity = 1
        snowModel.burst()
        withAnimation(.easeOut(duration: 0.36).delay(0.1)) {
            exitBlackOpacity = 0
        }
        withAnimation(.easeOut(duration: 0.62).delay(0.15)) {
            snowGroundOpacity = 0
        }
        withAnimation(.easeOut(duration: 1.75).delay(0.1)) {
            snowFlakeOpacity = 0
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
            snowOverlay = false
            snowModel.stop()
            snowModel.flakes = []
            snowModel.ground = Array(repeating: 0, count: 48)
        }
        // 冷启动（及设置重看）选 X2D 后必接开机动画等待长按电源，
        // x2d_boot_seen 只记录、不拦截。会话内切机身仍只播首次，
        // 见 switchBody。
        if mode == .x2d {
            bootState = .waitingPower
        }
        camera.start()
        updateRotation()
    }

    private func switchBody(_ mode: BodyMode) {
        guard mode != settings.bodyMode else { return }
        haptic(.medium)
        withAnimation(.easeInOut(duration: 0.3)) {
            settings.bodyMode = mode
        }
        focalID = mode == .x2d ? "60" : "23"
        if let option = focalOptions.first(where: { $0.id == focalID }) {
            camera.switchLens(option.lens, zoom: option.zoom)
        }
        if mode == .x2d {
            showToast("X2D II / \(settings.x2d169 ? "16:9" : "4:3") · MEDIUM FORMAT")
            if UserDefaults.standard.string(forKey: "x2d_boot_seen") != "8.0 Noel" {
                bootState = .waitingPower
            }
        } else {
            bootState = .none
            showToast("XPAN / 65:24 · PANORAMIC")
        }
    }

    private func powerOn() {
        bootState = .playing(Date())
        SoundEngine.shared.chime(respectSilent: settings.respectSilent)
        DispatchQueue.main.asyncAfter(deadline: .now() + 5.6) {
            if case .playing = bootState {
                bootState = .none
                UserDefaults.standard.set("8.0 Noel", forKey: "x2d_boot_seen")
                hapticSuccess()
            }
        }
    }

    private func showToast(_ text: String) {
        withAnimation(.easeOut(duration: 0.25)) { toast = text }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
            withAnimation(.easeIn(duration: 0.3)) {
                if toast == text { toast = nil }
            }
        }
    }

    // MARK: 拍摄

    private var captureAspect: CGFloat {
        if settings.bodyMode == .xpan { return 65.0 / 24.0 }
        return settings.x2d169 ? 16.0 / 9.0 : 4.0 / 3.0
    }

    private var paramsText: String {
        let mm = focalOptions.first(where: { $0.id == focalID })?.mmLabel ?? "23"
        return "\(mm)mm  \(settings.starburst.title)  \(camera.exposureText)  ISO \(Int(camera.iso))"
    }

    private func shutterTapped() {
        if showIntro || showSettings || showReview { return }
        if case .waitingPower = bootState { return }
        if case .playing = bootState { return }
        if longActive {
            stopLongExposure()
            return
        }
        guard !busy else { return }
        panel = .none
        if settings.timerSeconds > 0 {
            busy = true
            runCountdown(settings.timerSeconds)
        } else {
            performCapture()
        }
    }

    private func runCountdown(_ seconds: Int) {
        countdown = seconds
        SoundEngine.shared.countdownBeep(final: false, respectSilent: settings.respectSilent)
        haptic(.light)
        if seconds <= 1 {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                countdown = nil
                SoundEngine.shared.countdownBeep(final: true,
                                                 respectSilent: settings.respectSilent)
                busy = false
                performCapture()
            }
        } else {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                runCountdown(seconds - 1)
            }
        }
    }

    private func shutterFeedback(curtain: Bool) {
        haptic(.medium)
        if settings.shutterSound {
            SoundEngine.shared.shutter(respectSilent: settings.respectSilent)
        }
        if curtain {
            curtainOpacity = 0.92
            withAnimation(.easeOut(duration: 0.16).delay(0.05)) {
                curtainOpacity = 0
            }
        }
    }

    private func performCapture() {
        let flashOn = settings.flash == .on
        switch settings.shootMode {
        case .normal, .fast:
            busy = true
            shutterFeedback(curtain: settings.shootMode == .normal)
            if settings.hdr == .on {
                captureBracket(flashOn: flashOn)
            } else {
                camera.captureSingle(flashOn: flashOn) { image in
                    if let image {
                        finishCapture(image, alreadyCropped: false)
                    } else {
                        busy = false
                        showToast(settings.t("拍摄失败，再试一次", "Capture failed"))
                    }
                }
            }

        case .hq:
            busy = true
            shutterFeedback(curtain: true)
            processingText = settings.t("LUNA. HQ 合成中", "LUNA. HQ stacking")
            processingProgress = 0
            camera.capturePhotos(count: 4, interval: 0.12, flashOn: flashOn,
                                 progress: { done, total in
                                     processingProgress = Double(done) / Double(total) * 0.8
                                 }) { images in
                blendAndFinish(images)
            }

        case .night:
            busy = true
            shutterFeedback(curtain: false)
            let seconds = settings.nightSeconds
            processingText = settings.t("LUNA. Night 夜景 \(seconds)s",
                                        "LUNA. Night \(seconds)s")
            processingProgress = 0
            camera.capturePhotos(count: seconds, interval: 0.85, flashOn: false,
                                 progress: { done, total in
                                     processingProgress = Double(done) / Double(total) * 0.85
                                     processingText = settings.t(
                                        "LUNA. Night 夜景 \(done)/\(total)s",
                                        "LUNA. Night \(done)/\(total)s")
                                 }) { images in
                blendAndFinish(images)
            }

        case .longExposure:
            busy = true
            longActive = true
            longImage = nil
            longCount = 0
            shutterFeedback(curtain: false)
            captureLongFrame()

        case .doubleExposure:
            busy = true
            shutterFeedback(curtain: true)
            camera.captureSingle(flashOn: flashOn) { image in
                guard let image else {
                    busy = false
                    return
                }
                let cropped = ImagePipeline.crop(image, aspect: captureAspect)
                if let first = doubleFirst {
                    doubleFirst = nil
                    let blended = ImagePipeline.doubleBlend(first, cropped)
                    finishCapture(blended, alreadyCropped: true)
                } else {
                    doubleFirst = cropped
                    busy = false
                    showToast(settings.t("第一张已拍，再按快门叠加第二张",
                                         "First frame done — shoot again to blend"))
                }
            }

        case .live:
            busy = true
            shutterFeedback(curtain: false)
            processingText = settings.t("Live 动态录制中", "Recording Live")
            processingProgress = 0.1
            withAnimation(.linear(duration: 3.0)) { processingProgress = 0.95 }
            camera.recordVideo(duration: 3.0) { url in
                processingText = nil
                busy = false
                if let url {
                    ImagePipeline.saveVideoToPhotos(url) { success in
                        showToast(success ? settings.t("Live 已保存到相册", "Live saved")
                                          : settings.t("保存失败", "Save failed"))
                    }
                } else {
                    showToast(settings.t("录制失败", "Recording failed"))
                }
            }
        }
    }

    private func captureBracket(flashOn: Bool) {
        processingText = settings.t("HDR 包围曝光合成中", "HDR bracketing")
        processingProgress = 0
        camera.capturePhotos(count: 3, interval: 0.1, flashOn: flashOn,
                             evOffsets: [-2, 0, 2], baseEV: settings.evBias,
                             progress: { done, total in
                                 processingProgress = Double(done) / Double(total) * 0.8
                             }) { images in
            blendAndFinish(images)
        }
    }

    private func blendAndFinish(_ images: [UIImage]) {
        processingProgress = 0.92
        DispatchQueue.global(qos: .userInitiated).async {
            let cropped = images.map { ImagePipeline.crop($0, aspect: captureAspect) }
            let blended = ImagePipeline.averageBlend(cropped)
            DispatchQueue.main.async {
                if let blended {
                    finishCapture(blended, alreadyCropped: true)
                } else {
                    processingText = nil
                    busy = false
                    showToast(settings.t("合成失败", "Stacking failed"))
                }
            }
        }
    }

    private func captureLongFrame() {
        guard longActive else { return }
        camera.captureSingle(flashOn: false) { image in
            guard longActive else { return }
            if let image {
                let cropped = ImagePipeline.crop(image, aspect: captureAspect)
                if let existing = longImage {
                    longImage = ImagePipeline.maxBlend(existing, cropped)
                } else {
                    longImage = cropped
                }
                longCount += 1
                thumbnail = longImage
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.55) {
                captureLongFrame()
            }
        }
    }

    private func stopLongExposure() {
        longActive = false
        shutterFeedback(curtain: true)
        if let image = longImage {
            longImage = nil
            finishCapture(image, alreadyCropped: true)
        } else {
            busy = false
        }
    }

    /// 后处理：裁切 → 滤镜 → 星芒 → 保存
    private func finishCapture(_ image: UIImage, alreadyCropped: Bool) {
        let aspect = captureAspect
        let filter = settings.currentFilter
        let strength = settings.filterStrength
        let padX = settings.padX
        let padY = settings.padY
        let rays = settings.starburst.rays
        let saveFramed = settings.saveFramed
        let keepOriginal = settings.keepOriginal
        let frameStyle = settings.frameStyle
        let watermark = settings.watermarkName
        let params = paramsText
        let settingsRef = settings

        DispatchQueue.global(qos: .userInitiated).async {
            let cropped = alreadyCropped ? image : ImagePipeline.crop(image, aspect: aspect)
            var processed = ImagePipeline.process(cropped, filter: filter,
                                                  strength: strength,
                                                  padX: padX, padY: padY,
                                                  settings: settingsRef)
            if rays > 0 {
                processed = ImagePipeline.addStarburst(processed, rays: rays)
            }
            let toSave = saveFramed
                ? ImagePipeline.framed(processed, style: frameStyle,
                                       deviceName: watermark, params: params)
                : processed
            DispatchQueue.main.async {
                thumbnail = processed
                reviewImage = processed
                processingText = nil
                processingProgress = 0
                busy = false
                remaining = max(remaining - 1, 0)
                ImagePipeline.saveToPhotos(toSave) { success in
                    if success {
                        hapticSuccess()
                        showReview = true
                    } else {
                        showToast(settings.t("保存失败，检查相册权限",
                                             "Save failed — check Photos permission"))
                    }
                }
                if keepOriginal, !alreadyCropped {
                    ImagePipeline.saveToPhotos(ImagePipeline.normalized(image))
                }
            }
        }
    }

    private func saveFramed(_ image: UIImage) {
        let framed = ImagePipeline.framed(image, style: settings.frameStyle,
                                          deviceName: settings.watermarkName,
                                          params: paramsText)
        ImagePipeline.saveToPhotos(framed) { success in
            showToast(success ? settings.t("带框图已保存", "Framed photo saved")
                              : settings.t("保存失败", "Save failed"))
        }
    }
}

// MARK: - 音量键快门

struct VolumeShutterView: UIViewRepresentable {
    var enabled: Bool
    var action: () -> Void

    final class Coordinator {
        var enabled = false
        var action: () -> Void = {}
        var observation: NSKeyValueObservation?
        var lastVolume: Float = 0.5
        weak var volumeView: MPVolumeView?

        func startObserving() {
            let session = AVAudioSession.sharedInstance()
            try? session.setCategory(.ambient, mode: .default, options: [.mixWithOthers])
            try? session.setActive(true)
            lastVolume = session.outputVolume
            observation = session.observe(\.outputVolume, options: [.new]) { [weak self] _, change in
                guard let self, let newValue = change.newValue else { return }
                let delta = abs(newValue - self.lastVolume)
                self.lastVolume = newValue
                guard self.enabled, delta > 0.01 else { return }
                DispatchQueue.main.async {
                    self.action()
                    self.resetVolume()
                }
            }
        }

        func resetVolume() {
            guard let slider = volumeView?.subviews
                .compactMap({ $0 as? UISlider }).first else { return }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                slider.value = 0.5
                self.lastVolume = 0.5
            }
        }
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> MPVolumeView {
        let view = MPVolumeView(frame: CGRect(x: 0, y: 0, width: 1, height: 1))
        view.alpha = 0.01
        view.showsRouteButton = false
        context.coordinator.volumeView = view
        context.coordinator.enabled = enabled
        context.coordinator.action = action
        context.coordinator.startObserving()
        return view
    }

    func updateUIView(_ uiView: MPVolumeView, context: Context) {
        context.coordinator.enabled = enabled
        context.coordinator.action = action
    }
}
