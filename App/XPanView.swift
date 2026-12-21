import SwiftUI

struct XPanView: View {
    @ObservedObject var camera: CameraManager
    @ObservedObject var settings: SettingsStore
    var actions: CameraActions
    var thumbnail: UIImage? = nil
    var focalID: String = "23"
    var doubleOverlay: UIImage? = nil
    @State private var evDragStart: Double? = nil

    private var dark: Bool { !settings.lightTheme }
    private var bgColors: [Color] {
        settings.lightTheme
            ? [hexColor(0xEDEAE4), hexColor(0xD8D4CC)]
            : [hexColor(0x26262A), hexColor(0x1F1F21), hexColor(0x171719)]
    }
    private var ink: Color { dark ? .white : hexColor(0x222226) }

    var body: some View {
        GeometryReader { geo in
            if settings.classic {
                classicLayout(w: geo.size.width, h: geo.size.height)
            } else {
                modernLayout(w: geo.size.width, h: geo.size.height)
            }
        }
    }

    // MARK: Classic

    private func classicLayout(w: CGFloat, h: CGFloat) -> some View {
        let rightColW: CGFloat = 108
        let vfW = min(w - rightColW - 30, (h - 108) * 2.7083)
        let vfH = vfW / 2.7083
        let vfX: CGFloat = 16
        let vfY = (h - vfH) / 2
        let vfCenterX = vfX + vfW / 2
        let vfCenterY = vfY + vfH / 2
        let colX = vfX + vfW + rightColW / 2 + 6

        return ZStack {
            LinearGradient(colors: bgColors, startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()

            // 金属包边
            RoundedRectangle(cornerRadius: 11)
                .fill(LinearGradient(colors: [hexColor(0x8A8A90), hexColor(0x3A3A3E), hexColor(0x6A6A70)],
                                     startPoint: .topLeading, endPoint: .bottomTrailing))
                .frame(width: vfW + 10, height: vfH + 10)
                .position(x: vfCenterX, y: vfCenterY)
                .shadow(color: .black.opacity(0.5), radius: 10, y: 4)

            ViewfinderView(camera: camera, settings: settings, cornerRadius: 7,
                           doubleOverlay: doubleOverlay, onFocus: actions.focusDone)
                .frame(width: vfW, height: vfH)
                .position(x: vfCenterX, y: vfCenterY)

            // 取景内叠加
            evScale(height: vfH * 0.6)
                .position(x: vfX + 30, y: vfCenterY)
            focalLadder
                .position(x: vfX + vfW - 34, y: vfCenterY)
            Text(settings.shootMode.title.uppercased())
                .font(.system(size: 10, weight: .semibold, design: .monospaced))
                .foregroundColor(.white.opacity(0.85))
                .padding(.horizontal, 8).padding(.vertical, 4)
                .background(Capsule().fill(Color.black.opacity(0.4)))
                .position(x: vfX + 62, y: vfY + 20)
            if settings.levelOn {
                LevelIndicator()
                    .position(x: vfCenterX, y: vfY + vfH - 22)
            }

            // 顶部铭牌
            VStack(spacing: 2) {
                Wordmark(size: 16, color: dark ? hexColor(0xD8D2C4) : hexColor(0x3A362E))
                Rectangle()
                    .fill(LinearGradient(colors: [.clear, hexColor(0xC6A460), .clear],
                                         startPoint: .leading, endPoint: .trailing))
                    .frame(width: 190, height: 1)
            }
            .position(x: vfCenterX, y: 27)

            // 左上三钮
            HStack(spacing: 10) {
                CircleIconButton(icon: "gearshape.fill", size: 36, dark: dark,
                                 action: actions.openSettings)
                CircleIconButton(icon: settings.flash.icon, size: 36,
                                 active: settings.flash != .off, dark: dark) {
                    settings.flash = settings.flash.next
                }
                CircleIconButton(icon: settings.lightTheme ? "moon.fill" : "sun.max.fill",
                                 size: 36, dark: dark) {
                    settings.lightTheme.toggle()
                }
            }
            .position(x: 82, y: 27)

            // 右上组
            topRightGroup
                .position(x: w - 118, y: 27)

            // 左下前后摄
            CircleIconButton(icon: "arrow.triangle.2.circlepath.camera.fill", size: 38, dark: dark,
                             action: actions.toggleFront)
                .position(x: 34, y: h - 30)

            // 底部中央场景/模式胶囊
            CapsuleChip(text: "XPAN · 65:24 · \(settings.shootMode.title)",
                        dark: dark, fontSize: 11.5, action: actions.openModeMenu)
                .position(x: vfCenterX, y: h - 28)

            // 右下 HDR
            CapsuleChip(text: settings.hdr.title, active: settings.hdr != .off,
                        dark: dark, fontSize: 12) {
                settings.hdr = settings.hdr.next
            }
            .position(x: colX, y: h - 28)

            // 右侧竖列
            rightColumn(shutterDiameter: h * 0.19)
                .position(x: colX, y: h / 2 - 6)
        }
        .frame(width: w, height: h)
    }

    // MARK: Modern

    private func modernLayout(w: CGFloat, h: CGFloat) -> some View {
        ZStack {
            Color.black.ignoresSafeArea()
            ViewfinderView(camera: camera, settings: settings, cornerRadius: 0,
                           doubleOverlay: doubleOverlay, onFocus: actions.focusDone)
                .frame(width: w, height: h)

            evScale(height: h * 0.52)
                .position(x: 34, y: h / 2)

            HStack(spacing: 10) {
                CircleIconButton(icon: "gearshape.fill", size: 38, action: actions.openSettings)
                CircleIconButton(icon: settings.flash.icon, size: 38,
                                 active: settings.flash != .off) {
                    settings.flash = settings.flash.next
                }
                CircleIconButton(icon: "arrow.triangle.2.circlepath.camera.fill", size: 38,
                                 action: actions.toggleFront)
            }
            .position(x: 86, y: 34)

            CapsuleChip(text: "\(settings.shootMode.title) · 65:24", fontSize: 12,
                        action: actions.openModeMenu)
                .position(x: w / 2, y: 34)

            topRightGroup
                .position(x: w - 118, y: 34)

            // 焦段 pills
            HStack(spacing: 8) {
                ForEach(focalOptions) { option in
                    focalPill(option)
                }
            }
            .position(x: w / 2, y: h - 40)

            if settings.levelOn {
                LevelIndicator()
                    .position(x: w / 2, y: h - 84)
            }

            CapsuleChip(text: settings.hdr.title, active: settings.hdr != .off, fontSize: 12) {
                settings.hdr = settings.hdr.next
            }
            .position(x: w - 62, y: h - 34)

            rightColumn(shutterDiameter: h * 0.2)
                .position(x: w - 62, y: h / 2 - 10)
        }
        .frame(width: w, height: h)
    }

    // MARK: 共享部件

    private var topRightGroup: some View {
        HStack(spacing: 9) {
            CapsuleChip(text: "LUT", dark: dark, fontSize: 12, action: actions.openFilters)
            CapsuleChip(text: "XPAN", active: true, dark: dark, fontSize: 12) {
                actions.switchBody(.x2d)
            }
            Button {
                haptic(.light)
                settings.starburst = settings.starburst.next
            } label: {
                ZStack {
                    Circle().fill(dark ? Color.black.opacity(0.42) : Color.white.opacity(0.8))
                    Circle().stroke(Color.white.opacity(0.22), lineWidth: 0.8)
                    Image(systemName: "sparkle")
                        .font(.system(size: 15, weight: .medium))
                        .foregroundColor(settings.starburst.rays > 0 ? hexColor(0xFF8A2A) : ink)
                }
                .frame(width: 36, height: 36)
            }
            .buttonStyle(.plain)
        }
    }

    private func rightColumn(shutterDiameter: CGFloat) -> some View {
        VStack(spacing: 14) {
            // 滤镜按钮（当前滤镜名）
            Button(action: { haptic(.light); actions.openFilters() }) {
                VStack(spacing: 3) {
                    HStack(spacing: 3) {
                        Circle().fill(settings.currentFilter.colorA).frame(width: 9, height: 9)
                        Circle().fill(settings.currentFilter.colorB).frame(width: 9, height: 9)
                    }
                    Text(settings.currentFilter.name)
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundColor(ink)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
                .frame(width: 86, height: 48)
                .background(RoundedRectangle(cornerRadius: 13)
                    .fill(dark ? Color.white.opacity(0.08) : Color.black.opacity(0.06)))
                .overlay(RoundedRectangle(cornerRadius: 13)
                    .stroke(Color.white.opacity(dark ? 0.16 : 0.4), lineWidth: 0.8))
            }
            .buttonStyle(.plain)

            CircleIconButton(icon: "slider.horizontal.3", size: 40, dark: dark,
                             action: actions.openEdit)

            ShutterButton(diameter: shutterDiameter, action: actions.shutter)

            thumbnailButton
        }
    }

    private var thumbnailButton: some View {
        Button(action: { haptic(.light); actions.openReview() }) {
            Group {
                if let thumbnail {
                    Image(uiImage: thumbnail)
                        .resizable()
                        .scaledToFill()
                } else {
                    ZStack {
                        Color.white.opacity(0.1)
                        Image(systemName: "photo")
                            .foregroundColor(ink.opacity(0.7))
                    }
                }
            }
            .frame(width: 54, height: 54)
            .clipShape(RoundedRectangle(cornerRadius: 10))
            .overlay(RoundedRectangle(cornerRadius: 10)
                .stroke(Color.white.opacity(0.35), lineWidth: 1))
        }
        .buttonStyle(.plain)
    }

    private func evScale(height: CGFloat) -> some View {
        let ev = settings.evBias
        return ZStack {
            Capsule()
                .fill(Color.black.opacity(0.38))
                .frame(width: 34, height: height + 34)
            VStack(spacing: 0) {
                Text("EV")
                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                    .foregroundColor(.white.opacity(0.8))
                    .padding(.bottom, 4)
                ZStack {
                    VStack(spacing: 0) {
                        ForEach(0..<13, id: \.self) { i in
                            Rectangle()
                                .fill(Color.white.opacity(i % 2 == 0 ? 0.85 : 0.4))
                                .frame(width: i % 2 == 0 ? 13 : 8, height: 1.2)
                                .frame(height: height / 12)
                        }
                    }
                    // 指示标记
                    HStack(spacing: 2) {
                        Image(systemName: "arrowtriangle.right.fill")
                            .font(.system(size: 8))
                            .foregroundColor(hexColor(0xFF8A2A))
                        Text(String(format: "%+.1f", ev))
                            .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                            .foregroundColor(hexColor(0xFF8A2A))
                    }
                    .offset(y: CGFloat(-ev / 3.0) * height / 2)
                }
                .frame(height: height)
            }
        }
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 2)
                .onChanged { value in
                    if evDragStart == nil { evDragStart = settings.evBias }
                    let start = evDragStart ?? 0
                    let delta = -Double(value.translation.height) / Double(height) * 6
                    settings.evBias = min(max(start + delta, -3), 3)
                }
                .onEnded { _ in evDragStart = nil }
        )
        .onTapGesture(count: 2) {
            settings.evBias = 0
            haptic(.light)
        }
    }

    private var focalLadder: some View {
        VStack(spacing: 7) {
            ForEach(focalOptions) { option in
                focalLadderItem(option)
            }
        }
    }

    private func focalPill(_ option: FocalOption) -> some View {
        let selected: Bool = option.id == focalID
        let textColor: Color = selected ? .black : .white
        let fillColor: Color = selected ? hexColor(0xFF8A2A) : Color.black.opacity(0.45)
        return Button {
            haptic(.light)
            actions.selectFocal(option)
        } label: {
            Text(option.label)
                .font(.system(size: 12.5, weight: .semibold, design: .rounded))
                .foregroundColor(textColor)
                .frame(width: 46, height: 46)
                .background(Circle().fill(fillColor))
                .overlay(Circle().stroke(Color.white.opacity(0.25), lineWidth: 0.8))
        }
        .buttonStyle(.plain)
        .disabled(camera.isSwitchingLens)
    }

    private func focalLadderItem(_ option: FocalOption) -> some View {
        let selected: Bool = option.id == focalID
        let weight: Font.Weight = selected ? .bold : .medium
        let textColor: Color = selected ? hexColor(0xFF8A2A) : Color.white.opacity(0.85)
        let fillColor: Color = Color.black.opacity(selected ? 0.55 : 0.35)
        let strokeColor: Color = selected ? hexColor(0xFF8A2A).opacity(0.8)
                                          : Color.white.opacity(0.18)
        return Button {
            haptic(.light)
            actions.selectFocal(option)
        } label: {
            Text(option.label)
                .font(.system(size: 12, weight: weight, design: .rounded))
                .foregroundColor(textColor)
                .frame(width: 44, height: 30)
                .background(Capsule().fill(fillColor))
                .overlay(Capsule().stroke(strokeColor, lineWidth: 0.8))
        }
        .buttonStyle(.plain)
        .disabled(camera.isSwitchingLens)
    }
}
