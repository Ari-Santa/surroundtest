import AVFoundation
import Combine
import SwiftUI

struct ContentView: View {
    @State var model: SpeakerTestModel
    @State private var showsPrivacy = false
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            Backdrop(tint: model.playing?.tint)
            VStack(spacing: 20) {
                header.zIndex(1) // stays above the sound waves
                Stage(available: Set(Speaker.allCases.filter(model.isAvailable)),
                      playing: model.playing,
                      startedAt: model.startedAt,
                      sweepStep: model.isSweeping ? model.sweepStep : nil,
                      select: model.toggle)
                    .padding(.vertical, 20)
                    .focusSection()
                controls.focusSection().zIndex(1)
            }
        }
        .onPlayPauseCommand { model.toggleSweep() }
        // Menu/Back closes the cover, and focus returns to the Privacy button.
        .fullScreenCover(isPresented: $showsPrivacy) { PrivacyView() }
        .onChange(of: scenePhase, initial: true) {
            switch scenePhase {
            case .active: model.refresh()
            case .background: model.suspend()
            default: model.stop()
            }
        }
        .onReceive(audioChanges) { _ in
            if scenePhase == .active { model.refresh() }
        }
    }

    /// Notifications after which the output has to be set up again.
    private var audioChanges: some Publisher<Notification, Never> {
        let center = NotificationCenter.default
        return center.publisher(for: AVAudioSession.routeChangeNotification)
            // Our own category and channel count requests also post route changes.
            .filter {
                let raw = $0.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt
                let reason = raw.flatMap(AVAudioSession.RouteChangeReason.init)
                return reason == .newDeviceAvailable || reason == .oldDeviceUnavailable
            }
            .merge(with: center.publisher(for: AVAudioSession.mediaServicesWereResetNotification))
            .receive(on: DispatchQueue.main)
    }

    private var header: some View {
        VStack(spacing: 4) {
            // The title becomes the name of whatever is playing.
            HStack(spacing: 24) {
                ZStack {
                    Text(model.playing?.name ?? "Surround Test")
                        .id(model.playing)
                        .transition(.blurReplace)
                }
                if let steps = model.steps {
                    TimelineView(.periodic(from: model.startedAt, by: ToneSteps.step / 4)) { context in
                        let frequency = steps.frequencies[steps.index(after: context.date.timeIntervalSince(model.startedAt))]
                        Text("\(Int(frequency)) Hz")
                            .monospacedDigit()
                            .foregroundStyle(model.playing?.tint ?? .primary)
                            .contentTransition(.numericText(value: frequency))
                            .animation(reduceMotion ? nil : .snappy, value: frequency)
                    }
                    .transition(.opacity)
                }
            }
            .font(.system(size: 58, weight: .bold, design: .rounded))
            .animation(.spring(duration: 0.4), value: model.playing)
            if let steps = model.steps {
                frequencyLadder(steps)
            } else if let error = model.errorMessage {
                Text(error).foregroundStyle(.red)
            } else {
                Text("\(model.routeName) · \(model.map.layoutName) · \(model.map.channelCount) channels"
                     + (model.map.isAssumed ? " (standard order)" : ""))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    /// Every frequency in the series, the one playing highlighted, so the listener can tell
    /// at which step the bass moved to the subwoofer.
    private func frequencyLadder(_ steps: ToneSteps) -> some View {
        TimelineView(.periodic(from: model.startedAt, by: ToneSteps.step / 4)) { context in
            let current = steps.index(after: context.date.timeIntervalSince(model.startedAt))
            HStack(spacing: 18) {
                ForEach(Array(steps.frequencies.enumerated()), id: \.offset) { index, frequency in
                    Text("\(Int(frequency))")
                        .fontWeight(index == current ? .bold : .regular)
                        .foregroundStyle(index == current ? AnyShapeStyle(model.playing?.tint ?? .primary)
                                                          : AnyShapeStyle(.secondary))
                }
                Text("Hz").foregroundStyle(.secondary)
            }
            .monospacedDigit()
            .font(.caption)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Playing \(Int(steps.frequencies[current])) hertz")
        }
    }

    private var soundPicker: some View {
        HStack(spacing: 24) {
            ForEach(TestSound.allCases, id: \.self) { sound in
                let isSelected = model.sound == sound
                Button {
                    model.choose(sound)
                } label: {
                    Label(sound.rawValue, systemImage: symbol(for: sound))
                        .foregroundStyle(isSelected ? AnyShapeStyle(.green) : AnyShapeStyle(.primary))
                        .symbolEffect(.bounce, value: isSelected)
                }
                .disabled(!model.canChoose(sound))
                .opacity(model.canChoose(sound) ? 1 : 0.45)
                .accessibilityValue(sound == .voice ? voiceNote ?? "" : "")
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
    }

    private func symbol(for sound: TestSound) -> String {
        guard sound == .voice else { return sound.symbol }
        return switch model.voiceState {
        case .preparing: "hourglass"
        case .ready: sound.symbol
        case .failed: "exclamationmark.triangle.fill"
        }
    }

    /// Says why Voice cannot be chosen; nil once it can.
    private var voiceNote: String? {
        switch model.voiceState {
        case .preparing: "Preparing the voice…"
        case .ready: nil
        case .failed: "The voice could not be prepared on this Apple TV. The other sounds work as usual."
        }
    }

    private var hint: String {
        if model.sound == .crossover {
            return "Speakers step down from 200 Hz and the subwoofer steps up from 40 Hz."
                + " Bass should move to the subwoofer near your receiver's crossover, often 80 Hz."
        }
        return model.map.channelCount <= 2
            ? "Only stereo is available. For surround, check Settings › Video and Audio on your Apple TV."
            : "Select a speaker to hear it. Play/Pause tests them all in turn."
    }

    private var controls: some View {
        VStack(spacing: 12) {
            HStack(spacing: 60) {
                soundPicker.focusSection()
                if model.errorMessage != nil {
                    Button("Try Again", systemImage: "arrow.clockwise") { model.refresh() }
                } else {
                    Button {
                        model.toggleSweep()
                    } label: {
                        Label(model.isSweeping ? "Stop" : "Test All Speakers",
                              systemImage: model.isSweeping ? "stop.fill" : "play.fill")
                            .contentTransition(.symbolEffect(.replace))
                    }
                }
                Button("Privacy", systemImage: "hand.raised.fill") {
                    model.stop()
                    showsPrivacy = true
                }
            }

            VStack(spacing: 4) {
                Text(hint + " Start at a moderate volume.")
                // Keeps its line when empty, so the room does not jump when the voice is ready.
                Text(voiceNote ?? " ")
                    .accessibilityHidden(voiceNote == nil)
            }
            .font(.caption2)
            .foregroundStyle(.secondary)
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.3), value: model.voiceState)
        }
        .frame(maxWidth: .infinity)
    }
}

#Preview("7.1") {
    ContentView(model: SpeakerTestModel(simulatedChannels: 8))
}

#Preview("Stereo") {
    ContentView(model: SpeakerTestModel(simulatedChannels: 2))
}
