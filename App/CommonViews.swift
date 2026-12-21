import AVFoundation
import CoreMotion
import SwiftUI
import UIKit

// MARK: - 斜切 H 字标路径（三斜条）

struct HShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let w = rect.width
        let h = rect.height
        let barW = w * 0.26
        let slant = h * 0.255 * (w / max(h, 1)) * 0.55
        // 左竖
        path.move(to: CGPoint(x: rect.minX + slant, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.minX + slant + barW, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.minX + barW, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.closeSubpath()
        // 右竖
        path.move(to: CGPoint(x: rect.maxX - barW, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX - slant, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.maxX - slant - barW, y: rect.maxY))
        path.closeSubpath()
        // 横梁
        let midY = rect.minY + h * 0.44
        let barH = h * 0.13
        let offsetAtMid = slant * (1 - 0.44)
        path.move(to: CGPoint(x: rect.minX + offsetAtMid, y: midY))
        path.addLine(to: CGPoint(x: rect.maxX - slant * 0.44, y: midY))
        path.addLine(to: CGPoint(x: rect.maxX - slant * 0.44 - slant * 0.13, y: midY + barH))
        path.addLine(to: CGPoint(x: rect.minX + offsetAtMid - slant * 0.13, y: midY + barH))
        path.closeSubpath()
        return path
    }
}

/// 红色 H 标（衬线斜体 H + 红底或红字）
struct RedHBadge: View {
    var size: CGFloat
    var filled: Bool = true

    var body: some View {
        ZStack {
            if filled {
                Circle()
                    .fill(LinearGradient(
                        colors: [hexColor(0xE8323A), hexColor(0xB3121B), hexColor(0x8C0D15)],
                        startPoint: .topLeading, endPoint: .bottomTrailing))
                Circle()
                    .stroke(Color.white.opacity(0.25), lineWidth: 1)
            }
            Text("H")
                .font(.system(size: size * 0.52, weight: .bold, design: .serif))
                .italic()
                .foregroundColor(filled ? .white : hexColor(0xD62027))
                .offset(y: -size * 0.01)
        }
        .frame(width: size, height: size)
    }
}

// MARK: - 快门钮（红 H 标）

struct ShutterButton: View {
    var diameter: CGFloat
    var isPowerMode: Bool = false
    var powerProgress: Double = 0
    var action: () -> Void
    var onPowerLongPress: (() -> Void)? = nil

    @State private var pressed = false
    @State private var holdProgress: Double = 0
    @State private var holdTimer: Timer?

    var body: some View {
        ZStack {
            // 外圈金属环
            Circle()
                .fill(LinearGradient(colors: [hexColor(0x5A5A5E), hexColor(0x2A2A2E), hexColor(0x4A4A4E)],
                                     startPoint: .topLeading, endPoint: .bottomTrailing))
                .frame(width: diameter, height: diameter)
                .shadow(color: .black.opacity(0.55), radius: 6, y: 3)
            // 红钮面
            Circle()
                .fill(RadialGradient(colors: [hexColor(0xF04A50), hexColor(0xC8141E), hexColor(0x8C0D15)],
                                     center: UnitPoint(x: 0.35, y: 0.3),
                                     startRadius: diameter * 0.05,
                                     endRadius: diameter * 0.62))
                .frame(width: diameter * 0.86, height: diameter * 0.86)
            Circle()
                .stroke(Color.white.opacity(0.28), lineWidth: 1)
                .frame(width: diameter * 0.86, height: diameter * 0.86)

            if isPowerMode {
                Image(systemName: "power")
                    .font(.system(size: diameter * 0.34, weight: .semibold))
                    .foregroundColor(.white)
                Circle()
                    .trim(from: 0, to: max(powerProgress, holdProgress))
                    .stroke(hexColor(0xFF8A2A), style: StrokeStyle(lineWidth: 3.5, lineCap: .round))
                    .frame(width: diameter * 0.94, height: diameter * 0.94)
                    .rotationEffect(.degrees(-90))
            } else {
                Text("H")
                    .font(.system(size: diameter * 0.44, weight: .bold, design: .serif))
                    .italic()
                    .foregroundColor(.white)
                    .shadow(color: .black.opacity(0.35), radius: 1, y: 1)
            }
        }
        .scaleEffect(pressed ? 0.92 : 1.0)
        .animation(.spring(response: 0.22, dampingFraction: 0.6), value: pressed)
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in
                    if !pressed {
                        pressed = true
                        haptic(.light)
                        if isPowerMode { startHold() }
                    }
                }
                .onEnded { _ in
                    pressed = false
                    if isPowerMode {
                        stopHold(completed: false)
                    } else {
                        action()
                    }
                }
        )
    }

    private func startHold() {
        holdProgress = 0
        holdTimer?.invalidate()
        let start = Date()
        holdTimer = Timer.scheduledTimer(withTimeInterval: 0.016, repeats: true) { timer in
            let elapsed = Date().timeIntervalSince(start)
            holdProgress = min(elapsed / 0.48, 1.0)
            if holdProgress >= 1.0 {
                timer.invalidate()
                stopHold(completed: true)
            }
        }
    }

    private func stopHold(completed: Bool) {
        holdTimer?.invalidate()
        holdTimer = nil
        if completed {
            haptic(.heavy)
            onPowerLongPress?()
        }
        withAnimation(.easeOut(duration: 0.18)) { holdProgress = 0 }
    }
}

// MARK: - 字标与小控件

struct Wordmark: View {
    var size: CGFloat = 17
    var color: Color = .white
    var body: some View {
        Text("HASSELBLAD")
            .font(.system(size: size, weight: .medium, design: .serif))
            .italic()
            .kerning(size * 0.34)
            .foregroundColor(color)
    }
}

struct CircleIconButton: View {
    var icon: String
    var size: CGFloat = 38
    var active: Bool = false
    var dark: Bool = true
    var action: () -> Void

    private var fillColor: Color {
        dark ? Color.black.opacity(0.42) : Color.white.opacity(0.75)
    }

    private var strokeColor: Color {
        Color.white.opacity(dark ? 0.22 : 0.5)
    }

    private var iconColor: Color {
        if active { return hexColor(0xFF8A2A) }
        return dark ? .white : hexColor(0x222226)
    }

    var body: some View {
        Button(action: { haptic(.light); action() }) {
            ZStack {
                Circle().fill(fillColor)
                Circle().stroke(strokeColor, lineWidth: 0.8)
                Image(systemName: icon)
                    .font(.system(size: size * 0.42, weight: .medium))
                    .foregroundColor(iconColor)
            }
            .frame(width: size, height: size)
        }
        .buttonStyle(.plain)
    }
}

struct CapsuleChip: View {
    var text: String
    var active: Bool = false
    var dark: Bool = true
    var fontSize: CGFloat = 12
    var action: () -> Void

    private var textColor: Color {
        if active { return hexColor(0xFF8A2A) }
        return dark ? .white : hexColor(0x222226)
    }

    private var fillColor: Color {
        dark ? Color.black.opacity(0.42) : Color.white.opacity(0.8)
    }

    private var strokeColor: Color {
        if active { return hexColor(0xFF8A2A).opacity(0.7) }
        return Color.white.opacity(dark ? 0.22 : 0.5)
    }

    var body: some View {
        Button(action: { haptic(.light); action() }) {
            Text(text)
                .font(.system(size: fontSize, weight: .semibold, design: .rounded))
                .foregroundColor(textColor)
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(Capsule().fill(fillColor))
                .overlay(Capsule().stroke(strokeColor, lineWidth: 0.8))
        }
        .buttonStyle(.plain)
    }
}

// MARK: - 程序化皮革纹理

struct LeatherView: View {
    var base: Color = hexColor(0x171719)
    var cornerRadius: CGFloat = 30

    var body: some View {
        Canvas { context, size in
            let rect = CGRect(origin: .zero, size: size)
            let path = Path(roundedRect: rect, cornerRadius: cornerRadius)
            context.fill(path, with: .linearGradient(
                Gradient(colors: [base.opacity(1), base.opacity(0.82), base.opacity(1)]),
                startPoint: CGPoint(x: 0, y: 0),
                endPoint: CGPoint(x: size.width, y: size.height)))
            // 噪点颗粒（确定性伪随机）
            var seed: UInt64 = 987654321
            func rand() -> Double {
                seed = seed &* 6364136223846793005 &+ 1442695040888963407
                return Double((seed >> 33) % 100000) / 100000.0
            }
            let count = Int(size.width * size.height / 90)
            for _ in 0..<count {
                let x = rand() * size.width
                let y = rand() * size.height
                let r = 0.6 + rand() * 1.5
                let light = rand() > 0.5
                let dot = Path(ellipseIn: CGRect(x: x, y: y, width: r, height: r * 0.7))
                context.fill(dot, with: .color(light ? Color.white.opacity(0.055)
                                                     : Color.black.opacity(0.16)))
            }
            // 边缘高光
            context.stroke(path, with: .linearGradient(
                Gradient(colors: [Color.white.opacity(0.28), Color.white.opacity(0.02),
                                  Color.black.opacity(0.4)]),
                startPoint: CGPoint(x: 0, y: 0),
                endPoint: CGPoint(x: size.width, y: size.height)),
                lineWidth: 1.4)
        }
    }
}

// MARK: - 程序化冬日风景卡（开场拼贴用）

struct WinterCardView: View {
    var seed: Int

    private var palette: (skyTop: Color, skyBottom: Color, mountain: Color, tree: Color, lamp: Color) {
        let palettes: [(UInt32, UInt32, UInt32, UInt32, UInt32)] = [
            (0x1B2A4A, 0xE8A56B, 0x3A4A6B, 0x14261E, 0xFFC46B),
            (0x0E2233, 0x7FB2C9, 0x2C4457, 0x0F2A24, 0xFFE1A0),
            (0x2A1E3F, 0xD98A7A, 0x4A3A5E, 0x1B2E26, 0xFFB86B),
            (0x12303A, 0xB8D4DE, 0x3E5E6B, 0x14302A, 0xFFD98A),
            (0x1F2A1E, 0xE5C98A, 0x45543E, 0x12261C, 0xFFC46B),
            (0x33222E, 0xE8B4A0, 0x5E4450, 0x1E2A24, 0xFFE8B0)
        ]
        let p = palettes[abs(seed) % palettes.count]
        return (hexColor(p.0), hexColor(p.1), hexColor(p.2), hexColor(p.3), hexColor(p.4))
    }

    var body: some View {
        Canvas { context, size in
            let w = size.width
            let h = size.height
            let pal = palette
            var rngState = UInt64(abs(seed) &* 2654435761 &+ 97)
            func rand() -> Double {
                rngState = rngState &* 6364136223846793005 &+ 1442695040888963407
                return Double((rngState >> 33) % 100000) / 100000.0
            }
            // 天空
            context.fill(Path(CGRect(origin: .zero, size: size)),
                         with: .linearGradient(Gradient(colors: [pal.skyTop, pal.skyBottom]),
                                               startPoint: .zero,
                                               endPoint: CGPoint(x: 0, y: h * 0.72)))
            // 月亮/落日
            let sunX = w * (0.2 + rand() * 0.6)
            let sunY = h * (0.18 + rand() * 0.2)
            let sunR = h * 0.09
            context.fill(Path(ellipseIn: CGRect(x: sunX - sunR * 2.2, y: sunY - sunR * 2.2,
                                                width: sunR * 4.4, height: sunR * 4.4)),
                         with: .radialGradient(Gradient(colors: [pal.lamp.opacity(0.5), .clear]),
                                               center: CGPoint(x: sunX, y: sunY),
                                               startRadius: 0, endRadius: sunR * 2.2))
            context.fill(Path(ellipseIn: CGRect(x: sunX - sunR, y: sunY - sunR,
                                                width: sunR * 2, height: sunR * 2)),
                         with: .color(Color.white.opacity(0.92)))
            // 远山
            var mountain = Path()
            mountain.move(to: CGPoint(x: 0, y: h * 0.66))
            var x = 0.0
            while x < w {
                let peakH = h * (0.34 + rand() * 0.22)
                let step = w * (0.14 + rand() * 0.12)
                mountain.addLine(to: CGPoint(x: x + step / 2, y: h * 0.66 - peakH))
                mountain.addLine(to: CGPoint(x: x + step, y: h * 0.66))
                x += step
            }
            mountain.addLine(to: CGPoint(x: w, y: h))
            mountain.addLine(to: CGPoint(x: 0, y: h))
            mountain.closeSubpath()
            context.fill(mountain, with: .color(pal.mountain.opacity(0.9)))
            // 山顶雪
            context.fill(mountain, with: .linearGradient(
                Gradient(colors: [Color.white.opacity(0.55), Color.white.opacity(0)]),
                startPoint: CGPoint(x: 0, y: h * 0.2),
                endPoint: CGPoint(x: 0, y: h * 0.62)))
            // 雪地
            var ground = Path()
            ground.move(to: CGPoint(x: 0, y: h * 0.74))
            ground.addQuadCurve(to: CGPoint(x: w, y: h * 0.78),
                                control: CGPoint(x: w * 0.5, y: h * 0.68))
            ground.addLine(to: CGPoint(x: w, y: h))
            ground.addLine(to: CGPoint(x: 0, y: h))
            ground.closeSubpath()
            context.fill(ground, with: .linearGradient(
                Gradient(colors: [Color.white.opacity(0.96), hexColor(0xC9D6E4)]),
                startPoint: CGPoint(x: 0, y: h * 0.7),
                endPoint: CGPoint(x: 0, y: h)))
            // 松林
            for _ in 0..<26 {
                let tx = rand() * w
                let baseY = h * (0.72 + rand() * 0.2)
                let treeH = h * (0.1 + rand() * 0.16)
                let treeW = treeH * 0.42
                var tree = Path()
                tree.move(to: CGPoint(x: tx, y: baseY - treeH))
                tree.addLine(to: CGPoint(x: tx + treeW / 2, y: baseY))
                tree.addLine(to: CGPoint(x: tx - treeW / 2, y: baseY))
                tree.closeSubpath()
                context.fill(tree, with: .color(pal.tree))
                // 树冠雪
                var cap = Path()
                cap.move(to: CGPoint(x: tx, y: baseY - treeH))
                cap.addLine(to: CGPoint(x: tx + treeW * 0.18, y: baseY - treeH * 0.72))
                cap.addLine(to: CGPoint(x: tx - treeW * 0.18, y: baseY - treeH * 0.72))
                cap.closeSubpath()
                context.fill(cap, with: .color(Color.white.opacity(0.85)))
            }
            // 暖灯小屋
            let houseX = w * (0.14 + rand() * 0.6)
            let houseY = h * 0.8
            let houseW = w * 0.13
            let houseH = h * 0.11
            context.fill(Path(CGRect(x: houseX, y: houseY, width: houseW, height: houseH)),
                         with: .color(hexColor(0x3A2A22)))
            var roof = Path()
            roof.move(to: CGPoint(x: houseX - houseW * 0.12, y: houseY))
            roof.addLine(to: CGPoint(x: houseX + houseW * 0.5, y: houseY - houseH * 0.55))
            roof.addLine(to: CGPoint(x: houseX + houseW * 1.12, y: houseY))
            roof.closeSubpath()
            context.fill(roof, with: .color(Color.white.opacity(0.95)))
            context.fill(Path(CGRect(x: houseX + houseW * 0.32, y: houseY + houseH * 0.3,
                                     width: houseW * 0.36, height: houseH * 0.42)),
                         with: .color(pal.lamp))
            context.fill(Path(ellipseIn: CGRect(x: houseX + houseW * 0.5 - houseW * 0.7,
                                                y: houseY + houseH * 0.5 - houseW * 0.7,
                                                width: houseW * 1.4, height: houseW * 1.4)),
                         with: .radialGradient(Gradient(colors: [pal.lamp.opacity(0.45), .clear]),
                                               center: CGPoint(x: houseX + houseW * 0.5,
                                                               y: houseY + houseH * 0.5),
                                               startRadius: 0, endRadius: houseW * 0.7))
            // 飘雪点
            for _ in 0..<40 {
                let sx = rand() * w
                let sy = rand() * h * 0.8
                let r = 0.8 + rand() * 1.8
                context.fill(Path(ellipseIn: CGRect(x: sx, y: sy, width: r, height: r)),
                             with: .color(Color.white.opacity(0.75)))
            }
        }
    }
}

// MARK: - 相机插画（选模式卡）

struct CameraIllustration: View {
    var kind: BodyMode

    var body: some View {
        Canvas { context, size in
            let w = size.width
            let h = size.height
            if kind == .xpan {
                // XPAN 宽幅机身
                let bodyRect = CGRect(x: w * 0.04, y: h * 0.3, width: w * 0.92, height: h * 0.42)
                context.fill(Path(roundedRect: bodyRect, cornerRadius: h * 0.07),
                             with: .linearGradient(Gradient(colors: [hexColor(0x3A3A3E), hexColor(0x171719)]),
                                                   startPoint: CGPoint(x: 0, y: bodyRect.minY),
                                                   endPoint: CGPoint(x: 0, y: bodyRect.maxY)))
                // 顶盖
                let topRect = CGRect(x: w * 0.04, y: h * 0.22, width: w * 0.92, height: h * 0.12)
                context.fill(Path(roundedRect: topRect, cornerRadius: h * 0.05),
                             with: .linearGradient(Gradient(colors: [hexColor(0xC9C9CE), hexColor(0x7A7A80)]),
                                                   startPoint: CGPoint(x: 0, y: topRect.minY),
                                                   endPoint: CGPoint(x: 0, y: topRect.maxY)))
                // 镜头
                let lensC = CGPoint(x: w * 0.5, y: h * 0.51)
                let lensR = h * 0.17
                context.fill(Path(ellipseIn: CGRect(x: lensC.x - lensR, y: lensC.y - lensR,
                                                    width: lensR * 2, height: lensR * 2)),
                             with: .color(hexColor(0x0C0C0E)))
                context.stroke(Path(ellipseIn: CGRect(x: lensC.x - lensR, y: lensC.y - lensR,
                                                      width: lensR * 2, height: lensR * 2)),
                               with: .color(hexColor(0x9A9AA0)), lineWidth: 2)
                context.fill(Path(ellipseIn: CGRect(x: lensC.x - lensR * 0.55, y: lensC.y - lensR * 0.55,
                                                    width: lensR * 1.1, height: lensR * 1.1)),
                             with: .radialGradient(Gradient(colors: [hexColor(0x3E6B8C), hexColor(0x0A1420)]),
                                                   center: CGPoint(x: lensC.x - lensR * 0.2, y: lensC.y - lensR * 0.2),
                                                   startRadius: 0, endRadius: lensR))
                // 取景窗 + 红标
                context.fill(Path(roundedRect: CGRect(x: w * 0.12, y: h * 0.38, width: w * 0.16, height: h * 0.1),
                                  cornerRadius: 3),
                             with: .color(hexColor(0x22303E)))
                context.fill(Path(ellipseIn: CGRect(x: w * 0.86, y: h * 0.38, width: h * 0.11, height: h * 0.11)),
                             with: .color(hexColor(0xD62027)))
            } else {
                // X2D 机身 + 手柄
                let bodyRect = CGRect(x: w * 0.1, y: h * 0.16, width: w * 0.62, height: h * 0.68)
                context.fill(Path(roundedRect: bodyRect, cornerRadius: h * 0.09),
                             with: .linearGradient(Gradient(colors: [hexColor(0x4A4A4E), hexColor(0x1D1D20)]),
                                                   startPoint: CGPoint(x: 0, y: bodyRect.minY),
                                                   endPoint: CGPoint(x: 0, y: bodyRect.maxY)))
                let gripRect = CGRect(x: w * 0.66, y: h * 0.2, width: w * 0.26, height: h * 0.64)
                context.fill(Path(roundedRect: gripRect, cornerRadius: h * 0.12),
                             with: .linearGradient(Gradient(colors: [hexColor(0x26262A), hexColor(0x101012)]),
                                                   startPoint: CGPoint(x: gripRect.minX, y: 0),
                                                   endPoint: CGPoint(x: gripRect.maxX, y: 0)))
                // 镜头筒
                let lensC = CGPoint(x: w * 0.4, y: h * 0.5)
                let lensR = h * 0.24
                context.fill(Path(ellipseIn: CGRect(x: lensC.x - lensR, y: lensC.y - lensR,
                                                    width: lensR * 2, height: lensR * 2)),
                             with: .color(hexColor(0x0C0C0E)))
                context.stroke(Path(ellipseIn: CGRect(x: lensC.x - lensR, y: lensC.y - lensR,
                                                      width: lensR * 2, height: lensR * 2)),
                               with: .color(hexColor(0x8A8A90)), lineWidth: 2.5)
                context.fill(Path(ellipseIn: CGRect(x: lensC.x - lensR * 0.62, y: lensC.y - lensR * 0.62,
                                                    width: lensR * 1.24, height: lensR * 1.24)),
                             with: .radialGradient(Gradient(colors: [hexColor(0x4A7A9C), hexColor(0x08101C)]),
                                                   center: CGPoint(x: lensC.x - lensR * 0.25, y: lensC.y - lensR * 0.25),
                                                   startRadius: 0, endRadius: lensR * 1.1))
                // 红 H 快门
                let shutterC = CGPoint(x: w * 0.79, y: h * 0.34)
                let shutterR = h * 0.085
                context.fill(Path(ellipseIn: CGRect(x: shutterC.x - shutterR, y: shutterC.y - shutterR,
                                                    width: shutterR * 2, height: shutterR * 2)),
                             with: .radialGradient(Gradient(colors: [hexColor(0xF04A50), hexColor(0xA30F18)]),
                                                   center: CGPoint(x: shutterC.x - shutterR * 0.3, y: shutterC.y - shutterR * 0.3),
                                                   startRadius: 0, endRadius: shutterR * 1.4))
                // EV 拨轮
                context.fill(Path(roundedRect: CGRect(x: w * 0.16, y: h * 0.1, width: w * 0.2, height: h * 0.07),
                                  cornerRadius: 3),
                             with: .color(hexColor(0x6A6A70)))
            }
        }
    }
}

// MARK: - 取景辅助层

struct CornerBrackets: View {
    var color: Color = .white.opacity(0.85)
    var length: CGFloat = 22
    var inset: CGFloat = 12

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            Path { path in
                // 左上
                path.move(to: CGPoint(x: inset, y: inset + length))
                path.addLine(to: CGPoint(x: inset, y: inset))
                path.addLine(to: CGPoint(x: inset + length, y: inset))
                // 右上
                path.move(to: CGPoint(x: w - inset - length, y: inset))
                path.addLine(to: CGPoint(x: w - inset, y: inset))
                path.addLine(to: CGPoint(x: w - inset, y: inset + length))
                // 右下
                path.move(to: CGPoint(x: w - inset, y: h - inset - length))
                path.addLine(to: CGPoint(x: w - inset, y: h - inset))
                path.addLine(to: CGPoint(x: w - inset - length, y: h - inset))
                // 左下
                path.move(to: CGPoint(x: inset + length, y: h - inset))
                path.addLine(to: CGPoint(x: inset, y: h - inset))
                path.addLine(to: CGPoint(x: inset, y: h - inset - length))
            }
            .stroke(color, style: StrokeStyle(lineWidth: 1.6, lineCap: .round))
        }
        .allowsHitTesting(false)
    }
}

struct GridLines: View {
    var body: some View {
        GeometryReader { geo in
            Path { path in
                let w = geo.size.width
                let h = geo.size.height
                for i in 1...2 {
                    let x = w * CGFloat(i) / 3
                    path.move(to: CGPoint(x: x, y: 0))
                    path.addLine(to: CGPoint(x: x, y: h))
                    let y = h * CGFloat(i) / 3
                    path.move(to: CGPoint(x: 0, y: y))
                    path.addLine(to: CGPoint(x: w, y: y))
                }
            }
            .stroke(Color.white.opacity(0.28), lineWidth: 0.7)
        }
        .allowsHitTesting(false)
    }
}

// MARK: - 水平仪

final class LevelModel: ObservableObject {
    @Published var angle: Double = 0
    private let manager = CMMotionManager()

    func start() {
        guard manager.isDeviceMotionAvailable, !manager.isDeviceMotionActive else { return }
        manager.deviceMotionUpdateInterval = 1.0 / 30.0
        manager.startDeviceMotionUpdates(to: .main) { [weak self] motion, _ in
            guard let self, let gravity = motion?.gravity else { return }
            // 横屏下以重力在 x/y 平面的方向估算倾角
            let roll = atan2(gravity.y, gravity.x) * 180 / Double.pi
            var normalized = roll + 90
            if normalized > 180 { normalized -= 360 }
            if normalized < -180 { normalized += 360 }
            if abs(normalized) > 90 {
                normalized = normalized > 0 ? normalized - 180 : normalized + 180
            }
            self.angle = normalized
        }
    }

    func stop() {
        manager.stopDeviceMotionUpdates()
    }
}

struct LevelIndicator: View {
    @StateObject private var model = LevelModel()

    var body: some View {
        ZStack {
            Capsule()
                .fill(Color.black.opacity(0.35))
                .frame(width: 92, height: 18)
            HStack(spacing: 0) {
                Rectangle()
                    .fill(abs(model.angle) < 1.5 ? hexColor(0x3ED97A) : Color.white.opacity(0.9))
                    .frame(width: 26, height: 1.6)
                Circle()
                    .stroke(abs(model.angle) < 1.5 ? hexColor(0x3ED97A) : Color.white.opacity(0.9),
                            lineWidth: 1.4)
                    .frame(width: 9, height: 9)
                    .padding(.horizontal, 3)
                Rectangle()
                    .fill(abs(model.angle) < 1.5 ? hexColor(0x3ED97A) : Color.white.opacity(0.9))
                    .frame(width: 26, height: 1.6)
            }
            .rotationEffect(.degrees(-model.angle))
        }
        .onAppear { model.start() }
        .onDisappear { model.stop() }
        .allowsHitTesting(false)
    }
}

// MARK: - 取景框（预览 + 对焦 + 叠加层）

struct ViewfinderView: View {
    @ObservedObject var camera: CameraManager
    @ObservedObject var settings: SettingsStore
    var cornerRadius: CGFloat = 7
    var doubleOverlay: UIImage? = nil
    var onFocus: (() -> Void)? = nil

    @State private var focusPoint: CGPoint? = nil
    @State private var focusScale: CGFloat = 1.4
    @State private var focusOpacity: Double = 0

    /// 出画面后诊断行自动消失。
    private var previewLive: Bool {
        camera.authorized && camera.isRunning && camera.hasInput
    }

    private var diagnosticText: String {
        let auth: String
        switch camera.authStatus {
        case .authorized: auth = "已授权"
        case .notDetermined: auth = "未决定"
        case .denied: auth = "已拒绝"
        case .restricted: auth = "受限制"
        @unknown default: auth = "未知"
        }
        var text = "权限:\(auth) · Session:\(camera.isRunning ? "运行" : "未运行")"
            + " · 输入:\(camera.hasInput ? "有" : "无")"
        if let error = camera.lastError {
            text += " · \(error)"
        }
        return text
    }

    var body: some View {
        GeometryReader { geo in
            ZStack {
                Color.black
                if camera.authorized {
                    CameraPreviewView(camera: camera)
                } else {
                    LinearGradient(colors: [hexColor(0x1C2733), hexColor(0x0E141C)],
                                   startPoint: .top, endPoint: .bottom)
                    VStack(spacing: 10) {
                        Image(systemName: "camera.fill")
                            .font(.system(size: 30))
                            .foregroundColor(.white.opacity(0.5))
                        Text(settings.t("需要相机权限才能取景", "Camera permission needed"))
                            .font(.system(size: 13))
                            .foregroundColor(.white.opacity(0.7))
                        if camera.authStatus == .denied
                            || camera.authStatus == .restricted {
                            Button {
                                if let url = URL(string: UIApplication.openSettingsURLString) {
                                    UIApplication.shared.open(url)
                                }
                            } label: {
                                Text(settings.t("去设置打开", "Open Settings"))
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundColor(.white)
                                    .padding(.horizontal, 18)
                                    .padding(.vertical, 8)
                                    .background(Capsule().fill(hexColor(0xD62027)))
                            }
                            .buttonStyle(.plain)
                        } else if camera.authStatus == .notDetermined {
                            Button {
                                camera.start()
                            } label: {
                                Text(settings.t("允许相机权限", "Allow Camera"))
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundColor(.white)
                                    .padding(.horizontal, 18)
                                    .padding(.vertical, 8)
                                    .background(Capsule().fill(hexColor(0xD62027)))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                if let overlay = doubleOverlay {
                    Image(uiImage: overlay)
                        .resizable()
                        .scaledToFill()
                        .opacity(0.5)
                        .clipped()
                }
                if settings.gridOn { GridLines() }
                CornerBrackets()
                // 底部暗角
                LinearGradient(colors: [.clear, Color.black.opacity(0.32)],
                               startPoint: UnitPoint(x: 0.5, y: 0.62),
                               endPoint: .bottom)
                    .allowsHitTesting(false)
                if !previewLive {
                    VStack {
                        Spacer()
                        HStack {
                            Text(diagnosticText)
                                .font(.system(size: 10, weight: .medium,
                                              design: .monospaced))
                                .foregroundColor(.white.opacity(0.75))
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(Capsule().fill(Color.black.opacity(0.55)))
                            Spacer()
                        }
                    }
                    .padding(10)
                    .allowsHitTesting(false)
                }
                if let point = focusPoint {
                    RoundedRectangle(cornerRadius: 3)
                        .stroke(hexColor(0xFFC93C), lineWidth: 1.6)
                        .frame(width: 62, height: 62)
                        .scaleEffect(focusScale)
                        .opacity(focusOpacity)
                        .position(point)
                        .allowsHitTesting(false)
                }
            }
            .contentShape(Rectangle())
            .onTapGesture { location in
                let normalized = CGPoint(x: location.x / max(geo.size.width, 1),
                                         y: location.y / max(geo.size.height, 1))
                camera.focusAndExpose(at: normalized)
                focusPoint = location
                focusScale = 1.45
                focusOpacity = 1
                withAnimation(.spring(response: 0.32, dampingFraction: 0.7)) {
                    focusScale = 1.0
                }
                withAnimation(.easeOut(duration: 0.5).delay(0.7)) {
                    focusOpacity = 0
                }
                haptic(.light)
                onFocus?()
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius))
    }
}
