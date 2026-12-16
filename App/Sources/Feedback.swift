import AVFoundation
import UIKit

/// The game's sounds and haptics. The sounds are the web game's synthesized tones (sound.js),
/// rendered once into buffers. They follow the silent switch (ambient audio session).
@MainActor
final class Feedback {
    enum Event {
        case tap, note, place, wrong, unit, win, lose, hint, select
    }

    static let shared = Feedback()

    var soundOn = true
    var hapticsOn = true

    private let engine = AVAudioEngine()
    private let player = AVAudioPlayerNode()
    private let format = AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 1)!
    private var buffers: [Event: AVAudioPCMBuffer] = [:]
    private var started = false

    private init() {
        engine.attach(player)
        engine.connect(player, to: engine.mainMixerNode, format: format)
        buffers[.tap] = render([Tone(660, 0.05, .sine, 0.03)])
        buffers[.note] = render([Tone(880, 0.04, .triangle, 0.025)])
        buffers[.place] = render([Tone(523, 0.09, .sine, 0.05)])
        buffers[.wrong] = render([Tone(196, 0.16, .square, 0.025), Tone(185, 0.18, .square, 0.02, delay: 0.06)])
        buffers[.unit] = render([659, 784, 988].enumerated().map { Tone(Double($1), 0.12, .sine, 0.04, delay: Double($0) * 0.06) })
        buffers[.win] = render([523, 659, 784, 1047, 1319].enumerated().map { Tone(Double($1), 0.22, .triangle, 0.045, delay: Double($0) * 0.09) })
        buffers[.lose] = render([392, 330, 262].enumerated().map { Tone(Double($1), 0.25, .triangle, 0.04, delay: Double($0) * 0.12) })
        buffers[.hint] = render([880, 1175].enumerated().map { Tone(Double($1), 0.1, .sine, 0.035, delay: Double($0) * 0.07) })
    }

    func play(_ e: Event) {
        if hapticsOn { haptic(e) }
        guard soundOn, let buffer = buffers[e] else { return }
        do {
            if !started {
                try AVAudioSession.sharedInstance().setCategory(.ambient)
                try engine.start()
                started = true
            }
            player.scheduleBuffer(buffer, at: nil, options: .interrupts)
            if !player.isPlaying { player.play() }
        } catch {
            started = false
        }
    }

    private func haptic(_ e: Event) {
        switch e {
        case .select, .tap, .note: UISelectionFeedbackGenerator().selectionChanged()
        case .place: UIImpactFeedbackGenerator(style: .light).impactOccurred()
        case .unit, .hint: UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        case .wrong: UINotificationFeedbackGenerator().notificationOccurred(.error)
        case .win: UINotificationFeedbackGenerator().notificationOccurred(.success)
        case .lose: UINotificationFeedbackGenerator().notificationOccurred(.warning)
        }
    }

    // MARK: Synthesis (sound.js tone())

    private struct Tone {
        enum Wave { case sine, triangle, square }
        var freq: Double, dur: Double, wave: Wave, gain: Double, delay: Double

        init(_ freq: Double, _ dur: Double, _ wave: Wave, _ gain: Double, delay: Double = 0) {
            self.freq = freq; self.dur = dur; self.wave = wave; self.gain = gain; self.delay = delay
        }
    }

    private func render(_ tones: [Tone]) -> AVAudioPCMBuffer {
        let rate = format.sampleRate
        let length = tones.map { $0.delay + $0.dur + 0.03 }.max() ?? 0.1
        let frames = AVAudioFrameCount(length * rate)
        let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames)!
        buffer.frameLength = frames
        let out = buffer.floatChannelData![0]
        for k in 0..<Int(frames) { out[k] = 0 }
        for t in tones {
            let start = Int(t.delay * rate), count = Int((t.dur + 0.02) * rate)
            for k in 0..<count where start + k < Int(frames) {
                let time = Double(k) / rate
                // 8 ms attack, then an exponential fall to 0.0001 at `dur`
                let env = time < 0.008 ? t.gain * time / 0.008 : t.gain * pow(0.0001 / t.gain, (time - 0.008) / (t.dur - 0.008))
                let phase = (t.freq * time).truncatingRemainder(dividingBy: 1)
                let w: Double = switch t.wave {
                case .sine: sin(2 * .pi * phase)
                case .triangle: 4 * abs(phase - 0.5) - 1
                case .square: phase < 0.5 ? 1 : -1
                }
                out[start + k] += Float(w * env * 4) // Web Audio gains are quiet on a phone speaker
            }
        }
        return buffer
    }
}
