import AVFoundation
import Foundation

/// 程序合成音效：快门、点击、合焦、倒计时蜂鸣。无音频素材。
final class SoundEngine {
    static let shared = SoundEngine()

    private let engine = AVAudioEngine()
    private let player = AVAudioPlayerNode()
    private var started = false
    private var currentCategory: AVAudioSession.Category?

    private init() {
        engine.attach(player)
        let format = AVAudioFormat(standardFormatWithSampleRate: 44100, channels: 1)
        engine.connect(player, to: engine.mainMixerNode, format: format)
    }

    private func ensureStarted(respectSilent: Bool) {
        let category: AVAudioSession.Category = respectSilent ? .ambient : .playback
        if currentCategory != category {
            try? AVAudioSession.sharedInstance().setCategory(category, mode: .default,
                                                             options: [.mixWithOthers])
            currentCategory = category
        }
        try? AVAudioSession.sharedInstance().setActive(true)
        if !started {
            do {
                try engine.start()
                player.play()
                started = true
            } catch {
                started = false
            }
        }
    }

    private func play(samples: [Float], respectSilent: Bool) {
        ensureStarted(respectSilent: respectSilent)
        guard started,
              let format = AVAudioFormat(standardFormatWithSampleRate: 44100, channels: 1),
              let buffer = AVAudioPCMBuffer(pcmFormat: format,
                                            frameCapacity: AVAudioFrameCount(samples.count))
        else { return }
        buffer.frameLength = AVAudioFrameCount(samples.count)
        if let channel = buffer.floatChannelData?[0] {
            for i in 0..<samples.count { channel[i] = samples[i] }
        }
        player.scheduleBuffer(buffer, completionHandler: nil)
        if !player.isPlaying { player.play() }
    }

    /// 机械快门：两下噪声咔哒
    func shutter(respectSilent: Bool) {
        let sr = 44100.0
        var samples = [Float](repeating: 0, count: Int(sr * 0.22))
        var seed: UInt64 = 12345
        func noise() -> Float {
            seed = seed &* 6364136223846793005 &+ 1442695040888963407
            return Float(Int64(bitPattern: seed >> 40) % 1000) / 1000.0
        }
        func burst(at start: Double, duration: Double, amp: Float) {
            let s = Int(start * sr)
            let n = Int(duration * sr)
            for i in 0..<n where s + i < samples.count {
                let env = Float(exp(-Double(i) / (sr * 0.006)))
                samples[s + i] += noise() * amp * env
            }
        }
        burst(at: 0, duration: 0.05, amp: 0.9)
        burst(at: 0.09, duration: 0.06, amp: 0.7)
        // 低频机身闷响
        for i in 0..<samples.count {
            let t = Double(i) / sr
            samples[i] += Float(sin(2 * Double.pi * 140 * t) * exp(-t * 30) * 0.25)
        }
        play(samples: samples, respectSilent: respectSilent)
    }

    func click(respectSilent: Bool) {
        tone(frequency: 2100, duration: 0.045, amp: 0.35, respectSilent: respectSilent)
    }

    func focusBeep(respectSilent: Bool) {
        tone(frequency: 1560, duration: 0.09, amp: 0.3, respectSilent: respectSilent)
    }

    func countdownBeep(final: Bool, respectSilent: Bool) {
        tone(frequency: final ? 1760 : 1175,
             duration: final ? 0.28 : 0.12,
             amp: 0.4, respectSilent: respectSilent)
    }

    func chime(respectSilent: Bool) {
        // Yume 字标钟声：基频 + 泛音
        let sr = 44100.0
        let count = Int(sr * 0.95)
        var samples = [Float](repeating: 0, count: count)
        let partials: [(Double, Double)] = [(880, 0.5), (1320, 0.28), (1760, 0.18), (2640, 0.08)]
        for i in 0..<count {
            let t = Double(i) / sr
            var value = 0.0
            for (freq, amp) in partials {
                value += sin(2 * Double.pi * freq * t) * amp * exp(-t * 3.2)
            }
            samples[i] = Float(value * 0.7)
        }
        play(samples: samples, respectSilent: respectSilent)
    }

    private func tone(frequency: Double, duration: Double, amp: Float, respectSilent: Bool) {
        let sr = 44100.0
        let count = Int(sr * duration)
        var samples = [Float](repeating: 0, count: count)
        for i in 0..<count {
            let t = Double(i) / sr
            let env = min(1.0, t / 0.004) * exp(-t * 18)
            samples[i] = Float(sin(2 * Double.pi * frequency * t) * Double(amp) * env)
        }
        play(samples: samples, respectSilent: respectSilent)
    }
}
