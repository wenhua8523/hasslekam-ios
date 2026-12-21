import SwiftUI

enum X2DBootState {
    case none
    case waitingPower
    case playing(Date)
}

struct X2DView: View {
    @ObservedObject var camera: CameraManager
    @ObservedObject var settings: SettingsStore
    var actions: CameraActions
    var thumbnail: UIImage? = nil
    var focalID: String = "23"
    var doubleOverlay: UIImage? = nil
    var bootState: X2DBootState = .none
    var batteryLevel: Double = 0.8
    var remaining: Int = 999

    @State private var evDragStart: Double? = nil

    var body: some View {
        GeometryReader { geo in
            let s = min(geo.size.width / 958, geo.size.height / 438)
            ZStack {
                LinearGradient(
                    colors: settings.mossGreen
                        ? [hexColor(0x5E6B5A), hexColor(0x414D3E), hexColor(0x323B30)]
                        : [hexColor(0x8E8E93), hexColor(0x6E6E73), hexColor(0x55555A)],
                    startPoint: .topLeading, endPoint: .bottomTrailing)
                    .ignoresSafeArea()

                canvas(scale: s)
                    .frame(width: 958 * s, height: 438 * s)
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .animation(.easeInOut(duration: 0.45), value: settings.x2d169)
            .animation(.easeInOut(duration: 0.35), value: settings.mossGreen)
        }
    }

    private func canvas(scale s: CGFloat) -> some View {
        // 取景框（设计坐标）
        let vfW: CGFloat = 452
        let vfH: CGFloat = settings.x2d169 ? vfW * 9 / 16 : vfW * 3 / 4
        let vfX: CGFloat = 80
        let vfAreaY: CGFloat = 28
        let vfAreaH: CGFloat = 339
        let vfY = vfAreaY + (vfAreaH - vfH) / 2
        let vfCenterX = vfX + vfW / 2
        let vfCenterY = vfY + vfH / 2

        return ZStack {
            // 左侧金属板
            RoundedRectangle(cornerRadius: 26 * s)
                .fill(LinearGradient(
                    colors: settings.mossGreen
                        ? [hexColor(0x6B7A66), hexColor(0x49543F)]
                        : [hexColor(0xB9B9BE), hexColor(0x7E7E84)],
                    startPoint: .top, endPoint: .bottom))
                .frame(width: 492 * s, height: 406 * s)
                .position(x: (60 + 246) * s, y: (12 + 203) * s)
                .shadow(color: .black.opacity(0.45), radius: 12 * s, y: 5 * s)

            // 取景 bezel
            RoundedRectangle(cornerRadius: 16 * s)
                .fill(Color.black)
                .frame(width: (vfW + 20) * s, height: (vfAreaH + 16) * s)
                .position(x: vfCenterX * s, y: (vfAreaY + vfAreaH / 2) * s)

            ViewfinderView(camera: camera, settings: settings, cornerRadius: 10 * s,
                           doubleOverlay: doubleOverlay, onFocus: actions.focusDone)
                .frame(width: vfW * s, height: vfH * s)
                .position(x: vfCenterX * s, y: vfCenterY * s)

            hud(scale: s, vfX: vfX, vfY: vfY, vfW: vfW, vfH: vfH)

            // 开机层
            switch bootState {
            case .none:
                EmptyView()
            case .waitingPower:
                X2DPowerWaitView(cornerRadius: 10 * s,
                                 hint: settings.t("长按红色电源钮开机", "Hold the red power button"))
                    .frame(width: vfW * s, height: vfH * s)
                    .position(x: vfCenterX * s, y: vfCenterY * s)
            case .playing(let start):
                X2DBootView(start: start, cornerRadius: 10 * s)
                    .frame(width: vfW * s, height: vfH * s)
                    .position(x: vfCenterX * s, y: vfCenterY * s)
            }

            // 取景下方黑条字标
            ZStack {
                RoundedRectangle(cornerRadius: 8 * s).fill(Color.black)
                Wordmark(size: 19 * s, color: .white)
            }
            .frame(width: vfW * s, height: 40 * s)
            .position(x: vfCenterX * s, y: (367 + 20) * s)

            // 左侧边键
            VStack(spacing: 16 * s) {
                CircleIconButton(icon: "gearshape.fill", size: 38 * s, action: actions.openSettings)
                CircleIconButton(icon: settings.flash.icon, size: 38 * s,
                                 active: settings.flash != .off) {
                    settings.flash = settings.flash.next
                }
                CapsuleChip(text: "HDR", active: settings.hdr != .off, fontSize: 11 * s) {
                    settings.hdr = settings.hdr.next
                }
                CircleIconButton(icon: "arrow.triangle.2.circlepath.camera.fill", size: 38 * s,
                                 action: actions.toggleFront)
            }
            .position(x: 30 * s, y: 219 * s)

            // 中间竖排四键
            middleKeys(scale: s)
                .position(x: 576 * s, y: 219 * s)

            // 右侧皮革手柄
            LeatherView(base: settings.mossGreen ? hexColor(0x2E382C) : hexColor(0x171719),
                        cornerRadius: 38 * s)
                .frame(width: 344 * s, height: 410 * s)
                .position(x: (600 + 172) * s, y: (14 + 205) * s)
                .shadow(color: .black.opacity(0.5), radius: 14 * s, y: 6 * s)

            gripContents(scale: s)
        }
    }

    // MARK: HUD

    private func hud(scale s: CGFloat, vfX: CGFloat, vfY: CGFloat,
                     vfW: CGFloat, vfH: CGFloat) -> some View {
        ZStack {
            // 左上场景徽标
            HStack(spacing: 5 * s) {
                Image(systemName: settings.shootMode.icon)
                    .font(.system(size: 11 * s, weight: .semibold))
                Text(settings.shootMode.title)
                    .font(.system(size: 11.5 * s, weight: .semibold))
            }
            .foregroundColor(.white)
            .padding(.horizontal, 10 * s)
            .padding(.vertical, 5 * s)
            .background(Capsule().fill(Color.black.opacity(0.45)))
            .position(x: (vfX + 74) * s, y: (vfY + 24) * s)

            // 右上电池 / ISO / AF-C
            HStack(spacing: 9 * s) {
                HStack(spacing: 3 * s) {
                    Image(systemName: batteryIcon)
                        .font(.system(size: 13 * s))
                    Text("\(Int(batteryLevel * 100))%")
                        .font(.system(size: 11 * s, weight: .medium, design: .monospaced))
                }
                Text("ISO \(Int(camera.iso))")
                    .font(.system(size: 11 * s, weight: .semibold, design: .monospaced))
                Text("AF-C")
                    .font(.system(size: 11 * s, weight: .semibold, design: .monospaced))
                    .foregroundColor(hexColor(0x3ED97A))
            }
            .foregroundColor(.white)
            .padding(.horizontal, 10 * s)
            .padding(.vertical, 5 * s)
            .background(Capsule().fill(Color.black.opacity(0.45)))
            .position(x: (vfX + vfW - 108) * s, y: (vfY + 24) * s)

            // 底部信息行
            HStack {
                Text("P  \(String(format: "%+.1f", settings.evBias)) EV")
                    .font(.system(size: 13 * s, weight: .semibold, design: .monospaced))
                Spacer()
                Text("\(settings.starburst.title)   \(camera.exposureText)")
                    .font(.system(size: 13 * s, weight: .semibold, design: .monospaced))
                Spacer()
                Text("\(remaining)")
                    .font(.system(size: 13 * s, weight: .semibold, design: .monospaced))
            }
            .foregroundColor(.white)
            .shadow(color: .black.opacity(0.7), radius: 3)
            .frame(width: (vfW - 36) * s)
            .position(x: (vfX + vfW / 2) * s, y: (vfY + vfH - 24) * s)

            if settings.levelOn {
                LevelIndicator()
                    .scaleEffect(s)
                    .position(x: (vfX + vfW / 2) * s, y: (vfY + vfH - 56) * s)
            }
        }
        .allowsHitTesting(false)
    }

    private var batteryIcon: String {
        if batteryLevel > 0.75 { return "battery.100" }
        if batteryLevel > 0.5 { return "battery.75" }
        if batteryLevel > 0.25 { return "battery.50" }
        return "battery.25"
    }

    // MARK: 中间四键

    private func middleKeys(scale s: CGFloat) -> some View {
        VStack(spacing: 18 * s) {
            CapsuleChip(text: "XPAN", fontSize: 10.5 * s) {
                actions.switchBody(.xpan)
            }
            CircleIconButton(icon: "camera.filters", size: 46 * s, action: actions.openFilters)
            CircleIconButton(icon: "slider.horizontal.3", size: 46 * s, action: actions.openEdit)
            Button(action: { haptic(.light); actions.openReview() }) {
                Group {
                    if let thumbnail {
                        Image(uiImage: thumbnail).resizable().scaledToFill()
                    } else {
                        ZStack {
                            Color.black.opacity(0.45)
                            Image(systemName: "photo")
                                .foregroundColor(.white.opacity(0.8))
                        }
                    }
                }
                .frame(width: 46 * s, height: 46 * s)
                .clipShape(Circle())
                .overlay(Circle().stroke(Color.white.opacity(0.35), lineWidth: 1))
            }
            .buttonStyle(.plain)

            Button(action: { haptic(.light); actions.openModeMenu() }) {
                VStack(spacing: 8 * s) {
                    Text("X2D II")
                        .font(.system(size: 13 * s, weight: .bold, design: .serif))
                        .italic()
                        .kerning(1.5 * s)
                        .foregroundColor(hexColor(0xFF8A2A))
                        .rotationEffect(.degrees(-90))
                        .frame(width: 26 * s, height: 64 * s)
                    Circle()
                        .fill(hexColor(0xE8323A))
                        .frame(width: 7 * s, height: 7 * s)
                }
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: 手柄内容

    private func gripContents(scale s: CGFloat) -> some View {
        let isWaiting: Bool = {
            if case .waitingPower = bootState { return true }
            return false
        }()
        return ZStack {
            // LUT 圆钮
            Button(action: { haptic(.light); actions.openFilters() }) {
                ZStack {
                    Circle().fill(Color.white.opacity(0.1))
                    Circle().stroke(Color.white.opacity(0.35), lineWidth: 1)
                    Text("LUT")
                        .font(.system(size: 13 * s, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                }
                .frame(width: 54 * s, height: 54 * s)
            }
            .buttonStyle(.plain)
            .position(x: 652 * s, y: 66 * s)

            // EV 拨轮
            evDial(scale: s)
                .position(x: 774 * s, y: 66 * s)

            // 星芒钮
            Button {
                haptic(.light)
                settings.starburst = settings.starburst.next
            } label: {
                VStack(spacing: 2 * s) {
                    Image(systemName: "sparkle")
                        .font(.system(size: 19 * s, weight: .medium))
                        .foregroundColor(settings.starburst.rays > 0 ? hexColor(0xFF8A2A) : .white)
                    Text(settings.starburst.title)
                        .font(.system(size: 10 * s, weight: .semibold, design: .monospaced))
                        .foregroundColor(.white.opacity(0.8))
                }
                .frame(width: 54 * s, height: 54 * s)
                .background(Circle().fill(Color.white.opacity(0.1)))
                .overlay(Circle().stroke(Color.white.opacity(0.35), lineWidth: 1))
            }
            .buttonStyle(.plain)
            .position(x: 896 * s, y: 66 * s)

            // 模式下拉胶囊
            Button(action: { haptic(.light); actions.openModeMenu() }) {
                HStack(spacing: 8 * s) {
                    Image(systemName: settings.shootMode.icon)
                        .font(.system(size: 13 * s))
                    Text(settings.shootMode.title)
                        .font(.system(size: 14 * s, weight: .semibold))
                    Image(systemName: "chevron.down")
                        .font(.system(size: 11 * s, weight: .bold))
                }
                .foregroundColor(.white)
                .frame(width: 196 * s, height: 42 * s)
                .background(Capsule().fill(Color.white.opacity(0.12)))
                .overlay(Capsule().stroke(Color.white.opacity(0.3), lineWidth: 1))
            }
            .buttonStyle(.plain)
            .position(x: 774 * s, y: 130 * s)

            // 焦段圆钮 60 / 23 / 14
            VStack(spacing: 14 * s) {
                ForEach(["60", "23", "14"], id: \.self) { id in
                    if let option = focalOptions.first(where: { $0.id == id }) {
                        focalButton(option, scale: s)
                    }
                }
            }
            .position(x: 656 * s, y: 268 * s)

            // 定时钮
            Button {
                haptic(.light)
                settings.timerSeconds = settings.timerSeconds == 0 ? 3
                    : (settings.timerSeconds == 3 ? 10 : 0)
            } label: {
                VStack(spacing: 1 * s) {
                    Image(systemName: "timer")
                        .font(.system(size: 16 * s))
                    Text(settings.timerSeconds == 0 ? "OFF" : "\(settings.timerSeconds)s")
                        .font(.system(size: 9.5 * s, weight: .bold, design: .monospaced))
                }
                .foregroundColor(settings.timerSeconds > 0 ? hexColor(0xFF8A2A) : .white.opacity(0.85))
                .frame(width: 48 * s, height: 48 * s)
                .background(Circle().fill(Color.white.opacity(0.08)))
                .overlay(Circle().stroke(Color.white.opacity(0.25), lineWidth: 0.8))
            }
            .buttonStyle(.plain)
            .position(x: 726 * s, y: 196 * s)

            // 小红点指示
            Circle()
                .fill(hexColor(0xE8323A))
                .frame(width: 9 * s, height: 9 * s)
                .shadow(color: hexColor(0xE8323A).opacity(0.8), radius: 4 * s)
                .position(x: 726 * s, y: 262 * s)

            // 大快门（红 H 标 / 电源钮）
            ShutterButton(diameter: 96 * s,
                          isPowerMode: isWaiting,
                          action: actions.shutter,
                          onPowerLongPress: actions.powerLongPress)
                .position(x: 824 * s, y: 268 * s)

            // 凹刻字
            VStack(alignment: .leading, spacing: 3 * s) {
                Text("X2D II")
                    .font(.system(size: 15 * s, weight: .semibold, design: .serif))
                    .italic()
                    .kerning(2 * s)
                Text("HANDMADE IN SWEDEN")
                    .font(.system(size: 8.5 * s, weight: .medium))
                    .kerning(2.2 * s)
            }
            .foregroundColor(Color.white.opacity(0.42))
            .shadow(color: .black.opacity(0.8), radius: 0.6, y: 1)
            .frame(width: 210 * s, alignment: .leading)
            .position(x: 724 * s, y: 392 * s)
        }
    }

    private func focalButton(_ option: FocalOption, scale s: CGFloat) -> some View {
        let selected: Bool = option.id == focalID
        let textColor: Color = selected ? hexColor(0xFF8A2A) : .white
        let fillColor: Color = Color.white.opacity(selected ? 0.16 : 0.08)
        let strokeColor: Color = selected ? hexColor(0xFF8A2A) : Color.white.opacity(0.28)
        let strokeWidth: CGFloat = selected ? 2 : 1
        return Button {
            haptic(.light)
            actions.selectFocal(option)
        } label: {
            VStack(spacing: 0) {
                Text(option.mmLabel)
                    .font(.system(size: 17 * s, weight: .bold, design: .rounded))
                Text("mm")
                    .font(.system(size: 9 * s, weight: .medium))
                    .opacity(0.75)
            }
            .foregroundColor(textColor)
            .frame(width: 56 * s, height: 56 * s)
            .background(Circle().fill(fillColor))
            .overlay(Circle().stroke(strokeColor, lineWidth: strokeWidth))
        }
        .buttonStyle(.plain)
        .disabled(camera.isSwitchingLens)
    }

    private func evDial(scale s: CGFloat) -> some View {
        let ev = settings.evBias
        return ZStack {
            RoundedRectangle(cornerRadius: 14 * s)
                .fill(Color.white.opacity(0.08))
            RoundedRectangle(cornerRadius: 14 * s)
                .stroke(Color.white.opacity(0.22), lineWidth: 0.8)
            // 刻度
            HStack(spacing: 0) {
                ForEach(0..<25, id: \.self) { i in
                    Rectangle()
                        .fill(Color.white.opacity(i % 4 == 0 ? 0.9 : 0.4))
                        .frame(width: 1.4 * s, height: (i % 4 == 0 ? 16 : 9) * s)
                        .frame(maxWidth: .infinity)
                }
            }
            .padding(.horizontal, 12 * s)
            .offset(y: 8 * s)
            // 中央 EV 标记
            VStack(spacing: 1 * s) {
                Text("EV \(String(format: "%+.1f", ev))")
                    .font(.system(size: 12 * s, weight: .bold, design: .monospaced))
                    .foregroundColor(hexColor(0xFF8A2A))
                Image(systemName: "arrowtriangle.down.fill")
                    .font(.system(size: 8 * s))
                    .foregroundColor(hexColor(0xFF8A2A))
            }
            .offset(y: -12 * s)
        }
        .frame(width: 172 * s, height: 56 * s)
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 2)
                .onChanged { value in
                    if evDragStart == nil { evDragStart = settings.evBias }
                    let start = evDragStart ?? 0
                    let delta = Double(value.translation.width) / Double(172 * s) * 4
                    let stepped = (start + delta) * 10
                    settings.evBias = min(max(stepped.rounded() / 10, -3), 3)
                }
                .onEnded { _ in evDragStart = nil }
        )
        .onTapGesture(count: 2) {
            settings.evBias = 0
            haptic(.light)
        }
    }
}
