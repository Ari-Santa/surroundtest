import Foundation

/// The test sounds a listener can choose between.
nonisolated enum TestSound: String, CaseIterable {
    case noise = "Noise", chime = "Chime", sonar = "Sonar", voice = "Voice", crossover = "Crossover"

    var symbol: String {
        switch self {
        case .noise: "waveform"
        case .chime: "bell.fill"
        case .sonar: "dot.radiowaves.left.and.right"
        case .voice: "person.wave.2.fill"
        case .crossover: "chart.line.downtrend.xyaxis"
        }
    }
}

/// An immutable mono recording that the generator loops.
nonisolated final class Clip: Sendable {
    let samples: [Float]

    init(_ samples: [Float]) {
        self.samples = samples
    }
}

/// Synthesizes the clips. Each is as long as one sweep step.
nonisolated enum Synth {
    static let duration = 2.0

    /// A rising four note bell arpeggio.
    static func chime(sampleRate: Double) -> Clip {
        let notes = [523.25, 659.25, 783.99, 1046.50] // C major
        return render(sampleRate: sampleRate) { t in
            notes.enumerated().reduce(0) { sum, note in
                let age = t - Double(note.offset) * 0.14
                guard age > 0 else { return sum }
                let phase = 2 * .pi * note.element * age
                // An inharmonic overtone that dies quickly gives the bell its strike.
                let tone = sin(phase) + 0.35 * sin(phase * 2.76) * exp(-age * 9)
                return sum + 0.16 * tone * min(1, age / 0.004) * exp(-age * 3.2)
            }
        }
    }

    /// A submarine ping with two fading echoes.
    static func sonar(sampleRate: Double) -> Clip {
        render(sampleRate: sampleRate) { t in
            [(0.0, 0.5), (0.45, 0.18), (0.9, 0.07)].reduce(0) { sum, echo in
                let age = t - echo.0
                guard age > 0 else { return sum }
                return sum + echo.1 * sin(2 * .pi * 1250 * age) * min(1, age / 0.005) * exp(-age * 7)
            }
        }
    }

    /// A falling sweep from 90 to 35 Hz for the subwoofer.
    static func bassDrop(sampleRate: Double) -> Clip {
        let length = 1.5, from = 90.0, to = 35.0
        return render(sampleRate: sampleRate) { t in
            guard t < length else { return 0 }
            let phase = 2 * .pi * (from * t + (to - from) * t * t / (2 * length))
            return 0.5 * sin(phase) * min(1, t / 0.02) * min(1, (length - t) / 0.3)
        }
    }

    private static func render(sampleRate: Double, _ wave: (Double) -> Double) -> Clip {
        Clip((0..<Int(sampleRate * duration)).map { Float(wave(Double($0) / sampleRate)) })
    }
}

/// A series of steady tones, one per step, for hearing where the receiver hands bass to the
/// subwoofer. Each step is a sine at one frequency with a short gap before the next, so the
/// listener can tell the steps apart and read the frequency on screen.
nonisolated struct ToneSteps: Hashable {
    let frequencies: [Double]

    static let step = 2.0
    static let gap = 0.25
    static let level = 0.3

    /// For the main speakers: with bass management, the tone should move from the speaker to the
    /// subwoofer once it falls below the crossover.
    static let falling = ToneSteps(frequencies: [200, 150, 120, 100, 80, 60, 40])
    /// For the subwoofer: the tone should fade out once it rises above the low-pass filter.
    static let rising = ToneSteps(frequencies: falling.frequencies.reversed())

    var duration: TimeInterval { Double(frequencies.count) * Self.step }

    /// The index of the step playing `elapsed` seconds after the start. The clip loops.
    func index(after elapsed: TimeInterval) -> Int {
        let step = Int((max(0, elapsed) / Self.step).rounded(.down))
        return step % frequencies.count
    }

    func clip(sampleRate: Double) -> Clip {
        let perStep = Int(sampleRate * Self.step)
        var samples = [Float](repeating: 0, count: perStep * frequencies.count)
        let length = Self.step - Self.gap, ramp = 0.03
        for (index, frequency) in frequencies.enumerated() {
            for frame in 0..<Int(sampleRate * length) {
                let t = Double(frame) / sampleRate
                // Starts every step at zero phase and ramps in and out, so steps never click.
                let envelope = min(1, t / ramp, (length - t) / ramp)
                samples[index * perStep + frame] = Float(Self.level * envelope * sin(2 * .pi * frequency * t))
            }
        }
        return Clip(samples)
    }
}
