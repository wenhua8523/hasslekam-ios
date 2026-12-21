import SwiftUI

/// 雪层：落雪粒子 + 底部积雪 + 手指擦雪。Timer 驱动，Canvas 绘制。
final class SnowModel: ObservableObject {
    struct Flake {
        var x: Double
        var y: Double
        var radius: Double
        var speed: Double
        var swayPhase: Double
        var swayAmp: Double
        var isStar: Bool
        var vx: Double = 0
        var vy: Double = 0
        var burst: Bool = false
    }

    @Published var flakes: [Flake] = []
    @Published var ground: [Double] = Array(repeating: 0, count: 48)
    var size: CGSize = .zero
    var intensity: Double = 1.0        // 0~1，消散时衰减
    private var timer: Timer?
    private var spawnAccumulator: Double = 0
    private var lastTick = Date()

    func start() {
        guard timer == nil else { return }
        lastTick = Date()
        timer = Timer.scheduledTimer(withTimeInterval: 1.0 / 30.0, repeats: true) { [weak self] _ in
            self?.tick()
        }
    }

    func stop() {
        timer?.invalidate()
        timer = nil
    }

    /// 挂球砸地时从底部喷涌
    func burst() {
        guard size.width > 0 else { return }
        for _ in 0..<140 {
            let angle = Double.random(in: -Double.pi * 0.82 ... -Double.pi * 0.18)
            let speed = Double.random(in: 260...520)
            flakes.append(Flake(
                x: size.width / 2 + Double.random(in: -30...30),
                y: size.height - 6,
                radius: Double.random(in: 1.4...4.2),
                speed: 0,
                swayPhase: Double.random(in: 0...(2 * Double.pi)),
                swayAmp: Double.random(in: 6...16),
                isStar: Double.random(in: 0...1) < 0.22,
                vx: cos(angle) * speed * 0.55,
                vy: sin(angle) * speed,
                burst: true))
        }
        // 地面雪堆被顶起
        let center = ground.count / 2
        for i in 0..<ground.count {
            let dist = abs(Double(i - center)) / Double(ground.count)
            ground[i] = max(ground[i], (1 - dist * 2.2) * 26)
        }
    }

    /// 手指擦雪：压低积雪并溅起雪粒
    func wipe(at point: CGPoint, velocity: CGSize) {
        guard size.width > 0 else { return }
        let colWidth = size.width / Double(ground.count)
        let radius: Double = 30
        for i in 0..<ground.count {
            let colX = (Double(i) + 0.5) * colWidth
            let dist = abs(colX - point.x)
            if dist < radius {
                let weight = 1 - dist / radius
                let surfaceY = size.height - ground[i]
                if point.y > surfaceY - 42 {
                    ground[i] = max(0, ground[i] - weight * 3.2)
                }
            }
        }
        if flakes.count < 420 {
            for _ in 0..<3 {
                flakes.append(Flake(
                    x: Double(point.x) + Double.random(in: -14...14),
                    y: Double(point.y) + Double.random(in: -8...8),
                    radius: Double.random(in: 1.0...2.8),
                    speed: 0,
                    swayPhase: Double.random(in: 0...(2 * Double.pi)),
                    swayAmp: 8,
                    isStar: false,
                    vx: Double(velocity.width) * 0.25 + Double.random(in: -40...40),
                    vy: Double(velocity.height) * 0.25 + Double.random(in: -70.0 ... -10.0),
                    burst: true))
            }
        }
    }

    private func tick() {
        let now = Date()
        let dt = min(now.timeIntervalSince(lastTick), 0.05)
        lastTick = now
        guard size.width > 0, size.height > 0 else { return }

        // 生成落雪
        spawnAccumulator += dt * 52 * intensity
        while spawnAccumulator >= 1 {
            spawnAccumulator -= 1
            if flakes.count < 460 {
                flakes.append(Flake(
                    x: Double.random(in: 0...size.width),
                    y: -8,
                    radius: Double.random(in: 1.1...3.4),
                    speed: Double.random(in: 44...92),
                    swayPhase: Double.random(in: 0...(2 * Double.pi)),
                    swayAmp: Double.random(in: 8...22),
                    isStar: Double.random(in: 0...1) < 0.18))
            }
        }

        let time = now.timeIntervalSince1970
        var next: [Flake] = []
        next.reserveCapacity(flakes.count)
        for var flake in flakes {
            if flake.burst {
                flake.vy += 620 * dt
                flake.x += flake.vx * dt
                flake.y += flake.vy * dt
                flake.vx *= (1 - 1.6 * dt)
                if flake.y >= size.height - groundHeight(atX: flake.x) {
                    addGround(atX: flake.x, amount: flake.isStar ? 1.4 : 0.7)
                    continue
                }
            } else {
                flake.y += flake.speed * dt
                flake.x += sin(time * 1.4 + flake.swayPhase) * flake.swayAmp * dt
                if flake.y >= size.height - groundHeight(atX: flake.x) - 2 {
                    addGround(atX: flake.x, amount: flake.isStar ? 0.9 : 0.45)
                    continue
                }
            }
            if flake.x < -20 || flake.x > size.width + 20 || flake.y > size.height + 20 {
                continue
            }
            next.append(flake)
        }
        flakes = next

        // 积雪找平（滑塌）
        var smoothed = ground
        for i in 0..<ground.count {
            let left = i > 0 ? ground[i - 1] : ground[i]
            let right = i < ground.count - 1 ? ground[i + 1] : ground[i]
            smoothed[i] = ground[i] * 0.86 + (left + right) * 0.07
            smoothed[i] = min(smoothed[i], min(size.height * 0.3, 96))
        }
        ground = smoothed
    }

    private func groundHeight(atX x: Double) -> Double {
        guard size.width > 0 else { return 0 }
        let idx = Int(x / size.width * Double(ground.count))
        let clamped = min(max(idx, 0), ground.count - 1)
        return ground[clamped]
    }

    private func addGround(atX x: Double, amount: Double) {
        guard size.width > 0, intensity > 0.05 else { return }
        let idx = Int(x / size.width * Double(ground.count))
        let clamped = min(max(idx, 0), ground.count - 1)
        ground[clamped] += amount * intensity
    }
}

struct SnowView: View {
    @ObservedObject var model: SnowModel
    var groundOpacity: Double = 1.0
    var flakeOpacity: Double = 1.0

    var body: some View {
        GeometryReader { geo in
            Canvas { context, size in
                // 积雪
                if groundOpacity > 0.01 {
                    var path = Path()
                    let colWidth = size.width / Double(model.ground.count)
                    path.move(to: CGPoint(x: 0, y: size.height))
                    for i in 0..<model.ground.count {
                        let x = Double(i) * colWidth
                        path.addLine(to: CGPoint(x: x, y: size.height - model.ground[i]))
                    }
                    path.addLine(to: CGPoint(x: size.width, y: size.height))
                    path.closeSubpath()
                    context.fill(path, with: .linearGradient(
                        Gradient(colors: [Color.white.opacity(0.96 * groundOpacity),
                                          hexColor(0xD7E4F2).opacity(0.92 * groundOpacity)]),
                        startPoint: CGPoint(x: 0, y: size.height - 90),
                        endPoint: CGPoint(x: 0, y: size.height)))
                }
                // 雪粒
                for flake in model.flakes {
                    let rect = CGRect(x: flake.x - flake.radius,
                                      y: flake.y - flake.radius,
                                      width: flake.radius * 2,
                                      height: flake.radius * 2)
                    if flake.isStar {
                        drawSnowflake(context: context, center: CGPoint(x: flake.x, y: flake.y),
                                      radius: flake.radius * 2.4, opacity: flakeOpacity)
                    } else {
                        context.fill(Path(ellipseIn: rect),
                                     with: .color(Color.white.opacity(0.92 * flakeOpacity)))
                    }
                }
            }
            .onAppear {
                model.size = geo.size
                model.start()
            }
            .onChange(of: geo.size) { _, newSize in
                model.size = newSize
            }
        }
        .allowsHitTesting(false)
    }

    private func drawSnowflake(context: GraphicsContext, center: CGPoint,
                               radius: Double, opacity: Double) {
        var path = Path()
        for i in 0..<6 {
            let angle = Double(i) * Double.pi / 3
            let end = CGPoint(x: center.x + cos(angle) * radius,
                              y: center.y + sin(angle) * radius)
            path.move(to: center)
            path.addLine(to: end)
            // 分叉
            let mid = CGPoint(x: center.x + cos(angle) * radius * 0.62,
                              y: center.y + sin(angle) * radius * 0.62)
            for sign in [-0.7, 0.7] {
                let branchAngle = angle + sign
                path.move(to: mid)
                path.addLine(to: CGPoint(x: mid.x + cos(branchAngle) * radius * 0.34,
                                         y: mid.y + sin(branchAngle) * radius * 0.34))
            }
        }
        context.stroke(path, with: .color(Color.white.opacity(0.95 * opacity)),
                       style: StrokeStyle(lineWidth: 1.1, lineCap: .round))
    }
}
