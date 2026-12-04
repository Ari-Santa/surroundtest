import AVFoundation
import Testing
@testable import SurroundTest

struct ChannelMapTests {
    @Test func followsRouteLabelsRatherThanPosition() {
        let map = ChannelMap(labels: [
            kAudioChannelLabel_Left, kAudioChannelLabel_Center, kAudioChannelLabel_Right,
            kAudioChannelLabel_LeftSurround, kAudioChannelLabel_RightSurround, kAudioChannelLabel_LFEScreen,
        ], channelCount: 6)
        #expect(map.channels[.center] == 1)
        #expect(map.channels[.subwoofer] == 5)
        #expect(map.layoutName == "5.1")
        #expect(!map.isAssumed)
    }

    @Test func directSurroundsAreTheSidesInSevenPointOne() {
        let map = ChannelMap(labels: [
            kAudioChannelLabel_Left, kAudioChannelLabel_Right, kAudioChannelLabel_Center,
            kAudioChannelLabel_LFEScreen, kAudioChannelLabel_LeftSurround, kAudioChannelLabel_RightSurround,
            kAudioChannelLabel_LeftSurroundDirect, kAudioChannelLabel_RightSurroundDirect,
        ], channelCount: 8)
        #expect(map.channels[.rearLeft] == 4)
        #expect(map.channels[.surroundLeft] == 6)
        #expect(map.layoutName == "7.1")
    }

    @Test func heightChannelsDoNotDiscardTheLabels() {
        let map = ChannelMap(labels: [
            kAudioChannelLabel_Left, kAudioChannelLabel_Right, kAudioChannelLabel_LFEScreen,
            kAudioChannelLabel_Center, kAudioChannelLabel_LeftSurround, kAudioChannelLabel_RightSurround,
            kAudioChannelLabel_RearSurroundLeft, kAudioChannelLabel_RearSurroundRight,
            kAudioChannelLabel_VerticalHeightLeft, kAudioChannelLabel_VerticalHeightRight,
            kAudioChannelLabel_LeftTopRear, kAudioChannelLabel_RightTopRear,
        ], channelCount: 12)
        #expect(map.channels[.center] == 3)
        #expect(map.channels[.subwoofer] == 2)
        #expect(map.layoutName == "7.1")
        #expect(!map.isAssumed)
    }

    @Test(arguments: [(2, "Stereo"), (6, "5.1"), (8, "7.1")])
    func unlabelledRoutesUseTheUsualOrder(count: Int, name: String) {
        let map = ChannelMap(labels: [], channelCount: count)
        #expect(map.layoutName == name)
        #expect(Set(map.channels.values) == Set(0..<count))
        #expect(map.isAssumed == (count > 2))
    }
}

struct SignalGeneratorTests {
    /// Renders one buffer and returns the peak level of each channel.
    static func peaks(_ generator: SignalGenerator, channels: Int = 8) -> [Float] {
        let tag = kAudioChannelLayoutTag_DiscreteInOrder | UInt32(channels)
        let format = AVAudioFormat(standardFormatWithSampleRate: 48_000,
                                   channelLayout: AVAudioChannelLayout(layoutTag: tag)!)
        let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 4_800)!
        buffer.frameLength = 4_800
        generator.render(frames: 4_800, into: UnsafeMutableAudioBufferListPointer(buffer.mutableAudioBufferList))
        return (0..<channels).map { channel in
            UnsafeBufferPointer(start: buffer.floatChannelData![channel], count: 4_800).map(abs).max()!
        }
    }

    @Test(arguments: [SignalGenerator.Signal.pinkNoise, .lowTone, .tone(150)])
    func onlyTheSelectedChannelMakesSound(signal: SignalGenerator.Signal) {
        let generator = SignalGenerator(sampleRate: 48_000)
        for channel in 0..<8 {
            generator.select(channel: channel, signal: signal)
            _ = Self.peaks(generator) // lets the previous channel fade out
            let result = Self.peaks(generator)
            #expect(result[channel] > 0.05 && result[channel] <= 1)
            #expect(result.enumerated().allSatisfy { $0.offset == channel || $0.element == 0 })
        }
    }

    @Test func silenceStopsAllChannels() {
        let generator = SignalGenerator(sampleRate: 48_000)
        generator.select(channel: 2, signal: .pinkNoise)
        _ = Self.peaks(generator)
        generator.silence()
        _ = Self.peaks(generator)
        #expect(Self.peaks(generator).allSatisfy { $0 == 0 })
    }

    @Test func clipPlaysFromTheStartOnOneChannel() {
        let generator = SignalGenerator(sampleRate: 48_000)
        generator.select(channel: 3, signal: .clip(Synth.chime(sampleRate: 48_000)))
        let result = Self.peaks(generator)
        #expect(result[3] > 0.05)
        #expect(result.enumerated().allSatisfy { $0.offset == 3 || $0.element == 0 })
    }
}

struct SynthTests {
    @Test func clipsLastOneSweepStepAndNeverClip() {
        let rate = 48_000.0
        for clip in [Synth.chime(sampleRate: rate), Synth.sonar(sampleRate: rate), Synth.bassDrop(sampleRate: rate)] {
            #expect(clip.samples.count == Int(rate * Synth.duration))
            let peak = clip.samples.map(abs).max()!
            #expect(peak > 0.2 && peak <= 1)
            #expect(abs(clip.samples.last!) < 0.01) // loops without a click
        }
    }
}

struct ToneStepsTests {
    private let rate = 48_000.0

    /// Estimates the frequency of a stretch of samples by counting upward zero crossings.
    private func frequency(of samples: ArraySlice<Float>) -> Double {
        var crossings = 0
        for i in samples.indices.dropFirst() where samples[i - 1] < 0 && samples[i] >= 0 {
            crossings += 1
        }
        return Double(crossings) / (Double(samples.count) / rate)
    }

    @Test(arguments: [ToneSteps.falling, .rising])
    func eachStepPlaysTheFrequencyItShows(steps: ToneSteps) {
        let samples = steps.clip(sampleRate: rate).samples
        let perStep = Int(rate * ToneSteps.step)
        #expect(samples.count == Int(rate * steps.duration))
        for (index, expected) in steps.frequencies.enumerated() {
            // One second from the middle of the step, clear of the ramps and the gap.
            let start = index * perStep + Int(rate * 0.4)
            let measured = frequency(of: samples[start..<start + Int(rate)])
            #expect(abs(measured - expected) <= 1, "step \(index): \(measured) Hz, expected \(expected) Hz")
            // The screen shows the same frequency for the middle of the step.
            #expect(steps.index(after: Double(index) * ToneSteps.step + 1) == index)
        }
    }

    @Test(arguments: [ToneSteps.falling, .rising])
    func stepsAreSeparatedAndNeverClip(steps: ToneSteps) {
        let samples = steps.clip(sampleRate: rate).samples
        let perStep = Int(rate * ToneSteps.step)
        #expect(samples.map(abs).max()! <= Float(ToneSteps.level) + 0.001)
        for index in steps.frequencies.indices {
            // Silent at the end of every step, so steps are distinct and the loop does not click.
            let end = (index + 1) * perStep
            #expect(samples[end - Int(rate * ToneSteps.gap / 2)..<end].allSatisfy { $0 == 0 })
        }
    }

    @Test func speakersFallThroughTheCrossoverAndTheSubwooferRises() {
        #expect(ToneSteps.falling.frequencies.first! > 150 && ToneSteps.falling.frequencies.last! <= 40)
        #expect(ToneSteps.falling.frequencies.contains(80)) // the THX recommended crossover
        #expect(ToneSteps.rising.frequencies == ToneSteps.falling.frequencies.reversed())
    }

    @Test func theDisplayedStepLoopsWithTheClip() {
        let steps = ToneSteps.falling
        #expect(steps.index(after: 0) == 0)
        #expect(steps.index(after: ToneSteps.step * 4.5) == 4)
        #expect(steps.index(after: steps.duration + 0.1) == 0)
        #expect(steps.index(after: -1) == 0)
    }
}

@MainActor
struct CrossoverModelTests {
    @Test func speakersGetFallingTonesAndTheSubwooferRisingOnes() {
        let model = SpeakerTestModel(simulatedChannels: 8, renderVoice: { _, _ in nil })
        model.refresh()
        model.choose(.crossover)

        model.toggle(.frontLeft)
        #expect(model.steps == .falling)
        #expect(model.sweepStep == ToneSteps.falling.duration)

        model.toggle(.subwoofer)
        #expect(model.steps == .rising)
        if case .clip(let clip) = model.signal(for: .subwoofer) {
            #expect(clip.samples.count == Int(48_000 * ToneSteps.rising.duration))
        } else {
            Issue.record("The subwoofer should play the rising tones")
        }

        model.choose(.noise)
        #expect(model.steps == nil)
        #expect(model.sweepStep == Synth.duration)
        model.stop()
        #expect(model.steps == nil)
    }
}

extension CrossoverModelTests {
    /// Bass management applies to every speaker set to Small, the surround and rear pairs too,
    /// so each of them gets the falling tones on its own channel.
    @Test(arguments: Speaker.allCases.filter { $0 != .subwoofer })
    func everySpeakerInSevenPointOneGetsTheCrossoverTones(speaker: Speaker) {
        let model = SpeakerTestModel(simulatedChannels: 8, renderVoice: { _, _ in nil })
        model.refresh()
        model.choose(.crossover)
        #expect(model.isAvailable(speaker))
        model.toggle(speaker)
        #expect(model.playing == speaker)
        #expect(model.steps == .falling)
    }

    @Test func theRearChannelsCarryTheTonesAndNothingElse() {
        let map = ChannelMap(labels: [], channelCount: 8)
        let clip = ToneSteps.falling.clip(sampleRate: 48_000)
        for speaker in [Speaker.surroundLeft, .surroundRight, .rearLeft, .rearRight] {
            let channel = map.channels[speaker]!
            let generator = SignalGenerator(sampleRate: 48_000)
            generator.select(channel: channel, signal: .clip(clip))
            let result = SignalGeneratorTests.peaks(generator)
            #expect(result[channel] > 0.1, "\(speaker.name) on channel \(channel)")
            #expect(result.enumerated().allSatisfy { $0.offset == channel || $0.element == 0 })
        }
    }
}

@MainActor
struct VoiceReadinessTests {
    private let spoken = Clip([0.5, -0.5])

    /// A model with no audio hardware whose voice renderer is `render`.
    private func model(_ render: @escaping @Sendable (String, Double) async -> Clip?) -> SpeakerTestModel {
        let model = SpeakerTestModel(simulatedChannels: 8, renderVoice: render)
        model.refresh()
        return model
    }

    private func clip(_ model: SpeakerTestModel, _ speaker: Speaker) -> Clip? {
        if case .clip(let clip) = model.signal(for: speaker) { clip } else { nil }
    }

    @Test func voiceCannotBeChosenWhileItIsPrepared() async {
        let spoken = spoken
        let model = model { _, _ in spoken }
        #expect(model.voiceState == .preparing)
        #expect(!model.canChoose(.voice))
        model.choose(.voice)
        #expect(model.sound == .noise)

        await model.voiceTask?.value
        #expect(model.voiceState == .ready)
        model.choose(.voice)
        #expect(model.sound == .voice)
        // Every speaker but the subwoofer says its name; none falls back to another sound.
        for speaker in Speaker.allCases where speaker != .subwoofer {
            #expect(clip(model, speaker) === spoken)
        }
    }

    @Test func failedSynthesisIsReportedAndVoiceStaysUnavailable() async {
        // One missing name is enough: that speaker would otherwise play something else.
        let spoken = spoken
        let model = model { name, _ in name == Speaker.rearLeft.name ? nil : spoken }
        await model.voiceTask?.value
        #expect(model.voiceState == .failed)
        model.choose(.voice)
        #expect(model.sound == .noise)
        model.choose(.chime)
        #expect(model.sound == .chime)
        #expect(clip(model, .center) != nil)
    }

    @Test func aFailureIsTriedAgainOnTheNextRefresh() async {
        let attempts = Attempts()
        let spoken = spoken
        let model = model { _, _ in await attempts.next() == 1 ? nil : spoken }
        await model.voiceTask?.value
        #expect(model.voiceState == .failed)
        model.refresh()
        await model.voiceTask?.value
        #expect(model.voiceState == .ready)
    }

    @Test func aNewSampleRateTakesVoiceAwayUntilItIsRecordedAgain() async {
        let spoken = spoken
        let model = model { _, _ in spoken }
        await model.voiceTask?.value
        model.choose(.voice)

        // The same output again keeps the recordings.
        model.refresh()
        #expect(model.voiceState == .ready)
        #expect(model.sound == .voice)

        model.prepareSounds(sampleRate: 44_100)
        #expect(model.voiceState == .preparing)
        #expect(model.sound == .chime)
        await model.voiceTask?.value
        #expect(model.voiceState == .ready)
    }

    private actor Attempts {
        private var count = 0
        func next() -> Int {
            count += 1
            return count
        }
    }
}
