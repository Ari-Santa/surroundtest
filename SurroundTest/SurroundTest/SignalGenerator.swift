import AVFoundation
import Synchronization

/// Writes a test signal into exactly one output channel and silence into all others.
///
/// `select` is called from the main actor; `render` runs on the real-time audio thread.
/// The only state they share is `request`, which the audio thread never waits for.
nonisolated final class SignalGenerator: @unchecked Sendable {
    enum Signal: Sendable {
        case pinkNoise
        case tone(Double)
        case clip(Clip)

        /// A steady 60 Hz tone for the subwoofer.
        static let lowTone = Signal.tone(60)
    }

    private struct Request {
        var channel: Int
        var signal: Signal
        var serial: Int
    }

    private struct State {
        var request: Request?
        var serial = 0
        /// Keeps every clip alive, so the audio thread never frees one.
        var clips: [ObjectIdentifier: Clip] = [:]
    }

    private let state = Mutex(State())

    // Owned by the audio thread.
    private var wanted: Request?
    private var current: Request?
    private var position = 0
    private var gain: Float = 0
    private var phase = 0.0
    private var seed: UInt32 = 0x1234_5678
    private var b0: Float = 0, b1: Float = 0, b2: Float = 0

    private let sampleRate: Double
    private let fadeStep: Float

    init(sampleRate: Double) {
        self.sampleRate = sampleRate
        fadeStep = Float(1 / (sampleRate * 0.02)) // 20 ms fade, so switching does not click
    }

    func select(channel: Int, signal: Signal) {
        state.withLock {
            if case .clip(let clip) = signal { $0.clips[ObjectIdentifier(clip)] = clip }
            $0.serial += 1
            $0.request = Request(channel: channel, signal: signal, serial: $0.serial)
        }
    }

    func silence() {
        state.withLock { $0.request = nil }
    }

    func render(frames: Int, into buffers: UnsafeMutableAudioBufferListPointer) {
        for buffer in buffers {
            if let data = buffer.mData { memset(data, 0, Int(buffer.mDataByteSize)) }
        }

        // If the main actor holds the lock right now, carry on and pick the change up next time.
        if let latest = state.withLockIfAvailable({ $0.request }) { wanted = latest }

        for frame in 0..<frames {
            if current?.serial != wanted?.serial {
                // Fade out before moving to another channel or signal.
                gain = max(0, gain - fadeStep)
                if gain == 0 {
                    current = wanted
                    position = 0
                }
            } else if current != nil {
                gain = min(1, gain + fadeStep)
            }

            guard let current, current.channel < buffers.count,
                  let data = buffers[current.channel].mData?.assumingMemoryBound(to: Float.self) else { continue }
            data[frame] = nextSample(current.signal) * gain
        }
    }

    private func nextSample(_ signal: Signal) -> Float {
        switch signal {
        case .clip(let clip):
            guard !clip.samples.isEmpty else { return 0 }
            let sample = clip.samples[position % clip.samples.count]
            position += 1
            return sample
        case .tone(let frequency):
            phase += frequency / sampleRate
            if phase >= 1 { phase -= 1 }
            return Float(sin(phase * 2 * .pi)) * 0.35
        case .pinkNoise:
            seed ^= seed << 13
            seed ^= seed >> 17
            seed ^= seed << 5
            let white = Float(seed) / Float(UInt32.max) * 2 - 1
            // Paul Kellet's economy pink noise filter.
            b0 = 0.99765 * b0 + white * 0.0990460
            b1 = 0.96300 * b1 + white * 0.2965164
            b2 = 0.57000 * b2 + white * 1.0526913
            return max(-1, min(1, (b0 + b1 + b2 + white * 0.1848) * 0.08))
        }
    }
}
