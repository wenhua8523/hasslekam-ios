import SwiftUI

struct SettingsView: View {
    @ObservedObject var settings: SettingsStore
    var onClose: () -> Void
    var onReplayIntro: () -> Void
    var onReplayBoot: () -> Void

    var body: some View {
        ZStack {
            LinearGradient(colors: [hexColor(0x1D1D20), hexColor(0x121214)],
                           startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()

            VStack(spacing: 0) {
                HStack(spacing: 14) {
                    RedHBadge(size: 34)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(settings.t("设置", "Settings"))
                            .font(.system(size: 19, weight: .bold))
                            .foregroundColor(.white)
                        Text("Hassle Kam. · 8.0 Noel")
                            .font(.system(size: 11.5))
                            .foregroundColor(.white.opacity(0.5))
                    }
                    Spacer()
                    CircleIconButton(icon: "xmark", size: 36, action: onClose)
                }
                .padding(.horizontal, 22)
                .padding(.top, 16)
                .padding(.bottom, 12)

                ScrollView(showsIndicators: false) {
                    VStack(spacing: 18) {
                        shootingSection
                        controlSection
                        x2dSection
                        appearanceSection
                        languageSection
                        aboutSection
                    }
                    .frame(maxWidth: 620)
                    .padding(.horizontal, 22)
                    .padding(.bottom, 28)
                }
            }
        }
    }

    // MARK: 分区

    private var shootingSection: some View {
        section(settings.t("拍摄与保存", "Capture & save")) {
            toggleRow(settings.t("带框保存", "Save with frame"),
                      subtitle: settings.t("照片加白框与参数条", "White frame with EXIF strip"),
                      isOn: $settings.saveFramed)
            if settings.saveFramed {
                frameStylePicker
            }
            toggleRow(settings.t("保留全幅原图", "Keep full-frame original"),
                      subtitle: settings.t("同时保存未裁切原图", "Also save the uncropped original"),
                      isOn: $settings.keepOriginal)
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(settings.t("水印机身名", "Watermark name"))
                        .font(.system(size: 14, weight: .medium))
                        .foregroundColor(.white)
                    Text(settings.t("显示在相框参数行", "Shown on the frame strip"))
                        .font(.system(size: 11.5))
                        .foregroundColor(.white.opacity(0.5))
                }
                Spacer()
                TextField("X2D II", text: $settings.watermarkName)
                    .font(.system(size: 14, weight: .medium, design: .serif))
                    .italic()
                    .foregroundColor(.white)
                    .multilineTextAlignment(.trailing)
                    .frame(width: 150)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(RoundedRectangle(cornerRadius: 10).fill(Color.white.opacity(0.1)))
            }
            .padding(.vertical, 4)
        }
    }

    private var frameStylePicker: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(settings.t("相框样式", "Frame style"))
                .font(.system(size: 13, weight: .medium))
                .foregroundColor(.white.opacity(0.85))
            HStack(spacing: 8) {
                ForEach(FrameStyle.allCases) { style in
                    frameStyleChip(style)
                }
            }
        }
        .padding(.vertical, 4)
    }

    private func frameStyleChip(_ style: FrameStyle) -> some View {
        let selected: Bool = settings.frameStyle == style
        let textColor: Color = selected ? hexColor(0xFF8A2A) : Color.white.opacity(0.75)
        let fillColor: Color = Color.white.opacity(selected ? 0.14 : 0.05)
        let strokeColor: Color = selected ? hexColor(0xFF8A2A) : Color.white.opacity(0.12)
        let strokeWidth: CGFloat = selected ? 1.4 : 0.8
        return Button {
            settings.frameStyle = style
            haptic(.light)
        } label: {
            VStack(spacing: 6) {
                framePreview(style)
                Text(style.title)
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundColor(textColor)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 9)
            .background(RoundedRectangle(cornerRadius: 12).fill(fillColor))
            .overlay(RoundedRectangle(cornerRadius: 12)
                .stroke(strokeColor, lineWidth: strokeWidth))
        }
        .buttonStyle(.plain)
    }

    private func framePreview(_ style: FrameStyle) -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: 4)
                .fill(style == .gallery ? hexColor(0xF2EFE8) : Color.white)
            VStack(spacing: 2) {
                WinterCardView(seed: 8)
                    .frame(width: style == .gallery ? 44 : 56,
                           height: style == .gallery ? 28 : 34)
                    .clipShape(RoundedRectangle(cornerRadius: 2))
                if style != .logoOnly {
                    HStack(spacing: 3) {
                        Text("H")
                            .font(.system(size: 8, weight: .bold, design: .serif))
                            .italic()
                            .foregroundColor(hexColor(0xD62027))
                        Rectangle()
                            .fill(Color.gray.opacity(0.5))
                            .frame(width: 30, height: 2)
                    }
                } else {
                    Text("HASSELBLAD")
                        .font(.system(size: 5, weight: .medium, design: .serif))
                        .italic()
                        .foregroundColor(.black.opacity(0.8))
                }
            }
            if style == .noel {
                ForEach(0..<6, id: \.self) { i in
                    Circle()
                        .fill(hexColor(0xBFD4EA))
                        .frame(width: 3.5, height: 3.5)
                        .offset(x: CGFloat(i * 13 - 32), y: i % 2 == 0 ? -22 : 24)
                }
            }
        }
        .frame(width: 72, height: 56)
    }

    private var controlSection: some View {
        section(settings.t("控制与声音", "Controls & sound")) {
            toggleRow(settings.t("快门声", "Shutter sound"), isOn: $settings.shutterSound)
            toggleRow(settings.t("合焦提示音", "Focus beep"), isOn: $settings.focusSound)
            toggleRow(settings.t("跟随静音", "Respect silent mode"),
                      subtitle: settings.t("静音开关打开时不出声", "Silent when the switch is on"),
                      isOn: $settings.respectSilent)
            toggleRow(settings.t("音量键拍摄", "Volume button shutter"),
                      subtitle: settings.t("按音量键也能拍照", "Press volume to shoot"),
                      isOn: $settings.volumeShutter)
        }
    }

    private var x2dSection: some View {
        section("X2D II") {
            toggleRow(settings.t("苔绿机身", "Moss green body"), isOn: $settings.mossGreen)
            toggleRow(settings.t("16:9 取景", "16:9 viewfinder"),
                      subtitle: settings.t("关闭为 4:3 中画幅", "Off for 4:3 medium format"),
                      isOn: $settings.x2d169)
            actionRow(settings.t("重启 X2D 开机动画", "Replay X2D boot animation"),
                      subtitle: settings.t("长按红色电源钮再次开机", "Hold the red power button again")) {
                onReplayBoot()
            }
        }
    }

    private var appearanceSection: some View {
        section(settings.t("外观", "Appearance")) {
            segmentedRow(settings.t("XPAN 形态", "XPAN form"),
                         options: [(settings.t("经典机身", "Classic"), true),
                                   (settings.t("现代全屏", "Modern"), false)],
                         selection: $settings.classic)
            segmentedRow(settings.t("主题", "Theme"),
                         options: [(settings.t("深色", "Dark"), false),
                                   (settings.t("浅色", "Light"), true)],
                         selection: $settings.lightTheme)
            toggleRow(settings.t("三分网格线", "Grid lines"), isOn: $settings.gridOn)
            toggleRow(settings.t("水平仪", "Level indicator"), isOn: $settings.levelOn)
            actionRow(settings.t("重看启动动画", "Replay intro"),
                      subtitle: settings.t("长按红钮、挂球与落雪", "Red button, ornament and snow")) {
                onReplayIntro()
            }
        }
    }

    private var languageSection: some View {
        section(settings.t("语言", "Language")) {
            HStack(spacing: 8) {
                languageButton(code: "zh", label: "简体中文")
                languageButton(code: "en", label: "English")
            }
            .padding(.vertical, 4)
        }
    }

    private func languageButton(code: String, label: String) -> some View {
        let selected: Bool = settings.language == code
        let textColor: Color = selected ? .black : .white
        let fillColor: Color = selected ? hexColor(0xFF8A2A) : Color.white.opacity(0.1)
        return Button {
            settings.language = code
            haptic(.light)
        } label: {
            Text(label)
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(textColor)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 11)
                .background(Capsule().fill(fillColor))
        }
        .buttonStyle(.plain)
    }

    private var aboutSection: some View {
        section(settings.t("关于", "About")) {
            HStack(spacing: 14) {
                RedHBadge(size: 46)
                VStack(alignment: .leading, spacing: 3) {
                    Text("Hassle Kam.")
                        .font(.system(size: 16, weight: .bold, design: .serif))
                        .italic()
                        .foregroundColor(.white)
                    Text("Version 8.0 Noel")
                        .font(.system(size: 12, design: .monospaced))
                        .foregroundColor(.white.opacity(0.55))
                    Text(settings.t("为浩定制的哈苏风相机 · REAL DETAILS",
                                    "A Hasselblad-style camera for Hao · REAL DETAILS"))
                        .font(.system(size: 11.5))
                        .foregroundColor(.white.opacity(0.5))
                }
                Spacer()
                Wordmark(size: 13, color: .white.opacity(0.75))
            }
            .padding(.vertical, 6)
        }
    }

    // MARK: 行组件

    private func section<Content: View>(_ title: String,
                                        @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.system(size: 12.5, weight: .bold))
                .kerning(1.2)
                .foregroundColor(.white.opacity(0.5))
                .padding(.leading, 4)
            VStack(spacing: 2) {
                content()
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(RoundedRectangle(cornerRadius: 18).fill(Color.white.opacity(0.06)))
            .overlay(RoundedRectangle(cornerRadius: 18).stroke(Color.white.opacity(0.1), lineWidth: 0.8))
        }
    }

    private func toggleRow(_ title: String, subtitle: String? = nil,
                           isOn: Binding<Bool>) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundColor(.white)
                if let subtitle {
                    Text(subtitle)
                        .font(.system(size: 11.5))
                        .foregroundColor(.white.opacity(0.5))
                }
            }
            Spacer()
            Toggle("", isOn: isOn)
                .labelsHidden()
                .tint(hexColor(0xD62027))
        }
        .padding(.vertical, 5)
    }

    private func actionRow(_ title: String, subtitle: String,
                           action: @escaping () -> Void) -> some View {
        Button(action: { haptic(.light); action() }) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.system(size: 14, weight: .medium))
                        .foregroundColor(.white)
                    Text(subtitle)
                        .font(.system(size: 11.5))
                        .foregroundColor(.white.opacity(0.5))
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(.white.opacity(0.4))
            }
            .padding(.vertical, 5)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func segmentedRow(_ title: String,
                              options: [(String, Bool)],
                              selection: Binding<Bool>) -> some View {
        HStack {
            Text(title)
                .font(.system(size: 14, weight: .medium))
                .foregroundColor(.white)
            Spacer()
            HStack(spacing: 4) {
                ForEach(Array(options.enumerated()), id: \.offset) { pair in
                    segmentedChip(option: pair.element, selection: selection)
                }
            }
        }
        .padding(.vertical, 5)
    }

    private func segmentedChip(option: (String, Bool),
                               selection: Binding<Bool>) -> some View {
        let selected: Bool = selection.wrappedValue == option.1
        let textColor: Color = selected ? .black : Color.white.opacity(0.8)
        let fillColor: Color = selected ? hexColor(0xFF8A2A) : Color.white.opacity(0.08)
        return Button {
            selection.wrappedValue = option.1
            haptic(.light)
        } label: {
            Text(option.0)
                .font(.system(size: 12.5, weight: .semibold))
                .foregroundColor(textColor)
                .padding(.horizontal, 14)
                .padding(.vertical, 7)
                .background(Capsule().fill(fillColor))
        }
        .buttonStyle(.plain)
    }
}
