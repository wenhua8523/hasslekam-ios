import SwiftUI

/// X2D 开机动画：5.6s 线性进度，阶段占比照原版实测
struct X2DBootView: View {
    var start: Date
    var cornerRadius: CGFloat = 10

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            TimelineView(.animation) { timeline in
                let elapsed: Double = timeline.date.timeIntervalSince(start)
                let p: Double = min(max(elapsed / 5.6, 0), 1)

                let blackAlpha: Double = 1 - phase(p, 0.92, 1.0)
                let hAlpha: Double = phase(p, 0.03, 0.17) * (1 - phase(p, 0.51, 0.58))
                let sweep: Double = phase(p, 0.04, 0.43)
                let glowAlpha: Double = phase(p, 0.20, 0.42) * (1 - phase(p, 0.49, 0.58)) * 0.52
                let strokeGlow: Double = phase(p, 0.28, 0.40) * (1 - phase(p, 0.44, 0.51))
                let whiteFill: Double = phase(p, 0.30, 0.44) * (1 - phase(p, 0.51, 0.58))
                let wordAlpha: Double = phase(p, 0.62, 0.78) * (1 - phase(p, 0.89, 0.96))
                let wordExpand: Double = 0.4 + phase(p, 0.62, 0.84) * 0.64

                let hHeight: CGFloat = min(w, h) * 0.255
                let hWidth: CGFloat = hHeight * 0.82
                let bandCenter: Double = -0.25 + sweep * 1.5

                ZStack {
                    Color.black.opacity(blackAlpha)

                    // 冷色径向光晕
                    Ellipse()
                        .fill(RadialGradient(
                            colors: [hexColor(0x8FB4D9).opacity(glowAlpha), .clear],
                            center: .center, startRadius: 0, endRadius: min(w, h) * 0.62))
                        .frame(width: min(w, h) * 1.5, height: min(w, h) * 1.1)

                    if hAlpha > 0.01 {
                        ZStack {
                            // 描边辉光
                            ForEach(1..<4, id: \.self) { layer in
                                HShape()
                                    .stroke(Color.white.opacity(0.20 * strokeGlow),
                                            lineWidth: hHeight * 0.055 * CGFloat(layer))
                                    .blur(radius: CGFloat(layer) * 3)
                            }
                            // 金属扫光填充
                            HShape()
                                .fill(LinearGradient(
                                    stops: [
                                        Gradient.Stop(color: hexColor(0x6A6E75), location: 0),
                                        Gradient.Stop(color: hexColor(0xB9BEC6),
                                                      location: min(max(bandCenter - 0.22, 0.01), 0.98)),
                                        Gradient.Stop(color: .white,
                                                      location: min(max(bandCenter, 0.02), 0.99)),
                                        Gradient.Stop(color: hexColor(0x7E838C),
                                                      location: min(max(bandCenter + 0.22, 0.03), 1.0)),
                                        Gradient.Stop(color: hexColor(0x565A61), location: 1)
                                    ],
                                    startPoint: .leading, endPoint: .trailing))
                            // 白色填充叠加
                            HShape()
                                .fill(Color.white.opacity(whiteFill * 0.55))
                        }
                        .frame(width: hWidth, height: hHeight)
                        .opacity(hAlpha)
                    }

                    if wordAlpha > 0.01 {
                        wordmark(w: w, h: h, wordExpand: wordExpand, wordAlpha: wordAlpha)
                    }
                }
                .frame(width: w, height: h)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius))
        .allowsHitTesting(false)
    }

    private func wordmark(w: CGFloat, h: CGFloat, wordExpand: Double,
                          wordAlpha: Double) -> some View {
        let wordWidth: CGFloat = w * 0.42
        return Text("HASSELBLAD")
            .font(.system(size: w * 0.037, weight: .medium, design: .serif))
            .italic()
            .kerning(w * 0.0125)
            .foregroundColor(.white)
            .frame(width: wordWidth)
            .mask(
                Rectangle()
                    .frame(width: wordWidth * wordExpand, height: h * 0.3)
            )
            .opacity(wordAlpha)
    }
}

/// 等待长按电源键的黑屏状态
struct X2DPowerWaitView: View {
    var cornerRadius: CGFloat = 10
    var hint: String

    var body: some View {
        ZStack {
            Color.black
            VStack(spacing: 14) {
                HShape()
                    .fill(Color.white.opacity(0.16))
                    .frame(width: 54, height: 66)
                Text(hint)
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundColor(.white.opacity(0.45))
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius))
        .allowsHitTesting(false)
    }
}
