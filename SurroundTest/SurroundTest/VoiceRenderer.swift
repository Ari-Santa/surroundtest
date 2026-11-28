import AVFoundation

/// Records spoken phrases into clips, so speech can be sent to a single channel like any other sound.
nonisolated enum VoiceRenderer {
    static func clip(saying text: String, sampleRate: Double) async -> Clip? {
        let synthesizer = AVSpeechSynthesizer()
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = AVSpeechSynthesisVoice(language: "en-US")

        let recording = Recording(sampleRate: sampleRate)
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            recording.onFinish = { continuation.resume() }
            synthesizer.write(utterance) { recording.append($0) }
            // Never wait forever if the system voice does not deliver an end marker.
            DispatchQueue.global().asyncAfter(deadline: .now() + 5) { recording.finish() }
        }
        withExtendedLifetime(synthesizer) {}
        return recording.clip()
    }

    private final class Recording: @unchecked Sendable {
        var onFinish: (() -> Void)?

        private let lock = NSLock()
        private let format: AVAudioFormat
        private var converter: AVAudioConverter?
        private var samples: [Float] = []
        private var isFinished = false

        init(sampleRate: Double) {
            format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1)!
        }

        func append(_ buffer: AVAudioBuffer) {
            guard let input = buffer as? AVAudioPCMBuffer, input.frameLength > 0 else {
                finish()
                return
            }
            lock.lock()
            defer { lock.unlock() }
            guard !isFinished else { return }
            if converter == nil { converter = AVAudioConverter(from: input.format, to: format) }
            let ratio = format.sampleRate / input.format.sampleRate
            let capacity = AVAudioFrameCount(Double(input.frameLength) * ratio) + 64
            guard let converter,
                  let output = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: capacity) else { return }
            var pending: AVAudioPCMBuffer? = input
            converter.convert(to: output, error: nil) { _, status in
                defer { pending = nil }
                status.pointee = pending == nil ? .noDataNow : .haveData
                return pending
            }
            if let data = output.floatChannelData {
                samples += UnsafeBufferPointer(start: data[0], count: Int(output.frameLength))
            }
        }

        func finish() {
            lock.lock()
            let wasFinished = isFinished
            isFinished = true
            lock.unlock()
            if !wasFinished { onFinish?() }
        }

        /// The recording, level matched and padded to a full sweep step.
        func clip() -> Clip? {
            lock.lock()
            defer { lock.unlock() }
            guard let peak = samples.map(abs).max(), peak > 0.001 else { return nil }
            var result = samples.map { $0 * (0.7 / peak) }
            let length = Int(format.sampleRate * Synth.duration)
            if result.count < length { result += repeatElement(0, count: length - result.count) }
            return Clip(result)
        }
    }
}
