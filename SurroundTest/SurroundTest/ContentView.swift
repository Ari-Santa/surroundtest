import AVFoundation
import Combine
import SwiftUI

struct ContentView: View {
    @State var model: SpeakerTestModel
    @Environment(\.scenePhase) private var scenePhase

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
            ZStack {
                Text(model.playing?.name ?? "Surround Test")
                    .font(.system(size: 58, weight: .bold, design: .rounded))
                    .id(model.playing)
                    .transition(.blurReplace)
            }
            .animation(.spring(duration: 0.4), value: model.playing)
            if let error = model.errorMessage {
                Text(error).foregroundStyle(.red)
            } else {
                Text("\(model.routeName) · \(model.map.layoutName) · \(model.map.channelCount) channels"
                     + (model.map.isAssumed ? " (standard order)" : ""))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var soundPicker: some View {
        HStack(spacing: 24) {
            ForEach(TestSound.allCases, id: \.self) { sound in
                let isSelected = model.sound == sound
                Button {
                    model.sound = sound
                } label: {
                    Label(sound.rawValue, systemImage: sound.symbol)
                        .foregroundStyle(isSelected ? AnyShapeStyle(.green) : AnyShapeStyle(.primary))
                        .symbolEffect(.bounce, value: isSelected)
                }
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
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
            }

            Text(model.map.channelCount <= 2
                 ? "Only stereo is available. For surround, check Settings › Video and Audio on your Apple TV."
                 : "Select a speaker to hear it. Play/Pause tests them all in turn.")
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }
}

#Preview("7.1") {
    ContentView(model: SpeakerTestModel(simulatedChannels: 8))
}
