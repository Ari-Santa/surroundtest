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
    private func peaks(_ generator: SignalGenerator, channels: Int = 8) -> [Float] {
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

    @Test(arguments: [SignalGenerator.Signal.pinkNoise, .lowTone])
    func onlyTheSelectedChannelMakesSound(signal: SignalGenerator.Signal) {
        let generator = SignalGenerator(sampleRate: 48_000)
        for channel in 0..<8 {
            generator.select(channel: channel, signal: signal)
            _ = peaks(generator) // lets the previous channel fade out
            let result = peaks(generator)
            #expect(result[channel] > 0.05 && result[channel] <= 1)
            #expect(result.enumerated().allSatisfy { $0.offset == channel || $0.element == 0 })
        }
    }

    @Test func silenceStopsAllChannels() {
        let generator = SignalGenerator(sampleRate: 48_000)
        generator.select(channel: 2, signal: .pinkNoise)
        _ = peaks(generator)
        generator.silence()
        _ = peaks(generator)
        #expect(peaks(generator).allSatisfy { $0 == 0 })
    }

    @Test func clipPlaysFromTheStartOnOneChannel() {
        let generator = SignalGenerator(sampleRate: 48_000)
        generator.select(channel: 3, signal: .clip(Synth.chime(sampleRate: 48_000)))
        let result = peaks(generator)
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
