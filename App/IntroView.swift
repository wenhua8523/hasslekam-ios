import SwiftUI

struct IntroView: View {
    @ObservedObject var settings: SettingsStore
    var isRewatch: Bool = false
    var onFinish: (BodyMode) -> Void

    enum Stage {
        case hold, yume, ornament, falling, language, tour, modeSelect, luna, exiting
    }

    @State private var stage: Stage = .hold
    @StateObject private var snow = SnowModel()
    @State private var snowActive = false
    @State private var collageStart: Date? = nil
    @State private var blackOpacity: Double = 0
    @State private var selectedMode: BodyMode = .xpan

    // 长按
    @State private var holdProgress: Double = 0
    @State private var holdPressed = false
    @State private var holdTimer: Timer?
    @State private var holdLayerOpacity: Double = 1
    @State private var holdLayerScale: CGFloat = 1

    // Yume / 挂球
    @State private var yumeStart = Date()
    @State private var ornamentPos: CGPoint = .zero
    @State private var ornamentDragging = false
    @State private var ornamentAppearedAt = Date()
    @State private var fallStart = Date()
    @State private var fallFrom: CGPoint = .zero

    // 语言页
    @State private var greetingOpacity: Double = 0
    @State private var greetingOffset: CGFloat = 24
    @State private var periodOpacity: Double = 0
    @State private var capsuleOpacity: Double = 0
    @State private var capsuleOffset: CGFloat = 14
    @State private var completeOpacity: Double = 0
    @State private var completeScale: CGFloat = 0.88
    @State private var selectedLang = "auto"
    @State private var greetingSwapOpacity: Double = 1
    @State private var greetingSwapOffset: CGFloat = 0

    // 导览 / LUNA
    @State private var tourPage = 0
    @State private var tourOpacity: Double = 1
    @State private var tourOffset: CGFloat = 0
    @State private var lunaPage = 0
    @State private var hdrSplit: CGFloat = 0.5

    private struct LangOption: Identifiable {
        let code: String
        let label: String
        let greeting: String
        var id: String { code }
    }

    private let languages: [LangOption] = [
        LangOption(code: "auto", label: "自动", greeting: "你好，摄影师"),
        LangOption(code: "zh", label: "简体中文", greeting: "你好，摄影师"),
        LangOption(code: "en", label: "English", greeting: "Hello, photographer"),
        LangOption(code: "ja", label: "日本語", greeting: "こんにちは、写真家"),
        LangOption(code: "ko", label: "한국어", greeting: "안녕하세요, 사진가"),
        LangOption(code: "fr", label: "Français", greeting: "Bonjour, photographe"),
        LangOption(code: "de", label: "Deutsch", greeting: "Hallo, Fotograf"),
        LangOption(code: "es", label: "Español", greeting: "Hola, fotógrafo"),
        LangOption(code: "it", label: "Italiano", greeting: "Ciao, fotografo"),
        LangOption(code: "pt", label: "Português", greeting: "Olá, fotógrafo"),
        LangOption(code: "ru", label: "Русский", greeting: "Здравствуйте, фотограф")
    ]

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            ZStack {
                Color.black.ignoresSafeArea()

                if let start = collageStart, stage == .falling || stage == .language {
                    CollageView(start: start)
                        .transition(.opacity)
                }

                switch stage {
                case .hold:
                    holdView(w: w, h: h)
                        .opacity(holdLayerOpacity)
                        .scaleEffect(holdLayerScale)
                case .yume:
                    yumeView(w: w, h: h)
                case .ornament:
                    ornamentStageView(w: w, h: h)
                case .falling:
                    fallingView(w: w, h: h)
                case .language:
                    languageView(w: w, h: h)
                case .tour:
                    tourView(w: w, h: h)
                case .modeSelect:
                    modeSelectView(w: w, h: h)
                case .luna:
                    lunaView(w: w, h: h)
                case .exiting:
                    Color.clear
                }

                if snowActive {
                    SnowView(model: snow)
                        .ignoresSafeArea()
                }

                if isRewatch, stage != .hold, stage != .exiting {
                    VStack {
                        HStack {
                            Spacer()
                            Button(settings.t("跳过", "Skip")) {
                                finish()
                            }
                            .font(.system(size: 13, weight: .medium))
                            .foregroundColor(.white.opacity(0.55))
                            .padding(.horizontal, 14)
                            .padding(.vertical, 7)
                            .background(Capsule().fill(Color.white.opacity(0.1)))
                        }
                        Spacer()
                    }
                    .padding(16)
                }

                Color.black
                    .opacity(blackOpacity)
                    .ignoresSafeArea()
                    .allowsHitTesting(blackOpacity > 0.01)
            }
            .simultaneousGesture(
                DragGesture(minimumDistance: 4)
                    .onChanged { value in
                        if snowActive {
                            snow.wipe(at: value.location,
                                      velocity: CGSize(width: value.translation.width,
                                                       height: value.translation.height))
                        }
                    }
            )
            .onAppear {
                snow.size = geo.size
            }
            .onDisappear {
                snow.stop()
                holdTimer?.invalidate()
            }
        }
    }

    // MARK: - 1. 长按启动

    private func holdView(w: CGFloat, h: CGFloat) -> some View {
        VStack(spacing: 26) {
            TimelineView(.animation) { timeline in
                let t: Double = timeline.date.timeIntervalSince1970
                let breathe: Double = 0.5 + 0.5 * sin(t / 0.7)
                ZStack {
                    Circle()
                        .fill(RadialGradient(
                            colors: [hexColor(0xD62027).opacity(0.32 + breathe * 0.18
                                                                + holdProgress * 0.25), .clear],
                            center: .center, startRadius: 10, endRadius: 92))
                        .frame(width: 184, height: 184)
                    Circle()
                        .stroke(Color.white.opacity(0.35), lineWidth: 2.5)
                        .frame(width: 90, height: 90)
                    Circle()
                        .fill(RadialGradient(
                            colors: [hexColor(0xF0565C), hexColor(0xC8141E), hexColor(0x7E0B13)],
                            center: UnitPoint(x: 0.35, y: 0.3),
                            startRadius: 4, endRadius: 52))
                        .frame(width: 72, height: 72)
                        .shadow(color: hexColor(0xD62027).opacity(0.55), radius: 18)
                    Circle()
                        .trim(from: 0, to: holdProgress)
                        .stroke(hexColor(0xFF4A50), style: StrokeStyle(lineWidth: 3.2, lineCap: .round))
                        .frame(width: 90, height: 90)
                        .rotationEffect(.degrees(-90))
                }
                .frame(width: 120, height: 120)
            }
            .scaleEffect(holdPressed ? 0.91 : 1.0)
            .animation(.easeOut(duration: 0.11), value: holdPressed)
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { _ in
                        if !holdPressed {
                            holdPressed = true
                            haptic(.medium)
                            startHoldTimer()
                        }
                    }
                    .onEnded { _ in
                        holdPressed = false
                        decayHold()
                    }
            )

            Text(settings.t("长按以启动", "Hold to start"))
                .font(.system(size: 14, weight: .medium))
                .kerning(0.6)
                .foregroundColor(hexColor(0xB8B8B8))
        }
        .frame(width: w, height: h)
    }

    private func startHoldTimer() {
        holdTimer?.invalidate()
        let startProgress = holdProgress
        let start = Date()
        holdTimer = Timer.scheduledTimer(withTimeInterval: 0.016, repeats: true) { timer in
            let elapsed = Date().timeIntervalSince(start)
            holdProgress = min(startProgress + elapsed / 0.65, 1.0)
            if holdProgress >= 1.0 {
                timer.invalidate()
                holdCompleted()
            }
        }
    }

    private func decayHold() {
        holdTimer?.invalidate()
        holdTimer = Timer.scheduledTimer(withTimeInterval: 0.016, repeats: true) { timer in
            holdProgress = max(holdProgress - 0.06, 0)
            if holdProgress <= 0 { timer.invalidate() }
        }
    }

    private func holdCompleted() {
        holdTimer?.invalidate()
        haptic(.heavy)
        SoundEngine.shared.click(respectSilent: settings.respectSilent)
        withAnimation(.timingCurve(0, 0, 0.2, 1, duration: 0.26)) {
            holdLayerOpacity = 0
            holdLayerScale = 0.92
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.26) {
            stage = .yume
            yumeStart = Date()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.06) {
                SoundEngine.shared.chime(respectSilent: settings.respectSilent)
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) {
                if stage == .yume {
                    stage = .ornament
                    ornamentAppearedAt = Date()
                }
            }
        }
    }

    // MARK: - 2. Yume 字标

    private func yumeView(w: CGFloat, h: CGFloat) -> some View {
        TimelineView(.animation) { timeline in
            let t: Double = timeline.date.timeIntervalSince(yumeStart)
            let wordSize: CGFloat = min(w, h) * 0.215
            let fadeIn: Double = phase(t, 0.05, 0.78)
            let glowIn: Double = phase(t, 0.85, 1.24)
            let glowOut: Double = phase(t, 1.22, 1.84)
            let glow: Double = glowIn * (1 - glowOut)
            let redness: Double = glowIn
            let letterColor = Color(red: 1.0,
                                    green: 1.0 - redness * 0.83,
                                    blue: 1.0 - redness * 0.83)
            let dotBase = CGPoint(x: w / 2 + wordSize * 1.32, y: h / 2 + wordSize * 0.34)
            let dotMove = phase(t, 1.95, 2.43)
            let dotPos = CGPoint(x: dotBase.x + (w / 2 - dotBase.x) * dotMove,
                                 y: dotBase.y + (h / 2 - dotBase.y) * dotMove)
            let flip = phase(t, 2.05, 2.5)
            let dotRadius = min(w, h) * 0.056

            ZStack {
                // 红色光晕
                Ellipse()
                    .fill(RadialGradient(colors: [hexColor(0xD62027).opacity(0.44 * glow), .clear],
                                         center: .center, startRadius: 0, endRadius: wordSize * 1.9))
                    .frame(width: wordSize * 4.4, height: wordSize * 2.6)
                    .position(x: w / 2, y: h / 2)

                // 字母
                HStack(spacing: 0) {
                    ForEach(0..<4, id: \.self) { i in
                        yumeLetter(index: i, t: t, wordSize: wordSize,
                                   fadeIn: fadeIn, letterColor: letterColor)
                    }
                }
                .scaleEffect(0.94 + fadeIn * 0.06)
                .position(x: w / 2 - wordSize * 0.18, y: h / 2)

                // 红点 → 挂球
                if flip < 0.5 {
                    yumeDot(t: t, dotRadius: dotRadius, fadeIn: fadeIn, dotPos: dotPos)
                } else {
                    OrnamentView(radius: dotRadius * 1.55)
                        .scaleEffect(x: max(abs(cos(flip * Double.pi)), 0.12), y: 1)
                        .rotationEffect(.degrees(sin(flip * Double.pi) * 14))
                        .position(dotPos)
                }
            }
        }
        .frame(width: w, height: h)
    }

    private func yumeLetter(index i: Int, t: Double, wordSize: CGFloat,
                            fadeIn: Double, letterColor: Color) -> some View {
        let letters: [String] = ["Y", "u", "m", "e"]
        let suckStart: Double = 1.22 + Double(3 - i) * 0.085
        let suck: Double = phase(t, suckStart, suckStart + 0.42)
        let eased: Double = suck * suck
        let scale: Double = max(1 - eased * 0.92, 0.08)
        let opacity: Double = fadeIn * (1 - phase(suck, 0.68, 1.0))
        let offsetX: CGFloat = eased * wordSize * (1.55 - Double(i) * 0.42)
        let offsetY: CGFloat = eased * wordSize * 0.3
        return Text(letters[i])
            .font(.system(size: wordSize, weight: .medium, design: .serif))
            .italic()
            .foregroundColor(letterColor)
            .shadow(color: hexColor(0xD62027).opacity(0.8 * suck), radius: 12)
            .scaleEffect(scale)
            .opacity(opacity)
            .offset(x: offsetX, y: offsetY)
    }

    private func yumeDot(t: Double, dotRadius: CGFloat, fadeIn: Double,
                         dotPos: CGPoint) -> some View {
        let pulse: Double = (t > 1.22 && t < 1.88)
            ? 0.7 + 0.3 * sin((t - 1.22) / 0.66 * Double.pi * 2)
            : 1.0
        let diameter: CGFloat = dotRadius * 2 * pulse
        return Circle()
            .fill(RadialGradient(colors: [hexColor(0xFF6B70), hexColor(0xC8141E)],
                                 center: UnitPoint(x: 0.35, y: 0.3),
                                 startRadius: 1, endRadius: dotRadius))
            .frame(width: diameter, height: diameter)
            .shadow(color: hexColor(0xD62027).opacity(0.7), radius: 16)
            .opacity(fadeIn)
            .position(dotPos)
    }

    // MARK: - 3. 挂球拖拽

    private func ornamentStageView(w: CGFloat, h: CGFloat) -> some View {
        let center = CGPoint(x: w / 2, y: h / 2)
        let pos = ornamentPos == .zero ? center : ornamentPos
        let inZone = abs(pos.x - w / 2) <= 0.25 * w && pos.y >= 0.74 * h
        return ZStack {
            // 底部投放光晕
            Ellipse()
                .fill(RadialGradient(
                    colors: [hexColor(0xFFC46B).opacity(ornamentDragging ? (inZone ? 0.55 : 0.3) : 0.14),
                             .clear],
                    center: .center, startRadius: 0, endRadius: w * 0.3))
                .frame(width: w * 0.6, height: h * 0.42)
                .position(x: w / 2, y: h * 0.96)
                .animation(.easeOut(duration: 0.25), value: ornamentDragging)
                .animation(.easeOut(duration: 0.2), value: inZone)

            TimelineView(.animation) { timeline in
                let t: Double = timeline.date.timeIntervalSince(ornamentAppearedAt)
                let hintAlpha: Double = ornamentDragging ? 0.0 : min(max((t - 0.34) / 0.5, 0), 1)
                ZStack {
                    // 提示光环
                    ForEach(0..<2, id: \.self) { i in
                        let wave: Double = (t * 0.55 + Double(i) * 0.5)
                            .truncatingRemainder(dividingBy: 1)
                        Circle()
                            .stroke(Color.white.opacity(0.35 * (1 - wave) * hintAlpha), lineWidth: 1.4)
                            .frame(width: 74 + wave * 64, height: 74 + wave * 64)
                    }
                    OrnamentView(radius: min(w, h) * 0.056 * 1.55)
                        .rotationEffect(.degrees(ornamentDragging ? 0 : sin(t * 2.1) * 2.5))
                        .scaleEffect(ornamentDragging ? (inZone ? 1.07 : 1.12) : 1.0)
                }
                .position(pos)
            }
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        let current = ornamentPos == .zero ? center : ornamentPos
                        if !ornamentDragging {
                            let dist = hypot(value.startLocation.x - current.x,
                                             value.startLocation.y - current.y)
                            guard dist < 110 else { return }
                            ornamentDragging = true
                            haptic(.light)
                        }
                        ornamentPos = value.location
                    }
                    .onEnded { _ in
                        ornamentDragging = false
                        let current = ornamentPos == .zero ? center : ornamentPos
                        if abs(current.x - w / 2) <= 0.25 * w, current.y >= 0.74 * h {
                            startFalling(from: current, w: w, h: h)
                        } else {
                            withAnimation(.spring(response: 0.55, dampingFraction: 0.72)) {
                                ornamentPos = center
                            }
                        }
                    }
            )

            VStack {
                Spacer()
                Text(settings.t("把挂球拖到下方", "Drag the ornament down"))
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(.white.opacity(0.55))
                    .padding(.bottom, h * 0.06)
            }
        }
        .frame(width: w, height: h)
    }

    private func startFalling(from point: CGPoint, w: CGFloat, h: CGFloat) {
        fallFrom = point
        fallStart = Date()
        stage = .falling
        collageStart = Date().addingTimeInterval(1.18)
        haptic(.medium)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.70) {
            snowActive = true
            snow.size = CGSize(width: w, height: h)
            snow.burst()
            haptic(.heavy)
            SoundEngine.shared.click(respectSilent: settings.respectSilent)
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.65) {
            if stage == .falling {
                stage = .language
                enterLanguage()
            }
        }
    }

    private struct FallState {
        var pos: CGPoint
        var scaleY: CGFloat
        var alpha: Double
        var warmGlow: Double
    }

    private func fallState(t: Double, w: CGFloat, h: CGFloat) -> FallState {
        var pos = fallFrom
        var scaleY: CGFloat = 1
        var alpha: Double = 1
        if t < 0.34 {
            let p = 1 - pow(1 - t / 0.34, 3)
            pos = CGPoint(x: fallFrom.x + (w / 2 - fallFrom.x) * p,
                          y: fallFrom.y + (h * 0.18 - fallFrom.y) * p)
        } else if t < 0.46 {
            let p = (t - 0.34) / 0.12
            pos = CGPoint(x: w / 2, y: h * 0.18 + sin(p * Double.pi) * 7)
            scaleY = 1 - sin(p * Double.pi) * 0.18
        } else if t < 0.78 {
            let p = (t - 0.46) / 0.26
            let eased = p * p * p
            pos = CGPoint(x: w / 2, y: h * 0.18 + (h * 1.06 - h * 0.18) * eased)
            alpha = 1 - phase(p, 0.84, 1.0)
        } else {
            alpha = 0
        }
        let warmGlow = phase(t, 0.72, 1.4) * (1 - phase(t, 2.0, 2.75))
        return FallState(pos: pos, scaleY: scaleY, alpha: alpha, warmGlow: warmGlow)
    }

    private func fallingView(w: CGFloat, h: CGFloat) -> some View {
        TimelineView(.animation) { timeline in
            let t: Double = timeline.date.timeIntervalSince(fallStart)
            let radius: CGFloat = min(w, h) * 0.056 * 1.55
            let state = fallState(t: t, w: w, h: h)
            let pos = state.pos
            let scaleY = state.scaleY
            let alpha = state.alpha
            let warmGlow = state.warmGlow
            ZStack {
                Ellipse()
                    .fill(RadialGradient(colors: [hexColor(0xFFB86B).opacity(0.5 * warmGlow), .clear],
                                         center: .center, startRadius: 0, endRadius: w * 0.42))
                    .frame(width: w * 0.84, height: h * 0.6)
                    .position(x: w / 2, y: h * 1.0)
                if alpha > 0.01 {
                    // 红色拖影
                    ForEach(1..<4, id: \.self) { i in
                        Circle()
                            .fill(hexColor(0xD62027).opacity(0.28 / Double(i)))
                            .frame(width: radius * 1.5, height: radius * 1.5)
                            .position(x: pos.x, y: pos.y + CGFloat(i) * 16)
                            .opacity(alpha)
                    }
                    OrnamentView(radius: radius)
                        .scaleEffect(x: 1, y: scaleY)
                        .opacity(alpha)
                        .position(pos)
                }
            }
        }
        .frame(width: w, height: h)
    }

    // MARK: - 4. 语言页

    private func enterLanguage() {
        greetingOpacity = 0
        greetingOffset = 24
        periodOpacity = 0
        capsuleOpacity = 0
        capsuleOffset = 14
        completeOpacity = 0
        completeScale = 0.88
        withAnimation(.timingCurve(0, 0, 0.2, 1, duration: 0.52)) {
            greetingOpacity = 1
            greetingOffset = 14
        }
        withAnimation(.easeInOut(duration: 0.5).delay(0.34)) {
            periodOpacity = 1
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.12) {
            withAnimation(.timingCurve(0, 0, 0.2, 1, duration: 0.46)) {
                greetingOffset = 0
                capsuleOpacity = 1
                capsuleOffset = 0
            }
            withAnimation(.spring(response: 0.44, dampingFraction: 0.72).delay(0.05)) {
                completeOpacity = 1
                completeScale = 1
            }
        }
    }

    private var currentGreeting: String {
        languages.first(where: { $0.code == selectedLang })?.greeting ?? "你好，摄影师"
    }

    private func languageView(w: CGFloat, h: CGFloat) -> some View {
        ZStack {
            VStack(spacing: 30) {
                HStack(spacing: 0) {
                    Text(currentGreeting)
                        .font(.system(size: 26, weight: .semibold))
                        .foregroundColor(.white)
                    Text("。")
                        .font(.system(size: 26, weight: .semibold))
                        .foregroundColor(hexColor(0xE8323A))
                        .opacity(periodOpacity)
                }
                .shadow(color: .black.opacity(0.6), radius: 8)
                .opacity(greetingOpacity * greetingSwapOpacity)
                .offset(y: greetingOffset + greetingSwapOffset)

                // 语言胶囊条
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(languages) { lang in
                            langChip(lang)
                        }
                    }
                    .padding(.horizontal, 18)
                }
                .frame(width: min(540, w * 0.72), height: 56)
                .background(
                    Capsule().fill(Color.black.opacity(0.48))
                )
                .overlay(Capsule().stroke(Color.white.opacity(0.18), lineWidth: 1))
                .opacity(capsuleOpacity)
                .offset(y: capsuleOffset)
            }
            .position(x: w / 2, y: h * 0.44)

            // 擦雪提示（呼吸）
            TimelineView(.animation) { timeline in
                let t: Double = timeline.date.timeIntervalSince1970
                let breathe: Double = 0.5 + 0.5 * sin(t / 0.78 * Double.pi)
                Text(settings.t("❄ 用手擦掉雪", "❄ Wipe the snow"))
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundColor(.white.opacity(0.75 + breathe * 0.25))
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    .background(Capsule().fill(Color.black.opacity(0.42)))
                    .overlay(Capsule().stroke(Color.white.opacity(0.25 + breathe * 0.3), lineWidth: 1))
                    .scaleEffect(0.985 + breathe * 0.05)
                    .opacity(capsuleOpacity * (0.6 + breathe * 0.4))
            }
            .position(x: w / 2, y: h - 42)

            // 完成按钮
            VStack {
                Spacer()
                HStack {
                    Spacer()
                    Button {
                        haptic(.medium)
                        SoundEngine.shared.click(respectSilent: settings.respectSilent)
                        withAnimation(.easeOut(duration: 0.32)) {
                            stage = .tour
                            tourPage = 0
                        }
                    } label: {
                        Text(settings.t("完成", "Done"))
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundColor(.white)
                            .padding(.horizontal, 26)
                            .padding(.vertical, 12)
                            .background(
                                Capsule().fill(LinearGradient(
                                    colors: [hexColor(0xF04A50), hexColor(0xC8141E)],
                                    startPoint: .top, endPoint: .bottom))
                            )
                            .shadow(color: hexColor(0xD62027).opacity(0.5), radius: 12)
                    }
                    .buttonStyle(.plain)
                    .opacity(completeOpacity)
                    .scaleEffect(completeScale)
                    .padding(20)
                }
            }
        }
        .frame(width: w, height: h)
    }

    private func langChip(_ lang: LangOption) -> some View {
        let selected: Bool = lang.code == selectedLang
        let weight: Font.Weight = selected ? .bold : .regular
        let textColor: Color = selected ? .white : Color.white.opacity(0.55)
        let fillColor: Color = selected ? Color.white.opacity(0.16) : Color.clear
        let strokeColor: Color = selected ? Color.white.opacity(0.75) : Color.white.opacity(0.14)
        return Text(lang.label)
            .font(.system(size: 14, weight: weight))
            .foregroundColor(textColor)
            .padding(.horizontal, 16)
            .padding(.vertical, 9)
            .background(Capsule().fill(fillColor))
            .overlay(Capsule().stroke(strokeColor, lineWidth: 1))
            .onTapGesture { selectLanguage(lang.code) }
    }

    private func selectLanguage(_ code: String) {
        guard code != selectedLang else { return }
        haptic(.light)
        SoundEngine.shared.click(respectSilent: settings.respectSilent)
        withAnimation(.easeOut(duration: 0.115)) {
            greetingSwapOpacity = 0
            greetingSwapOffset = -6
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
            selectedLang = code
            settings.language = (code == "en") ? "en" : "zh"
            greetingSwapOffset = 8
            withAnimation(.timingCurve(0, 0, 0.2, 1, duration: 0.22)) {
                greetingSwapOpacity = 1
                greetingSwapOffset = 0
            }
        }
    }

    // MARK: - 5. 功能导览

    private func tourView(w: CGFloat, h: CGFloat) -> some View {
        ZStack {
            Color.black.opacity(0.55).ignoresSafeArea()
            Group {
                switch tourPage {
                case 0:
                    VStack(spacing: 18) {
                        WinterCardView(seed: 3)
                            .frame(width: min(w * 0.82, 720), height: min(w * 0.82, 720) * 24 / 65)
                            .clipShape(RoundedRectangle(cornerRadius: 14))
                            .overlay(RoundedRectangle(cornerRadius: 14)
                                .stroke(Color.white.opacity(0.25), lineWidth: 1))
                        Text("XPAN · 65:24")
                            .font(.system(size: 22, weight: .semibold, design: .serif))
                            .italic()
                            .foregroundColor(.white)
                        Text(settings.t("宽幅全景，一眼望尽山河", "Panoramic width, endless horizon"))
                            .font(.system(size: 14))
                            .foregroundColor(.white.opacity(0.65))
                    }
                case 1:
                    VStack(spacing: 18) {
                        HStack(spacing: 14) {
                            ForEach(0..<3, id: \.self) { i in
                                WinterCardView(seed: 10 + i * 7)
                                    .frame(width: w * 0.24, height: w * 0.24 * 0.75)
                                    .clipShape(RoundedRectangle(cornerRadius: 12))
                                    .overlay(RoundedRectangle(cornerRadius: 12)
                                        .stroke(Color.white.opacity(0.25), lineWidth: 1))
                            }
                        }
                        Text("X2D II · 4:3 / 16:9")
                            .font(.system(size: 22, weight: .semibold, design: .serif))
                            .italic()
                            .foregroundColor(.white)
                        Text(settings.t("中画幅质感，红 H 快门", "Medium-format feel, red H shutter"))
                            .font(.system(size: 14))
                            .foregroundColor(.white.opacity(0.65))
                    }
                case 2:
                    VStack(spacing: 20) {
                        Text(settings.t("拍摄模式", "Shooting modes"))
                            .font(.system(size: 22, weight: .semibold))
                            .foregroundColor(.white)
                        HStack(spacing: 12) {
                            ForEach([ShootMode.fast, .normal, .hq], id: \.self) { mode in
                                tourModeCard(mode)
                            }
                        }
                        HStack(spacing: 12) {
                            ForEach([ShootMode.night, .longExposure], id: \.self) { mode in
                                tourModeCard(mode)
                            }
                        }
                    }
                default:
                    VStack(spacing: 16) {
                        Wordmark(size: 26)
                        Text("REAL DETAILS")
                            .font(.system(size: 17, weight: .medium, design: .serif))
                            .italic()
                            .kerning(3)
                            .foregroundColor(.white.opacity(0.9))
                        Text(settings.t("真实细节，自有光芒。", "Real details, your own light."))
                            .font(.system(size: 15))
                            .foregroundColor(.white.opacity(0.65))
                    }
                }
            }
            .opacity(tourOpacity)
            .offset(x: tourOffset)

            VStack {
                Spacer()
                HStack {
                    HStack(spacing: 6) {
                        ForEach(0..<4, id: \.self) { i in
                            Circle()
                                .fill(i == tourPage ? hexColor(0xE8323A) : Color.white.opacity(0.3))
                                .frame(width: 6, height: 6)
                        }
                    }
                    Spacer()
                    Text(settings.t("轻触任意处继续 ›", "Tap anywhere to continue ›"))
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(.white.opacity(0.75))
                }
                .padding(22)
            }
        }
        .frame(width: w, height: h)
        .contentShape(Rectangle())
        .onTapGesture { advanceTour() }
        .onAppear {
            if tourPage == 3 { scheduleTourEnd() }
        }
    }

    private func tourModeCard(_ mode: ShootMode) -> some View {
        VStack(spacing: 8) {
            Image(systemName: mode.icon)
                .font(.system(size: 22))
                .foregroundColor(hexColor(0xFF8A2A))
            Text(mode.title)
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(.white)
            Text(mode.subtitle)
                .font(.system(size: 11))
                .foregroundColor(.white.opacity(0.55))
        }
        .frame(width: 168, height: 92)
        .background(RoundedRectangle(cornerRadius: 16).fill(Color.white.opacity(0.07)))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(Color.white.opacity(0.16), lineWidth: 1))
    }

    private func advanceTour() {
        haptic(.light)
        if tourPage >= 3 {
            withAnimation(.easeOut(duration: 0.3)) { stage = .modeSelect }
            return
        }
        withAnimation(.easeOut(duration: 0.24)) {
            tourOpacity = 0
            tourOffset = -26
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.24) {
            tourPage += 1
            tourOffset = 28
            withAnimation(.timingCurve(0, 0, 0.2, 1, duration: 0.38)) {
                tourOpacity = 1
                tourOffset = 0
            }
            if tourPage == 3 { scheduleTourEnd() }
        }
    }

    private func scheduleTourEnd() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.4) {
            if stage == .tour, tourPage == 3 {
                withAnimation(.easeOut(duration: 0.3)) { stage = .modeSelect }
            }
        }
    }

    // MARK: - 6. 选模式

    private func modeSelectView(w: CGFloat, h: CGFloat) -> some View {
        VStack(spacing: 26) {
            Text(settings.t("选择模式", "Choose mode"))
                .font(.system(size: 23, weight: .semibold))
                .foregroundColor(.white)
            HStack(spacing: 18) {
                modeCard(.xpan, label: "XPan 64:24")
                modeCard(.x2d, label: "X2D 4:3")
            }
        }
        .frame(width: w, height: h)
        .background(Color.black.opacity(0.72))
    }

    private func modeCard(_ mode: BodyMode, label: String) -> some View {
        Button {
            haptic(.medium)
            SoundEngine.shared.chime(respectSilent: settings.respectSilent)
            selectedMode = mode
            withAnimation(.easeOut(duration: 0.3)) {
                stage = .luna
                lunaPage = 0
            }
        } label: {
            VStack(spacing: 14) {
                CameraIllustration(kind: mode)
                    .frame(width: 184, height: 116)
                Text(label)
                    .font(.system(size: 15.5, weight: .semibold))
                    .foregroundColor(.white)
            }
            .padding(16)
            .frame(width: 236)
            .background(RoundedRectangle(cornerRadius: 22).fill(Color.white.opacity(0.06)))
            .overlay(RoundedRectangle(cornerRadius: 22).stroke(Color.white.opacity(0.2), lineWidth: 1))
        }
        .buttonStyle(.plain)
    }

    // MARK: - 7. LUNA 亮点

    private func lunaView(w: CGFloat, h: CGFloat) -> some View {
        ZStack {
            Color.black.opacity(0.66).ignoresSafeArea()
            VStack(spacing: 20) {
                HStack(spacing: 0) {
                    Text("luna")
                        .font(.system(size: 30, weight: .medium, design: .serif))
                        .italic()
                        .foregroundColor(.white)
                    Circle()
                        .fill(hexColor(0xE8323A))
                        .frame(width: 8, height: 8)
                        .offset(y: 8)
                }

                switch lunaPage {
                case 0:
                    HStack(spacing: 16) {
                        lunaCard(icon: "viewfinder",
                                 title: "LUNA.FR",
                                 desc: settings.t("智能构图引导", "Smart framing guide"))
                        lunaCard(icon: "sparkle",
                                 title: settings.t("光圈星芒", "Aperture starburst"),
                                 desc: "f/1.8 · f/2.8 · f/4")
                    }
                case 1:
                    VStack(spacing: 12) {
                        ZStack {
                            WinterCardView(seed: 21)
                                .overlay(Color.black.opacity(0.45))
                            WinterCardView(seed: 21)
                                .mask(
                                    HStack(spacing: 0) {
                                        Rectangle().frame(width: w * 0.52 * hdrSplit)
                                        Spacer(minLength: 0)
                                    }
                                )
                            Rectangle()
                                .fill(Color.white)
                                .frame(width: 2)
                                .offset(x: (hdrSplit - 0.5) * w * 0.52)
                            Circle()
                                .fill(Color.white)
                                .frame(width: 26, height: 26)
                                .overlay(Image(systemName: "chevron.left.chevron.right")
                                    .font(.system(size: 11, weight: .bold))
                                    .foregroundColor(.black))
                                .offset(x: (hdrSplit - 0.5) * w * 0.52)
                        }
                        .frame(width: w * 0.52, height: h * 0.42)
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                        .gesture(
                            DragGesture(minimumDistance: 0)
                                .onChanged { value in
                                    hdrSplit = min(max(value.location.x / (w * 0.52), 0.05), 0.95)
                                }
                        )
                        Text(settings.t("LUNA AI · HDR 拖动对比", "LUNA AI · HDR — drag to compare"))
                            .font(.system(size: 14, weight: .medium))
                            .foregroundColor(.white.opacity(0.8))
                    }
                default:
                    VStack(spacing: 14) {
                        Text(settings.t("一切就绪", "All set"))
                            .font(.system(size: 24, weight: .semibold))
                            .foregroundColor(.white)
                        Text(settings.t("滤镜、夜景、星芒都已上膛", "Filters, night mode and starburst ready"))
                            .font(.system(size: 14))
                            .foregroundColor(.white.opacity(0.65))
                    }
                }

                if lunaPage < 2 {
                    Button {
                        haptic(.light)
                        withAnimation(.easeOut(duration: 0.28)) { lunaPage += 1 }
                    } label: {
                        Text(settings.t("继续 ›", "Continue ›"))
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundColor(.white)
                            .padding(.horizontal, 30)
                            .padding(.vertical, 12)
                            .background(Capsule().fill(Color.white.opacity(0.14)))
                            .overlay(Capsule().stroke(Color.white.opacity(0.3), lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                } else {
                    Button {
                        haptic(.heavy)
                        finish()
                    } label: {
                        Text(settings.t("开始拍摄 ›", "Start shooting ›"))
                            .font(.system(size: 16, weight: .bold))
                            .foregroundColor(.white)
                            .padding(.horizontal, 36)
                            .padding(.vertical, 14)
                            .background(Capsule().fill(LinearGradient(
                                colors: [hexColor(0xF04A50), hexColor(0xC8141E)],
                                startPoint: .top, endPoint: .bottom)))
                            .shadow(color: hexColor(0xD62027).opacity(0.55), radius: 16)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .frame(width: w, height: h)
    }

    private func lunaCard(icon: String, title: String, desc: String) -> some View {
        VStack(spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 30))
                .foregroundColor(hexColor(0xFF8A2A))
            Text(title)
                .font(.system(size: 17, weight: .semibold))
                .foregroundColor(.white)
            Text(desc)
                .font(.system(size: 12.5))
                .foregroundColor(.white.opacity(0.6))
        }
        .frame(width: 230, height: 140)
        .background(RoundedRectangle(cornerRadius: 18).fill(Color.white.opacity(0.07)))
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(Color.white.opacity(0.16), lineWidth: 1))
    }

    // MARK: - 结束

    private func finish() {
        stage = .exiting
        withAnimation(.easeInOut(duration: 0.25)) {
            blackOpacity = 1
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.28) {
            onFinish(selectedMode)
        }
    }
}

