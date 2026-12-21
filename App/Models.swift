import SwiftUI

// MARK: - 枚举

enum BodyMode: String, CaseIterable {
    case xpan, x2d
    var title: String { self == .xpan ? "XPAN" : "X2D II" }
}

enum ShootMode: String, CaseIterable, Identifiable {
    case normal, fast, hq, night, longExposure, doubleExposure, live
    var id: String { rawValue }
    var title: String {
        switch self {
        case .normal: return "Normal"
        case .fast: return "Fast 快拍"
        case .hq: return "LUNA. HQ"
        case .night: return "LUNA. Night 夜景"
        case .longExposure: return "长曝光光轨"
        case .doubleExposure: return "双重曝光"
        case .live: return "Live 动态"
        }
    }
    var subtitle: String {
        switch self {
        case .normal: return "单张拍摄"
        case .fast: return "极速快门，无黑闪"
        case .hq: return "4 帧合成降噪"
        case .night: return "多帧堆栈夜景"
        case .longExposure: return "多帧取亮，手动停止"
        case .doubleExposure: return "两张叠加混合"
        case .live: return "3 秒短视频"
        }
    }
    var icon: String {
        switch self {
        case .normal: return "camera"
        case .fast: return "bolt.fill"
        case .hq: return "sparkles"
        case .night: return "moon.stars.fill"
        case .longExposure: return "waveform.path"
        case .doubleExposure: return "square.on.square"
        case .live: return "livephoto"
        }
    }
}

enum HDRMode: String, CaseIterable {
    case auto, on, off
    var title: String {
        switch self {
        case .auto: return "HDR Auto"
        case .on: return "HDR On"
        case .off: return "HDR Off"
        }
    }
    var next: HDRMode {
        switch self {
        case .auto: return .on
        case .on: return .off
        case .off: return .auto
        }
    }
}

enum StarburstMode: String, CaseIterable {
    case f148, f18, f28, f4
    var title: String {
        switch self {
        case .f148: return "f/1.48"
        case .f18: return "f/1.8"
        case .f28: return "f/2.8"
        case .f4: return "f/4"
        }
    }
    var rays: Int {
        switch self {
        case .f148: return 0
        case .f18: return 6
        case .f28: return 8
        case .f4: return 10
        }
    }
    var next: StarburstMode {
        switch self {
        case .f148: return .f18
        case .f18: return .f28
        case .f28: return .f4
        case .f4: return .f148
        }
    }
}

enum FlashMode: String, CaseIterable {
    case off, on, torch
    var icon: String {
        switch self {
        case .off: return "bolt.slash.fill"
        case .on: return "bolt.fill"
        case .torch: return "flashlight.on.fill"
        }
    }
    var next: FlashMode {
        switch self {
        case .off: return .on
        case .on: return .torch
        case .torch: return .off
        }
    }
}

enum FrameStyle: String, CaseIterable, Identifiable {
    case classic, logoOnly, gallery, noel
    var id: String { rawValue }
    var title: String {
        switch self {
        case .classic: return "Classic 白框参数条"
        case .logoOnly: return "仅 Logo"
        case .gallery: return "Gallery 画廊框"
        case .noel: return "Noel 雪白框"
        }
    }
}

enum LensKind: String {
    case ultraWide, wide, tele
}

struct FocalOption: Identifiable, Equatable {
    let id: String
    let label: String      // XPAN 显示倍率
    let mmLabel: String    // X2D 显示毫米
    let lens: LensKind
    let zoom: CGFloat
}

let focalOptions: [FocalOption] = [
    FocalOption(id: "14", label: "0.6×", mmLabel: "14", lens: .ultraWide, zoom: 1.0),
    FocalOption(id: "23", label: "1×", mmLabel: "23", lens: .wide, zoom: 1.0),
    FocalOption(id: "35", label: "1.5×", mmLabel: "35", lens: .wide, zoom: 1.5),
    FocalOption(id: "60", label: "2.5×", mmLabel: "60", lens: .tele, zoom: 1.0),
    FocalOption(id: "90", label: "3.8×", mmLabel: "90", lens: .wide, zoom: 3.8)
]

// MARK: - 滤镜定义

struct FilterDef: Identifiable {
    let id: String
    let name: String
    let subtitle: String
    let colorA: Color
    let colorB: Color
    var saturation: Double = 1.0
    var contrast: Double = 1.0
    var brightness: Double = 0.0
    var temperature: Double = 6500
    var tint: Double = 0
    var highlights: Double = 1.0
    var shadows: Double = 0.0
    var hueDegrees: Double = 0
    var mono: Bool = false
    var monoColor: (Double, Double, Double) = (0.6, 0.6, 0.6)
    var monoIntensity: Double = 1.0
    var grain: Double = 0.0
    var vignette: Double = 0.0
}

func hexColor(_ hex: UInt32) -> Color {
    Color(red: Double((hex >> 16) & 0xFF) / 255.0,
          green: Double((hex >> 8) & 0xFF) / 255.0,
          blue: Double(hex & 0xFF) / 255.0)
}

let builtinFilters: [FilterDef] = [
    FilterDef(id: "original", name: "Original", subtitle: "原图直出", colorA: hexColor(0xE8E8E8), colorB: hexColor(0x9A9A9A)),
    FilterDef(id: "cinema", name: "Hassle Cinema", subtitle: "电影感青橙", colorA: hexColor(0x1D4E4A), colorB: hexColor(0xE08A3C),
              saturation: 0.92, contrast: 1.08, temperature: 6000, tint: -8, highlights: 0.82, shadows: 0.12, grain: 0.25, vignette: 0.5),
    FilterDef(id: "vibrant", name: "Vibrant", subtitle: "鲜艳浓烈", colorA: hexColor(0xFF5A3C), colorB: hexColor(0xFFC93C),
              saturation: 1.45, contrast: 1.10, highlights: 0.9),
    FilterDef(id: "realcolor", name: "Real Color", subtitle: "真实还原", colorA: hexColor(0x7FB069), colorB: hexColor(0x4A90D9),
              saturation: 1.08, contrast: 1.03, highlights: 0.95, shadows: 0.05),
    FilterDef(id: "natural", name: "Natural", subtitle: "自然柔和", colorA: hexColor(0xC9D6B8), colorB: hexColor(0x8FA998),
              saturation: 0.9, contrast: 0.97, brightness: 0.02, highlights: 0.92, shadows: 0.1),
    FilterDef(id: "portrait", name: "Portrait", subtitle: "人像肤色", colorA: hexColor(0xF2C9A4), colorB: hexColor(0xD98E73),
              saturation: 0.95, contrast: 0.96, brightness: 0.03, temperature: 6800, highlights: 0.88, shadows: 0.15),
    FilterDef(id: "landscape", name: "Landscape", subtitle: "风光通透", colorA: hexColor(0x2E7D5B), colorB: hexColor(0x3C7BD9),
              saturation: 1.25, contrast: 1.12, temperature: 6200, highlights: 0.85, shadows: 0.08),
    FilterDef(id: "xpanchrome", name: "XPan Chrome", subtitle: "宽幅反转片", colorA: hexColor(0x24425C), colorB: hexColor(0xC96F2E),
              saturation: 1.15, contrast: 1.18, temperature: 6100, highlights: 0.8, shadows: -0.05, grain: 0.2, vignette: 0.6),
    FilterDef(id: "goldenhour", name: "Golden Hour", subtitle: "黄金时刻", colorA: hexColor(0xFF9A3C), colorB: hexColor(0x7A3B2E),
              saturation: 1.12, contrast: 1.05, temperature: 5200, tint: 12, highlights: 0.85, shadows: 0.1),
    FilterDef(id: "mono", name: "Mono", subtitle: "纯粹黑白", colorA: hexColor(0x2B2B2B), colorB: hexColor(0xD9D9D9),
              contrast: 1.12, mono: true, monoColor: (0.62, 0.62, 0.62), grain: 0.3, vignette: 0.4),
    FilterDef(id: "fujifilm", name: "Fuji Film", subtitle: "富士胶片绿", colorA: hexColor(0x3F7A5E), colorB: hexColor(0xE5D9B8),
              saturation: 0.95, contrast: 1.02, temperature: 6300, tint: -18, highlights: 0.85, shadows: 0.14, grain: 0.35),
    FilterDef(id: "leicam9", name: "Leica M9", subtitle: "德味 CCD", colorA: hexColor(0x8C2B2B), colorB: hexColor(0x3B4A6B),
              saturation: 1.18, contrast: 1.14, temperature: 6400, tint: 10, highlights: 0.82, shadows: 0.02, grain: 0.15, vignette: 0.45),
    FilterDef(id: "vivozeiss", name: "Vivo Zeiss", subtitle: "蔡司自然色", colorA: hexColor(0x1B3A5C), colorB: hexColor(0x7FC4D9),
              saturation: 1.05, contrast: 1.06, temperature: 6450, highlights: 0.9, shadows: 0.1),
    FilterDef(id: "portra", name: "Portra 400", subtitle: "柔润负片", colorA: hexColor(0xE8C39A), colorB: hexColor(0xA8B8A0),
              saturation: 0.88, contrast: 0.94, brightness: 0.03, temperature: 6600, highlights: 0.8, shadows: 0.22, grain: 0.45),
    FilterDef(id: "ektar", name: "Ektar 100", subtitle: "细腻高饱和", colorA: hexColor(0xC73E2E), colorB: hexColor(0x2E6BC7),
              saturation: 1.35, contrast: 1.12, highlights: 0.85, grain: 0.12),
    FilterDef(id: "velvia", name: "Velvia 50", subtitle: "浓艳反转", colorA: hexColor(0x5B2E8C), colorB: hexColor(0x2E8C5B),
              saturation: 1.5, contrast: 1.2, temperature: 6150, highlights: 0.78, shadows: -0.04, grain: 0.1, vignette: 0.35),
    FilterDef(id: "trix", name: "Tri-X 400", subtitle: "粗颗粒黑白", colorA: hexColor(0x1A1A1A), colorB: hexColor(0xB8B8B8),
              contrast: 1.22, mono: true, monoColor: (0.58, 0.58, 0.58), grain: 0.8, vignette: 0.55),
    FilterDef(id: "cinestill", name: "CineStill 800T", subtitle: "钨丝灯夜色", colorA: hexColor(0x14263F), colorB: hexColor(0xE04A3A),
              saturation: 1.02, contrast: 1.08, temperature: 4300, tint: 6, highlights: 0.75, shadows: 0.18, grain: 0.55, vignette: 0.5),
    FilterDef(id: "vivofilm", name: "Vivo FILM", subtitle: "胶片氛围", colorA: hexColor(0xD9A05B), colorB: hexColor(0x5B7A8C),
              saturation: 0.98, contrast: 1.04, temperature: 6350, tint: 8, highlights: 0.84, shadows: 0.16, grain: 0.4, vignette: 0.3)
]

struct CustomFilter: Identifiable, Codable {
    var id: String
    var name: String
    var baseFilterID: String
    var strength: Double
    var padX: Double
    var padY: Double
    var contrast: Double
    var temperatureShift: Double
    var tintShift: Double
    var saturation: Double
    var sharpness: Double
}

// MARK: - 设置存储

final class SettingsStore: ObservableObject {
    private let d = UserDefaults.standard

    @Published var bodyMode: BodyMode { didSet { d.set(bodyMode.rawValue, forKey: "bodyMode") } }
    @Published var classic: Bool { didSet { d.set(classic, forKey: "classic") } }
    @Published var lightTheme: Bool { didSet { d.set(lightTheme, forKey: "light") } }
    @Published var mossGreen: Bool { didSet { d.set(mossGreen, forKey: "mossGreen") } }
    @Published var x2d169: Bool { didSet { d.set(x2d169, forKey: "x2d169") } }
    @Published var filterID: String { didSet { d.set(filterID, forKey: "filterID") } }
    @Published var filterStrength: Double { didSet { d.set(filterStrength, forKey: "filterStrength") } }
    @Published var padX: Double { didSet { d.set(padX, forKey: "padX") } }
    @Published var padY: Double { didSet { d.set(padY, forKey: "padY") } }
    @Published var hdr: HDRMode { didSet { d.set(hdr.rawValue, forKey: "hdr") } }
    @Published var starburst: StarburstMode { didSet { d.set(starburst.rawValue, forKey: "starburst") } }
    @Published var flash: FlashMode { didSet { d.set(flash.rawValue, forKey: "flash") } }
    @Published var gridOn: Bool { didSet { d.set(gridOn, forKey: "gridOn") } }
    @Published var levelOn: Bool { didSet { d.set(levelOn, forKey: "levelOn") } }
    @Published var shootMode: ShootMode { didSet { d.set(shootMode.rawValue, forKey: "shootMode") } }
    @Published var nightSeconds: Int { didSet { d.set(nightSeconds, forKey: "nightSeconds") } }
    @Published var timerSeconds: Int { didSet { d.set(timerSeconds, forKey: "timerSeconds") } }
    @Published var frameStyle: FrameStyle { didSet { d.set(frameStyle.rawValue, forKey: "frameStyle") } }
    @Published var saveFramed: Bool { didSet { d.set(saveFramed, forKey: "saveFramed") } }
    @Published var keepOriginal: Bool { didSet { d.set(keepOriginal, forKey: "keepOriginal") } }
    @Published var watermarkName: String { didSet { d.set(watermarkName, forKey: "watermarkName") } }
    @Published var shutterSound: Bool { didSet { d.set(shutterSound, forKey: "shutterSound") } }
    @Published var focusSound: Bool { didSet { d.set(focusSound, forKey: "focusSound") } }
    @Published var respectSilent: Bool { didSet { d.set(respectSilent, forKey: "respectSilent") } }
    @Published var volumeShutter: Bool { didSet { d.set(volumeShutter, forKey: "volumeShutter") } }
    @Published var language: String { didSet { d.set(language, forKey: "lang") } }
    @Published var evBias: Double { didSet { d.set(evBias, forKey: "evBias") } }
    // 编辑微调
    @Published var editContrast: Double { didSet { d.set(editContrast, forKey: "editContrast") } }
    @Published var editTemperature: Double { didSet { d.set(editTemperature, forKey: "editTemperature") } }
    @Published var editTint: Double { didSet { d.set(editTint, forKey: "editTint") } }
    @Published var editSaturation: Double { didSet { d.set(editSaturation, forKey: "editSaturation") } }
    @Published var editSharpness: Double { didSet { d.set(editSharpness, forKey: "editSharpness") } }
    @Published var customFilters: [CustomFilter] {
        didSet {
            if let data = try? JSONEncoder().encode(customFilters) {
                d.set(data, forKey: "customFilters")
            }
        }
    }

    init() {
        let d = UserDefaults.standard
        bodyMode = BodyMode(rawValue: d.string(forKey: "bodyMode") ?? "") ?? .xpan
        classic = d.object(forKey: "classic") == nil ? true : d.bool(forKey: "classic")
        lightTheme = d.bool(forKey: "light")
        mossGreen = d.bool(forKey: "mossGreen")
        x2d169 = d.bool(forKey: "x2d169")
        filterID = d.string(forKey: "filterID") ?? "original"
        filterStrength = d.object(forKey: "filterStrength") == nil ? 1.0 : d.double(forKey: "filterStrength")
        padX = d.double(forKey: "padX")
        padY = d.double(forKey: "padY")
        hdr = HDRMode(rawValue: d.string(forKey: "hdr") ?? "") ?? .auto
        starburst = StarburstMode(rawValue: d.string(forKey: "starburst") ?? "") ?? .f148
        flash = FlashMode(rawValue: d.string(forKey: "flash") ?? "") ?? .off
        gridOn = d.object(forKey: "gridOn") == nil ? true : d.bool(forKey: "gridOn")
        levelOn = d.object(forKey: "levelOn") == nil ? true : d.bool(forKey: "levelOn")
        shootMode = ShootMode(rawValue: d.string(forKey: "shootMode") ?? "") ?? .normal
        nightSeconds = d.object(forKey: "nightSeconds") == nil ? 5 : d.integer(forKey: "nightSeconds")
        timerSeconds = d.integer(forKey: "timerSeconds")
        frameStyle = FrameStyle(rawValue: d.string(forKey: "frameStyle") ?? "") ?? .classic
        saveFramed = d.bool(forKey: "saveFramed")
        keepOriginal = d.object(forKey: "keepOriginal") == nil ? true : d.bool(forKey: "keepOriginal")
        watermarkName = d.string(forKey: "watermarkName") ?? "X2D II"
        shutterSound = d.object(forKey: "shutterSound") == nil ? true : d.bool(forKey: "shutterSound")
        focusSound = d.object(forKey: "focusSound") == nil ? true : d.bool(forKey: "focusSound")
        respectSilent = d.object(forKey: "respectSilent") == nil ? true : d.bool(forKey: "respectSilent")
        volumeShutter = d.object(forKey: "volumeShutter") == nil ? true : d.bool(forKey: "volumeShutter")
        language = d.string(forKey: "lang") ?? "zh"
        evBias = d.double(forKey: "evBias")
        editContrast = d.double(forKey: "editContrast")
        editTemperature = d.double(forKey: "editTemperature")
        editTint = d.double(forKey: "editTint")
        editSaturation = d.double(forKey: "editSaturation")
        editSharpness = d.double(forKey: "editSharpness")
        if let data = d.data(forKey: "customFilters"),
           let decoded = try? JSONDecoder().decode([CustomFilter].self, from: data) {
            customFilters = decoded
        } else {
            customFilters = []
        }
    }

    var currentFilter: FilterDef {
        builtinFilters.first(where: { $0.id == filterID }) ?? builtinFilters[0]
    }

    func t(_ zh: String, _ en: String) -> String {
        language == "en" ? en : zh
    }

    func resetEdit() {
        editContrast = 0; editTemperature = 0; editTint = 0
        editSaturation = 0; editSharpness = 0
    }
}

// MARK: - 工具

func smoothstep(_ x: Double) -> Double {
    let c = min(max(x, 0), 1)
    return c * c * (3 - 2 * c)
}

/// 在 [a,b] 区间内把 p 映射为 smoothstep 进度
func phase(_ p: Double, _ a: Double, _ b: Double) -> Double {
    guard b > a else { return p >= b ? 1 : 0 }
    return smoothstep((p - a) / (b - a))
}

func haptic(_ style: UIImpactFeedbackGenerator.FeedbackStyle = .medium) {
    UIImpactFeedbackGenerator(style: style).impactOccurred()
}

func hapticSuccess() {
    UINotificationFeedbackGenerator().notificationOccurred(.success)
}

// MARK: - 主界面动作回调

struct CameraActions {
    var shutter: () -> Void = {}
    var openFilters: () -> Void = {}
    var openEdit: () -> Void = {}
    var openSettings: () -> Void = {}
    var openModeMenu: () -> Void = {}
    var openReview: () -> Void = {}
    var switchBody: (BodyMode) -> Void = { _ in }
    var toggleFront: () -> Void = {}
    var selectFocal: (FocalOption) -> Void = { _ in }
    var focusDone: () -> Void = {}
    var powerLongPress: () -> Void = {}
}
