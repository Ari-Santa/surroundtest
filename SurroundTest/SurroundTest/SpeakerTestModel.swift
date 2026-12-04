import AVFoundation
import Observation
import OSLog

@Observable
final class SpeakerTestModel {
    private(set) var map = ChannelMap(labels: [], channelCount: 2)
    private(set) var routeName = ""
    private(set) var errorMessage: String?
    private(set) var playing: Speaker?
    private(set) var isSweeping = false
    private(set) var startedAt = Date.now

    /// How long the current sound lasts before a sweep moves on.
    private(set) var sweepStep: TimeInterval = Synth.duration
    /// The tones playing now when the sound is Crossover, so the screen can show the frequency.
    private(set) var steps: ToneSteps?

    private(set) var sound = TestSound.noise

    /// Whether the spoken speaker names have been recorded yet.
    enum VoiceState: Equatable {
        case preparing, ready, failed
    }

    private(set) var voiceState = VoiceState.preparing

    /// Clips for the current output's sample rate.
    private var clips: [TestSound: Clip] = [:]
    private var bassDrop: Clip?
    private var toneClips: [ToneSteps: Clip] = [:]
    private var voices: [Speaker: Clip] = [:]
    private var preparedRate: Double?
    private(set) var voiceTask: Task<Void, Never>?
    private let renderVoice: @Sendable (String, Double) async -> Clip?

    private let output = AudioOutput()
    private var sweep: Task<Void, Never>?
    private let simulatedChannels: Int?

    /// - Parameter simulatedChannels: pretend the route has this many channels, for previews
    ///   and the simulator. No sound is produced.
    /// - Parameter renderVoice: records a phrase at a sample rate, or returns nil if it cannot.
    init(simulatedChannels: Int? = nil,
         renderVoice: @escaping @Sendable (String, Double) async -> Clip? = VoiceRenderer.clip(saying:sampleRate:)) {
        #if DEBUG
        let defaults = UserDefaults.standard
        let argument = defaults.integer(forKey: "simulatedChannels")
        self.simulatedChannels = simulatedChannels ?? (argument > 0 ? argument : nil)
        // `-simulatedVoice preparing` or `failed` holds the voice in that state, to look at the screen.
        switch defaults.string(forKey: "simulatedVoice") {
        case "preparing":
            self.renderVoice = { _, _ in
                try? await Task.sleep(for: .seconds(3600))
                return nil
            }
        case "failed": self.renderVoice = { _, _ in nil }
        default: self.renderVoice = renderVoice
        }
        #else
        self.simulatedChannels = simulatedChannels
        self.renderVoice = renderVoice
        #endif
    }

    func refresh() {
        stop()
        if let simulatedChannels {
            map = ChannelMap(labels: [], channelCount: simulatedChannels)
            routeName = "Simulated output"
            prepareSounds(sampleRate: 48_000)
            return
        }
        do {
            (map, routeName) = try output.start()
            errorMessage = nil
            prepareSounds(sampleRate: output.sampleRate)
        } catch {
            output.stop()
            errorMessage = error.localizedDescription
        }
    }

    /// Voice can only be chosen once its clips exist, so it never stands for another sound.
    func canChoose(_ sound: TestSound) -> Bool {
        sound != .voice || voiceState == .ready
    }

    func choose(_ newSound: TestSound) {
        guard newSound != sound, canChoose(newSound) else { return }
        sound = newSound
        // Compare sounds on the same speaker straight away. A sweep picks it up at its next step.
        if !isSweeping, let playing { play(playing) }
    }

    func isAvailable(_ speaker: Speaker) -> Bool {
        errorMessage == nil && map.channels[speaker] != nil
    }

    func toggle(_ speaker: Speaker) {
        restartIfNeeded()
        let wasPlaying = playing == speaker && !isSweeping
        stop()
        if !wasPlaying { play(speaker) }
    }

    func toggleSweep() {
        if isSweeping {
            stop()
            return
        }
        restartIfNeeded()
        let speakers = Speaker.allCases.filter(isAvailable)
        guard !speakers.isEmpty else { return }
        isSweeping = true
        sweep = Task {
            while !Task.isCancelled {
                for speaker in speakers {
                    play(speaker)
                    do { try await Task.sleep(for: .seconds(sweepStep)) } catch { return }
                }
            }
        }
    }

    func stop() {
        sweep?.cancel()
        sweep = nil
        isSweeping = false
        playing = nil
        steps = nil
        output.silence()
    }

    /// Releases the audio hardware while the app is in the background.
    func suspend() {
        stop()
        output.stop()
    }

    /// tvOS stops the engine after interruptions and output format changes.
    private func restartIfNeeded() {
        if simulatedChannels == nil && !output.isRunning { refresh() }
    }

    private func play(_ speaker: Speaker) {
        guard let channel = map.channels[speaker], errorMessage == nil else { return }
        let signal = signal(for: speaker)
        if sound == .crossover, case .clip = signal {
            steps = toneSteps(for: speaker)
        } else {
            steps = nil
        }
        sweepStep = steps?.duration ?? Synth.duration
        playing = speaker
        startedAt = .now
        output.play(channel: channel, signal: signal)
    }

    /// Falling tones on a speaker, rising tones on the subwoofer.
    func toneSteps(for speaker: Speaker) -> ToneSteps {
        speaker == .subwoofer ? .rising : .falling
    }

    func signal(for speaker: Speaker) -> SignalGenerator.Signal {
        if sound == .crossover, let clip = toneClips[toneSteps(for: speaker)] {
            return .clip(clip)
        }
        if speaker == .subwoofer {
            if sound != .noise, let bassDrop { return .clip(bassDrop) }
            return .lowTone
        }
        let clip = sound == .voice ? voices[speaker] : clips[sound]
        return clip.map { .clip($0) } ?? .pinkNoise
    }

    /// Synthesizes the clips for a sample rate. The voice takes a moment and can fail, which
    /// `voiceState` reports.
    func prepareSounds(sampleRate: Double) {
        // Coming back to the same output keeps what is already recorded. A failure is tried again.
        if sampleRate == preparedRate, voiceState != .failed { return }
        preparedRate = sampleRate
        clips = [.chime: Synth.chime(sampleRate: sampleRate), .sonar: Synth.sonar(sampleRate: sampleRate)]
        bassDrop = Synth.bassDrop(sampleRate: sampleRate)
        toneClips = [.falling: ToneSteps.falling.clip(sampleRate: sampleRate),
                     .rising: ToneSteps.rising.clip(sampleRate: sampleRate)]
        voices = [:]
        voiceState = .preparing
        if sound == .voice { sound = .chime }
        voiceTask?.cancel()
        voiceTask = Task {
            var recorded: [Speaker: Clip] = [:]
            for speaker in Speaker.allCases where speaker != .subwoofer {
                let clip = await renderVoice(speaker.name, sampleRate)
                if Task.isCancelled { return }
                guard let clip else {
                    Logger().error("No voice clip for \(speaker.name, privacy: .public)")
                    voiceState = .failed
                    return
                }
                recorded[speaker] = clip
            }
            // All or nothing: a missing name would leave that speaker without the chosen sound.
            voices = recorded
            voiceState = .ready
        }
    }
}
