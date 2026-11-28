import AVFoundation

/// Owns the audio session and engine, and describes the current output route.
final class AudioOutput {
    private let engine = AVAudioEngine()
    private var source: AVAudioSourceNode?
    private var generator: SignalGenerator?

    /// Configures the session for as many channels as the route offers and starts the engine.
    func start() throws -> (map: ChannelMap, routeName: String) {
        stop()

        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.playback)
        try session.setSupportsMultichannelContent(true)
        try session.setActive(true)
        try session.setPreferredOutputNumberOfChannels(session.maximumOutputNumberOfChannels)

        let hardware = engine.outputNode.outputFormat(forBus: 0)
        let count = Int(hardware.channelCount)
        guard count > 0, hardware.sampleRate > 0 else { throw OutputError.noOutput }

        // Render in the hardware's own channel order so nothing gets remapped or downmixed.
        let layout = hardware.channelLayout
            ?? AVAudioChannelLayout(layoutTag: kAudioChannelLayoutTag_DiscreteInOrder | UInt32(count))
        guard let layout else { throw OutputError.noOutput }
        let format = AVAudioFormat(standardFormatWithSampleRate: hardware.sampleRate, channelLayout: layout)

        let generator = SignalGenerator(sampleRate: hardware.sampleRate)
        let source = Self.makeSource(format: format, generator: generator)
        engine.attach(source)
        engine.connect(source, to: engine.outputNode, format: format)
        self.source = source
        self.generator = generator
        sampleRate = hardware.sampleRate
        try engine.start()

        let port = session.currentRoute.outputs.first
        let labels = port?.channels?.map(\.channelLabel) ?? []
        return (ChannelMap(labels: labels, channelCount: count), port?.portName ?? "Unknown output")
    }

    private(set) var sampleRate = 48_000.0

    var isRunning: Bool { engine.isRunning }

    func play(channel: Int, signal: SignalGenerator.Signal) {
        generator?.select(channel: channel, signal: signal)
    }

    func silence() {
        generator?.silence()
    }

    func stop() {
        engine.stop()
        if let source { engine.detach(source) }
        source = nil
        generator = nil
    }

    // Must be nonisolated: the render block runs on the audio thread, not the main actor.
    private nonisolated static func makeSource(format: AVAudioFormat, generator: SignalGenerator) -> AVAudioSourceNode {
        AVAudioSourceNode(format: format) { _, _, frameCount, audioBufferList in
            generator.render(frames: Int(frameCount), into: UnsafeMutableAudioBufferListPointer(audioBufferList))
            return noErr
        }
    }

    enum OutputError: LocalizedError {
        case noOutput
        var errorDescription: String? { "No audio output is available." }
    }
}
