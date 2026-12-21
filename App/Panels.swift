import SwiftUI

// MARK: - 滤镜抽屉

struct FilterPanel: View {
    @ObservedObject var settings: SettingsStore
    var onClose: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("LUT")
                        .font(.system(size: 17, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                    Text(settings.t("滤镜与调色", "Filters & color"))
                        .font(.system(size: 11.5))
                        .foregroundColor(.white.opacity(0.55))
                }
                Spacer()
                CircleIconButton(icon: "xmark", size: 32, action: onClose)
            }
            .padding(.horizontal, 16)
            .padding(.top, 14)
            .padding(.bottom, 10)

            ScrollView(showsIndicators: false) {
                VStack(spacing: 7) {
                    ForEach(builtinFilters) { filter in
                        filterRow(filter)
                    }
                    if !settings.customFilters.isEmpty {
                        Text(settings.t("自存滤镜", "My filters"))
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(.white.opacity(0.6))
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.top, 8)
                        ForEach(settings.customFilters) { custom in
                            customRow(custom)
                        }
                    }
                }
                .padding(.horizontal, 14)
                .padding(.bottom, 10)
            }

            Divider().background(Color.white.opacity(0.14))

            // 二维调色 pad + 强度
            HStack(alignment: .top, spacing: 14) {
                VStack(spacing: 5) {
                    padView
                    Text(settings.t("浓度 ↔ · 影调 ↕", "Density ↔ · Tone ↕"))
                        .font(.system(size: 10))
                        .foregroundColor(.white.opacity(0.5))
                }
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text(settings.t("强度", "Strength"))
                            .font(.system(size: 12, weight: .medium))
                            .foregroundColor(.white.opacity(0.85))
                        Spacer()
                        Text("\(Int(settings.filterStrength * 100))")
                            .font(.system(size: 12, weight: .bold, design: .monospaced))
                            .foregroundColor(hexColor(0xFF8A2A))
                    }
                    Slider(value: $settings.filterStrength, in: 0...1)
                        .tint(hexColor(0xFF8A2A))
                    Button {
                        settings.padX = 0
                        settings.padY = 0
                        settings.filterStrength = 1
                        haptic(.light)
                    } label: {
                        Text(settings.t("重置调色", "Reset"))
                            .font(.system(size: 12, weight: .medium))
                            .foregroundColor(.white.opacity(0.8))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(Capsule().fill(Color.white.opacity(0.12)))
                    }
                    .buttonStyle(.plain)
                }
                .frame(maxWidth: .infinity)
            }
            .padding(14)
        }
        .frame(width: 318)
        .background(
            RoundedRectangle(cornerRadius: 22)
                .fill(Color.black.opacity(0.82))
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 22))
        )
        .overlay(RoundedRectangle(cornerRadius: 22).stroke(Color.white.opacity(0.16), lineWidth: 1))
        .shadow(color: .black.opacity(0.5), radius: 20, x: -6)
    }

    private func filterRow(_ filter: FilterDef) -> some View {
        let selected = settings.filterID == filter.id
        return Button {
            settings.filterID = filter.id
            haptic(.light)
        } label: {
            HStack(spacing: 11) {
                LinearGradient(colors: [filter.colorA, filter.colorB],
                               startPoint: .leading, endPoint: .trailing)
                    .frame(width: 42, height: 34)
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                VStack(alignment: .leading, spacing: 1) {
                    Text(filter.name)
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundColor(.white)
                    Text(filter.subtitle)
                        .font(.system(size: 11))
                        .foregroundColor(.white.opacity(0.5))
                }
                Spacer()
                if selected {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundColor(hexColor(0xFF8A2A))
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(RoundedRectangle(cornerRadius: 13)
                .fill(Color.white.opacity(selected ? 0.13 : 0.05)))
            .overlay(RoundedRectangle(cornerRadius: 13)
                .stroke(selected ? hexColor(0xFF8A2A) : Color.white.opacity(0.1),
                        lineWidth: selected ? 1.4 : 0.8))
        }
        .buttonStyle(.plain)
    }

    private func customRow(_ custom: CustomFilter) -> some View {
        Button {
            settings.filterID = custom.baseFilterID
            settings.filterStrength = custom.strength
            settings.padX = custom.padX
            settings.padY = custom.padY
            settings.editContrast = custom.contrast
            settings.editTemperature = custom.temperatureShift
            settings.editTint = custom.tintShift
            settings.editSaturation = custom.saturation
            settings.editSharpness = custom.sharpness
            haptic(.light)
        } label: {
            HStack(spacing: 11) {
                ZStack {
                    RoundedRectangle(cornerRadius: 8)
                        .fill(LinearGradient(colors: [hexColor(0xFF8A2A), hexColor(0xD62027)],
                                             startPoint: .leading, endPoint: .trailing))
                    Image(systemName: "star.fill")
                        .font(.system(size: 13))
                        .foregroundColor(.white)
                }
                .frame(width: 42, height: 34)
                VStack(alignment: .leading, spacing: 1) {
                    Text(custom.name)
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundColor(.white)
                    Text(settings.t("自存", "Custom"))
                        .font(.system(size: 11))
                        .foregroundColor(.white.opacity(0.5))
                }
                Spacer()
                Image(systemName: "trash")
                    .font(.system(size: 13))
                    .foregroundColor(.white.opacity(0.5))
                    .padding(6)
                    .contentShape(Rectangle())
                    .onTapGesture {
                        settings.customFilters.removeAll(where: { $0.id == custom.id })
                    }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(RoundedRectangle(cornerRadius: 13).fill(Color.white.opacity(0.05)))
            .overlay(RoundedRectangle(cornerRadius: 13)
                .stroke(Color.white.opacity(0.1), lineWidth: 0.8))
        }
        .buttonStyle(.plain)
    }

    private var padView: some View {
        GeometryReader { geo in
            let size = geo.size
            ZStack {
                RoundedRectangle(cornerRadius: 12)
                    .fill(LinearGradient(colors: [hexColor(0x2C3E50), hexColor(0x8C5E2E)],
                                         startPoint: .bottomLeading, endPoint: .topTrailing))
                Path { path in
                    path.move(to: CGPoint(x: size.width / 2, y: 6))
                    path.addLine(to: CGPoint(x: size.width / 2, y: size.height - 6))
                    path.move(to: CGPoint(x: 6, y: size.height / 2))
                    path.addLine(to: CGPoint(x: size.width - 6, y: size.height / 2))
                }
                .stroke(Color.white.opacity(0.3), lineWidth: 0.8)
                Circle()
                    .fill(Color.white)
                    .frame(width: 17, height: 17)
                    .shadow(color: .black.opacity(0.5), radius: 3)
                    .overlay(Circle().stroke(hexColor(0xFF8A2A), lineWidth: 2.5))
                    .position(x: (settings.padX * 0.5 + 0.5) * size.width,
                              y: (0.5 - settings.padY * 0.5) * size.height)
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        settings.padX = min(max(value.location.x / size.width * 2 - 1, -1), 1)
                        settings.padY = min(max(1 - value.location.y / size.height * 2, -1), 1)
                    }
            )
            .onTapGesture(count: 2) {
                settings.padX = 0
                settings.padY = 0
            }
        }
        .frame(width: 112, height: 92)
    }
}

// MARK: - 编辑面板

struct EditPanel: View {
    @ObservedObject var settings: SettingsStore
    @ObservedObject var camera: CameraManager
    var onClose: () -> Void

    @State private var manualISO = false
    @State private var isoValue: Double = 200
    @State private var manualShutter = false
    @State private var shutterIndex: Double = 6
    @State private var manualWB = false
    @State private var wbTemp: Double = 6500
    @State private var manualFocus = false
    @State private var focusPos: Double = 0.5
    @State private var customName = ""

    private let shutterValues: [Double] = [
        1.0 / 4000, 1.0 / 2000, 1.0 / 1000, 1.0 / 500, 1.0 / 250, 1.0 / 125,
        1.0 / 60, 1.0 / 30, 1.0 / 15, 1.0 / 8, 1.0 / 4, 0.5, 1.0
    ]

    private var shutterLabel: String {
        let v = shutterValues[Int(shutterIndex.rounded())]
        if v >= 1 { return "1\"" }
        return "1/\(Int((1 / v).rounded()))"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(settings.t("编辑", "Edit"))
                    .font(.system(size: 17, weight: .bold))
                    .foregroundColor(.white)
                Spacer()
                Button(settings.t("重置", "Reset")) {
                    settings.resetEdit()
                    settings.evBias = 0
                    manualISO = false; manualShutter = false
                    manualWB = false; manualFocus = false
                    camera.setAutoExposure()
                    camera.setAutoWhiteBalance()
                    camera.setAutoFocus()
                    haptic(.light)
                }
                .font(.system(size: 12.5, weight: .medium))
                .foregroundColor(hexColor(0xFF8A2A))
                CircleIconButton(icon: "xmark", size: 32, action: onClose)
            }
            .padding(.horizontal, 16)
            .padding(.top, 14)
            .padding(.bottom, 8)

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 14) {
                    sectionTitle(settings.t("相机", "Camera"))

                    sliderRow(label: "EV",
                              valueText: String(format: "%+.1f", settings.evBias),
                              value: $settings.evBias, range: -3...3)

                    toggleSliderRow(label: "ISO",
                                    isOn: $manualISO,
                                    valueText: manualISO ? "\(Int(isoValue))" : "AUTO \(Int(camera.iso))",
                                    value: $isoValue, range: 50...3200) {
                        applyManualExposure()
                    }
                    .onChange(of: manualISO) { _, _ in applyManualExposure() }

                    toggleSliderRow(label: settings.t("快门", "Shutter"),
                                    isOn: $manualShutter,
                                    valueText: manualShutter ? shutterLabel : "AUTO \(camera.exposureText)",
                                    value: $shutterIndex, range: 0...Double(shutterValues.count - 1)) {
                        applyManualExposure()
                    }
                    .onChange(of: manualShutter) { _, _ in applyManualExposure() }

                    toggleSliderRow(label: settings.t("白平衡", "White balance"),
                                    isOn: $manualWB,
                                    valueText: manualWB ? "\(Int(wbTemp))K" : "AUTO",
                                    value: $wbTemp, range: 2500...9000) {
                        if manualWB {
                            camera.setWhiteBalance(temperature: Float(wbTemp), tint: 0)
                        }
                    }
                    .onChange(of: manualWB) { _, on in
                        if on {
                            camera.setWhiteBalance(temperature: Float(wbTemp), tint: 0)
                        } else {
                            camera.setAutoWhiteBalance()
                        }
                    }

                    toggleSliderRow(label: settings.t("对焦", "Focus"),
                                    isOn: $manualFocus,
                                    valueText: manualFocus
                                        ? (focusPos < 0.33 ? settings.t("近", "Near")
                                           : focusPos > 0.66 ? settings.t("远", "Far")
                                           : settings.t("中", "Mid"))
                                        : "AF-C",
                                    value: $focusPos, range: 0...1) {
                        if manualFocus {
                            camera.setManualFocus(lensPosition: Float(focusPos))
                        }
                    }
                    .onChange(of: manualFocus) { _, on in
                        if on {
                            camera.setManualFocus(lensPosition: Float(focusPos))
                        } else {
                            camera.setAutoFocus()
                        }
                    }

                    sectionTitle(settings.t("色彩", "Color"))

                    sliderRow(label: settings.t("对比", "Contrast"),
                              valueText: percent(settings.editContrast),
                              value: $settings.editContrast, range: -1...1)
                    sliderRow(label: settings.t("冷暖", "Warmth"),
                              valueText: percent(settings.editTemperature),
                              value: $settings.editTemperature, range: -1...1)
                    sliderRow(label: settings.t("青品", "Tint"),
                              valueText: percent(settings.editTint),
                              value: $settings.editTint, range: -1...1)
                    sliderRow(label: settings.t("饱和", "Saturation"),
                              valueText: percent(settings.editSaturation),
                              value: $settings.editSaturation, range: -1...1)
                    sliderRow(label: settings.t("锐度", "Sharpness"),
                              valueText: "\(Int(settings.editSharpness * 100))",
                              value: $settings.editSharpness, range: 0...1)

                    Divider().background(Color.white.opacity(0.14))

                    HStack(spacing: 10) {
                        TextField(settings.t("自存滤镜名", "Filter name"), text: $customName)
                            .font(.system(size: 13))
                            .foregroundColor(.white)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 9)
                            .background(RoundedRectangle(cornerRadius: 10)
                                .fill(Color.white.opacity(0.1)))
                        Button {
                            saveCustomFilter()
                        } label: {
                            Text(settings.t("存为滤镜", "Save"))
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundColor(.white)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 9)
                                .background(Capsule().fill(hexColor(0xD62027)))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 16)
            }
        }
        .frame(width: 330)
        .background(
            RoundedRectangle(cornerRadius: 22)
                .fill(Color.black.opacity(0.82))
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 22))
        )
        .overlay(RoundedRectangle(cornerRadius: 22).stroke(Color.white.opacity(0.16), lineWidth: 1))
        .shadow(color: .black.opacity(0.5), radius: 20, x: -6)
        .onAppear {
            isoValue = Double(camera.iso)
        }
    }

    private func applyManualExposure() {
        if manualISO || manualShutter {
            camera.setManualExposure(
                iso: manualISO ? Float(isoValue) : nil,
                shutterSeconds: manualShutter
                    ? shutterValues[Int(shutterIndex.rounded())] : nil)
        } else {
            camera.setAutoExposure()
        }
    }

    private func saveCustomFilter() {
        let name = customName.trimmingCharacters(in: .whitespaces)
        let finalName = name.isEmpty
            ? settings.t("自存滤镜 \(settings.customFilters.count + 1)",
                         "My filter \(settings.customFilters.count + 1)")
            : name
        settings.customFilters.append(CustomFilter(
            id: UUID().uuidString,
            name: finalName,
            baseFilterID: settings.filterID,
            strength: settings.filterStrength,
            padX: settings.padX,
            padY: settings.padY,
            contrast: settings.editContrast,
            temperatureShift: settings.editTemperature,
            tintShift: settings.editTint,
            saturation: settings.editSaturation,
            sharpness: settings.editSharpness))
        customName = ""
        hapticSuccess()
    }

    private func percent(_ value: Double) -> String {
        String(format: "%+d", Int(value * 100))
    }

    private func sectionTitle(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 12, weight: .bold))
            .kerning(1.5)
            .foregroundColor(.white.opacity(0.5))
    }

    private func sliderRow(label: String, valueText: String,
                           value: Binding<Double>,
                           range: ClosedRange<Double>) -> some View {
        VStack(spacing: 3) {
            HStack {
                Text(label)
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundColor(.white.opacity(0.88))
                Spacer()
                Text(valueText)
                    .font(.system(size: 12, weight: .bold, design: .monospaced))
                    .foregroundColor(hexColor(0xFF8A2A))
            }
            Slider(value: value, in: range)
                .tint(hexColor(0xFF8A2A))
        }
    }

    private func toggleSliderRow(label: String,
                                 isOn: Binding<Bool>,
                                 valueText: String,
                                 value: Binding<Double>,
                                 range: ClosedRange<Double>,
                                 onSlide: @escaping () -> Void) -> some View {
        VStack(spacing: 3) {
            HStack {
                Text(label)
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundColor(.white.opacity(0.88))
                Spacer()
                Text(valueText)
                    .font(.system(size: 12, weight: .bold, design: .monospaced))
                    .foregroundColor(hexColor(0xFF8A2A))
                Toggle("", isOn: isOn)
                    .labelsHidden()
                    .tint(hexColor(0xD62027))
                    .scaleEffect(0.8)
                    .frame(width: 44)
            }
            Slider(value: value, in: range)
                .tint(hexColor(0xFF8A2A))
                .disabled(!isOn.wrappedValue)
                .opacity(isOn.wrappedValue ? 1 : 0.35)
                .onChange(of: value.wrappedValue) { _, _ in onSlide() }
        }
    }
}

// MARK: - 模式菜单

struct ModeMenu: View {
    @ObservedObject var settings: SettingsStore
    var onClose: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(settings.t("拍摄模式", "Shooting mode"))
                    .font(.system(size: 16, weight: .bold))
                    .foregroundColor(.white)
                Spacer()
                CircleIconButton(icon: "xmark", size: 32, action: onClose)
            }
            .padding(.horizontal, 16)
            .padding(.top, 14)
            .padding(.bottom, 10)

            ScrollView(showsIndicators: false) {
                VStack(spacing: 7) {
                    ForEach(ShootMode.allCases) { mode in
                        let selected = settings.shootMode == mode
                        Button {
                            settings.shootMode = mode
                            haptic(.light)
                            onClose()
                        } label: {
                            HStack(spacing: 12) {
                                Image(systemName: mode.icon)
                                    .font(.system(size: 17))
                                    .foregroundColor(selected ? hexColor(0xFF8A2A) : .white.opacity(0.85))
                                    .frame(width: 30)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(mode.title)
                                        .font(.system(size: 14, weight: .semibold))
                                        .foregroundColor(.white)
                                    Text(mode.subtitle)
                                        .font(.system(size: 11.5))
                                        .foregroundColor(.white.opacity(0.5))
                                }
                                Spacer()
                                if selected {
                                    Image(systemName: "checkmark.circle.fill")
                                        .foregroundColor(hexColor(0xFF8A2A))
                                }
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 9)
                            .background(RoundedRectangle(cornerRadius: 13)
                                .fill(Color.white.opacity(selected ? 0.13 : 0.05)))
                            .overlay(RoundedRectangle(cornerRadius: 13)
                                .stroke(selected ? hexColor(0xFF8A2A) : Color.white.opacity(0.1),
                                        lineWidth: selected ? 1.4 : 0.8))
                        }
                        .buttonStyle(.plain)
                    }

                    // 夜景秒数
                    VStack(alignment: .leading, spacing: 8) {
                        Text(settings.t("夜景时长", "Night duration"))
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundColor(.white.opacity(0.8))
                        HStack(spacing: 8) {
                            ForEach([3, 5, 8, 10], id: \.self) { seconds in
                                let selected = settings.nightSeconds == seconds
                                Button {
                                    settings.nightSeconds = seconds
                                    haptic(.light)
                                } label: {
                                    Text("\(seconds)s")
                                        .font(.system(size: 13, weight: .bold, design: .rounded))
                                        .foregroundColor(selected ? .black : .white)
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 8)
                                        .background(Capsule().fill(selected ? hexColor(0xFF8A2A)
                                                                            : Color.white.opacity(0.1)))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    .padding(.top, 8)

                    // 定时自拍
                    VStack(alignment: .leading, spacing: 8) {
                        Text(settings.t("定时自拍", "Self timer"))
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundColor(.white.opacity(0.8))
                        HStack(spacing: 8) {
                            ForEach([0, 3, 10], id: \.self) { seconds in
                                let selected = settings.timerSeconds == seconds
                                Button {
                                    settings.timerSeconds = seconds
                                    haptic(.light)
                                } label: {
                                    Text(seconds == 0 ? settings.t("关", "Off") : "\(seconds)s")
                                        .font(.system(size: 13, weight: .bold, design: .rounded))
                                        .foregroundColor(selected ? .black : .white)
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 8)
                                        .background(Capsule().fill(selected ? hexColor(0xFF8A2A)
                                                                            : Color.white.opacity(0.1)))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    .padding(.top, 6)
                }
                .padding(.horizontal, 14)
                .padding(.bottom, 16)
            }
        }
        .frame(width: 330)
        .background(
            RoundedRectangle(cornerRadius: 22)
                .fill(Color.black.opacity(0.85))
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 22))
        )
        .overlay(RoundedRectangle(cornerRadius: 22).stroke(Color.white.opacity(0.16), lineWidth: 1))
        .shadow(color: .black.opacity(0.5), radius: 20, x: -6)
    }
}

// MARK: - 回看层

struct ReviewLayer: View {
    @ObservedObject var settings: SettingsStore
    var image: UIImage
    var onClose: () -> Void
    var onSaveFramed: () -> Void

    @State private var developed = false
    @State private var savedFramed = false

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            Image(uiImage: image)
                .resizable()
                .scaledToFit()
                .padding(.horizontal, 90)
                .padding(.vertical, 26)
                .opacity(developed ? 1 : 0.25)
                .blur(radius: developed ? 0 : 14)
                .scaleEffect(developed ? 1 : 0.985)

            VStack {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Wordmark(size: 14, color: .white.opacity(0.9))
                        Text(settings.t("已保存到相册", "Saved to Photos"))
                            .font(.system(size: 11.5))
                            .foregroundColor(.white.opacity(0.55))
                    }
                    Spacer()
                    CircleIconButton(icon: "xmark", size: 36, action: onClose)
                }
                Spacer()
                HStack(spacing: 12) {
                    Button {
                        if !savedFramed {
                            onSaveFramed()
                            savedFramed = true
                            hapticSuccess()
                        }
                    } label: {
                        Label(savedFramed ? settings.t("带框图已存", "Framed saved")
                                          : settings.t("保存带框图", "Save framed"),
                              systemImage: savedFramed ? "checkmark" : "photo.artframe")
                            .font(.system(size: 13.5, weight: .semibold))
                            .foregroundColor(.white)
                            .padding(.horizontal, 18)
                            .padding(.vertical, 11)
                            .background(Capsule().fill(savedFramed ? Color.white.opacity(0.18)
                                                                    : hexColor(0xD62027)))
                    }
                    .buttonStyle(.plain)

                    Button {
                        if let url = URL(string: "photos-redirect://"),
                           UIApplication.shared.canOpenURL(url) {
                            UIApplication.shared.open(url)
                        }
                    } label: {
                        Label(settings.t("打开相册", "Open Photos"), systemImage: "photo.on.rectangle")
                            .font(.system(size: 13.5, weight: .semibold))
                            .foregroundColor(.white)
                            .padding(.horizontal, 18)
                            .padding(.vertical, 11)
                            .background(Capsule().fill(Color.white.opacity(0.16)))
                            .overlay(Capsule().stroke(Color.white.opacity(0.3), lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                }
                .padding(.bottom, 22)
            }
            .padding(.horizontal, 22)
            .padding(.top, 18)
        }
        .onAppear {
            withAnimation(.easeOut(duration: 0.9)) { developed = true }
        }
    }
}
