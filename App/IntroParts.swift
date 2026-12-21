import SwiftUI

// MARK: - 圣诞挂球

struct OrnamentView: View {
    var radius: CGFloat

    var body: some View {
        ZStack {
            // 辉光
            Circle()
                .fill(RadialGradient(colors: [hexColor(0xFFC46B).opacity(0.45), .clear],
                                     center: .center, startRadius: 0, endRadius: radius * 1.9))
                .frame(width: radius * 3.8, height: radius * 3.8)
            // 挂环
            Circle()
                .stroke(LinearGradient(colors: [hexColor(0xE8C97A), hexColor(0x9A7A34)],
                                       startPoint: .top, endPoint: .bottom),
                        lineWidth: radius * 0.09)
                .frame(width: radius * 0.52, height: radius * 0.52)
                .offset(y: -radius * 1.08)
            // 球帽
            RoundedRectangle(cornerRadius: radius * 0.08)
                .fill(LinearGradient(colors: [hexColor(0xE8C97A), hexColor(0x9A7A34)],
                                     startPoint: .top, endPoint: .bottom))
                .frame(width: radius * 0.62, height: radius * 0.34)
                .offset(y: -radius * 0.86)
            // 金球
            Circle()
                .fill(RadialGradient(colors: [hexColor(0xFFE9B0), hexColor(0xE0A93E), hexColor(0x8C5E14)],
                                     center: UnitPoint(x: 0.34, y: 0.28),
                                     startRadius: radius * 0.08, endRadius: radius * 1.25))
                .frame(width: radius * 2, height: radius * 2)
                .shadow(color: .black.opacity(0.5), radius: 10, y: 5)
            // 雪花纹
            Canvas { context, size in
                let center = CGPoint(x: size.width / 2, y: size.height / 2)
                var path = Path()
                for i in 0..<6 {
                    let angle = Double(i) * Double.pi / 3
                    let end = CGPoint(x: center.x + cos(angle) * radius * 0.58,
                                      y: center.y + sin(angle) * radius * 0.58)
                    path.move(to: center)
                    path.addLine(to: end)
                    let mid = CGPoint(x: center.x + cos(angle) * radius * 0.36,
                                      y: center.y + sin(angle) * radius * 0.36)
                    for sign in [-0.7, 0.7] {
                        path.move(to: mid)
                        path.addLine(to: CGPoint(x: mid.x + cos(angle + sign) * radius * 0.2,
                                                 y: mid.y + sin(angle + sign) * radius * 0.2))
                    }
                }
                context.stroke(path, with: .color(Color.white.opacity(0.9)),
                               style: StrokeStyle(lineWidth: max(1.4, radius * 0.05), lineCap: .round))
            }
            .frame(width: radius * 2, height: radius * 2)
            // 高光
            Ellipse()
                .fill(Color.white.opacity(0.75))
                .frame(width: radius * 0.5, height: radius * 0.3)
                .rotationEffect(.degrees(-32))
                .offset(x: -radius * 0.42, y: -radius * 0.52)
                .blur(radius: 2)
        }
        .frame(width: radius * 2.4, height: radius * 2.8)
    }
}

// MARK: - 照片拼贴

struct CollageView: View {
    var start: Date

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            TimelineView(.animation) { timeline in
                let t: Double = max(timeline.date.timeIntervalSince(start), 0)
                let globalAlpha: Double = phase(t, 0.06, 0.97)
                ZStack {
                    ForEach(0..<8, id: \.self) { i in
                        collageCard(index: i, t: t, w: w, h: h, globalAlpha: globalAlpha)
                    }
                    // 中央暗角衬托文字
                    Ellipse()
                        .fill(RadialGradient(colors: [Color.black.opacity(0.88), Color.black.opacity(0)],
                                             center: .center, startRadius: 0, endRadius: w * 0.36))
                        .frame(width: w * 0.86, height: h * 1.15)
                        .position(x: w / 2, y: h / 2)
                        .allowsHitTesting(false)
                }
            }
        }
        .allowsHitTesting(false)
    }

    private func collageCard(index i: Int, t: Double, w: CGFloat, h: CGFloat,
                             globalAlpha: Double) -> some View {
        let column: Int = i % 2
        let band: Int = i / 2
        let baseX: CGFloat = column == 0 ? w * 0.16 : w * 0.82
        let bandY: [CGFloat] = [0.16, 0.31, 0.72, 0.88]
        let baseY: CGFloat = h * bandY[band]
        let direction: Double = band % 2 == 0 ? 1 : -1
        let drift: Double = sin(t * 0.11 * direction + Double(i) * 1.7) * 34
        let floatY: Double = sin(t * (0.8 + Double(i % 3) * 0.22) + Double(i)) * 9
        let rotation: Double = sin(t * 0.24 + Double(i) * 2.1) * 4.5
        let cardW: CGFloat = min(w, h) * 0.52
        return WinterCardView(seed: i * 13 + 5)
            .frame(width: cardW, height: cardW * 0.72)
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12)
                .stroke(Color.white.opacity(0.35), lineWidth: 1))
            .shadow(color: .black.opacity(0.55), radius: 14, y: 6)
            .rotationEffect(.degrees(rotation))
            .opacity(0.84 * globalAlpha)
            .position(x: baseX + drift, y: baseY + floatY)
    }
}
