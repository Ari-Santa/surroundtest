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

    let sweepStep: TimeInterval = Synth.duration

    var sound = TestSound.noise {
        didSet {
            // Compare sounds on the same speaker straight away. A sweep picks it up at its next step.
            if sound != oldValue, !isSweeping, let playing { play(playing) }
        }
    }

    /// Clips for the current output's sample rate.
    private var clips: [TestSound: Clip] = [:]
    private var bassDrop: Clip?
    private var voices: [Speaker: Clip] = [:]
    private var voiceTask: Task<Void, Never>?

    private let output = AudioOutput()
    private var sweep: Task<Void, Never>?
    private let simulatedChannels: Int?

    /// - Parameter simulatedChannels: pretend the route has this many channels, for previews
    ///   and the simulator. No sound is produced.
    init(simulatedChannels: Int? = nil) {
        #if DEBUG
        let argument = UserDefaults.standard.integer(forKey: "simulatedChannels")
        self.simulatedChannels = simulatedChannels ?? (argument > 0 ? argument : nil)
        #else
        self.simulatedChannels = simulatedChannels
        #endif
    }

    func refresh() {
        stop()
        if let simulatedChannels {
            map = ChannelMap(labels: [], channelCount: simulatedChannels)
            routeName = "Simulated output"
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
        playing = speaker
        startedAt = .now
        output.play(channel: channel, signal: signal(for: speaker))
    }

    private func signal(for speaker: Speaker) -> SignalGenerator.Signal {
        if speaker == .subwoofer {
            if sound != .noise, let bassDrop { return .clip(bassDrop) }
            return .lowTone
        }
        // The chime stands in until the voice has been recorded.
        let clip = sound == .voice ? voices[speaker] ?? clips[.chime] : clips[sound]
        return clip.map { .clip($0) } ?? .pinkNoise
    }

    private func prepareSounds(sampleRate: Double) {
        clips = [.chime: Synth.chime(sampleRate: sampleRate), .sonar: Synth.sonar(sampleRate: sampleRate)]
        bassDrop = Synth.bassDrop(sampleRate: sampleRate)
        voices = [:]
        voiceTask?.cancel()
        voiceTask = Task {
            for speaker in Speaker.allCases where speaker != .subwoofer {
                let clip = await VoiceRenderer.clip(saying: speaker.name, sampleRate: sampleRate)
                if Task.isCancelled { return }
                voices[speaker] = clip
                if clip == nil { Logger().error("No voice clip for \(speaker.name, privacy: .public)") }
            }
        }
    }
}
