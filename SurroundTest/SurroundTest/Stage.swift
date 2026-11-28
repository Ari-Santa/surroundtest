import SwiftUI

// The animated room. Kept free of audio and tvOS-only API so it only depends on the values passed in.

extension Speaker {
    /// Position in the room seen from above, in unit coordinates. The TV is at the top.
    ///
    /// The remote moves focus in straight lines, so the speakers share three rows and the
    /// left and right ones share a column each. Keep it that way when moving them.
    var position: UnitPoint {
        let (left, right) = (0.12, 0.88)
        let (front, side, rear) = (0.12, 0.50, 0.86)
        return switch self {
        case .frontLeft: UnitPoint(x: left, y: front)
        case .center: UnitPoint(x: 0.50, y: front)
        case .subwoofer: UnitPoint(x: 0.69, y: front)
        case .frontRight: UnitPoint(x: right, y: front)
        case .surroundLeft: UnitPoint(x: left, y: side)
        case .surroundRight: UnitPoint(x: right, y: side)
        case .rearLeft: UnitPoint(x: left, y: rear)
        case .rearRight: UnitPoint(x: right, y: rear)
        }
    }

    var tint: Color {
        self == .subwoofer ? Color(red: 1.0, green: 0.55, blue: 0.25) : Color(red: 0.25, green: 0.95, blue: 0.75)
    }

    static let listener = UnitPoint(x: 0.50, y: 0.56)
}

private extension UnitPoint {
    func point(in size: CGSize) -> CGPoint { CGPoint(x: x * size.width, y: y * size.height) }
}

/// A slowly drifting gradient that takes on the colour of whatever is playing.
struct Backdrop: View {
    var tint: Color?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: reduceMotion)) { context in
            let t = context.date.timeIntervalSinceReferenceDate
            let drift = { (speed: Double) in Float(sin(t * speed)) * 0.18 }
            let base = Color(red: 0.03, green: 0.04, blue: 0.09)
            let glow = tint?.mix(with: .black, by: 0.62) ?? Color(red: 0.16, green: 0.12, blue: 0.38)
            MeshGradient(width: 3, height: 3, points: [
                [0, 0], [0.5 + drift(0.23), 0], [1, 0],
                [0, 0.5 + drift(0.31)], [0.5 + drift(0.17), 0.5 + drift(0.29)], [1, 0.5 + drift(0.19)],
                [0, 1], [0.5 + drift(0.27), 1], [1, 1],
            ], colors: [
                base, Color(red: 0.07, green: 0.09, blue: 0.22), base,
                Color(red: 0.05, green: 0.13, blue: 0.22), glow, Color(red: 0.12, green: 0.07, blue: 0.24),
                base, Color(red: 0.04, green: 0.08, blue: 0.16), base,
            ], background: base)
        }
        .animation(.easeInOut(duration: 0.8), value: tint)
        .ignoresSafeArea()
    }
}

struct Stage: View {
    var available: Set<Speaker>
    var playing: Speaker?
    /// When the current speaker started, driving the waves and the countdown ring.
    var startedAt: Date
    /// How long each speaker plays during a sweep; nil when not sweeping.
    var sweepStep: TimeInterval?
    var select: (Speaker) -> Void

    @State private var hasAppeared = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { geometry in
            let size = geometry.size
            let listener = Speaker.listener.point(in: size)
            ZStack {
                floor(size: size)
                if let playing {
                    SoundWaves(speaker: playing, startedAt: startedAt, still: reduceMotion)
                        .id(playing)
                        .transition(.opacity)
                }
                seat.position(listener)

                ForEach(Array(Speaker.allCases.enumerated()), id: \.element) { index, speaker in
                    let isPlaying = playing == speaker
                    Button {
                        select(speaker)
                    } label: {
                        SpeakerOrb(speaker: speaker, isPlaying: isPlaying,
                                   countdown: isPlaying ? sweepStep : nil, startedAt: startedAt)
                    }
                    .buttonStyle(OrbButtonStyle(tint: speaker.tint))
                    .disabled(!available.contains(speaker))
                    .opacity(available.contains(speaker) ? 1 : 0.22)
                    .accessibilityLabel(speaker.name)
                    .accessibilityValue(isPlaying ? "Playing" : "")
                    // Speakers fly out from the seat one after another.
                    .position(hasAppeared || reduceMotion ? speaker.position.point(in: size) : listener)
                    .animation(.spring(duration: 0.7, bounce: 0.35).delay(Double(index) * 0.07), value: hasAppeared)
                }
            }
            .animation(.easeInOut(duration: 0.3), value: playing)
        }
        .onAppear { hasAppeared = true }
    }

    private func floor(size: CGSize) -> some View {
        Canvas { context, _ in
            let listener = Speaker.listener.point(in: size)
            for step in 1...4 {
                let w = size.width * 0.2 * Double(step), h = size.height * 0.2 * Double(step)
                let ring = Path(ellipseIn: CGRect(x: listener.x - w / 2, y: listener.y - h / 2, width: w, height: h))
                context.stroke(ring, with: .color(.white.opacity(0.07)), lineWidth: 2)
            }
            // The TV.
            let tv = CGRect(x: size.width * 0.39, y: -22, width: size.width * 0.22, height: 10)
            context.fill(Path(roundedRect: tv, cornerRadius: 5), with: .color(.white.opacity(0.35)))
        }
        .accessibilityHidden(true)
    }

    private var seat: some View {
        Image(systemName: "sofa.fill")
            .font(.system(size: 64))
            .foregroundStyle(.white.opacity(0.85))
            .shadow(color: playing?.tint ?? .clear, radius: 30)
            .accessibilityLabel("Your seat")
    }
}

/// Rings travelling from the active speaker: arcs aimed at the seat, full circles for the subwoofer.
private struct SoundWaves: View {
    var speaker: Speaker
    var startedAt: Date
    var still: Bool

    /// How far past the room the drawing extends, so rings are not cut off at its edges.
    private let bleed: CGFloat = 400

    var body: some View {
        TimelineView(.animation(paused: still)) { timeline in
            Canvas { context, canvas in
                context.translateBy(x: bleed, y: bleed)
                let size = CGSize(width: canvas.width - 2 * bleed, height: canvas.height - 2 * bleed)
                let source = speaker.position.point(in: size)
                let listener = Speaker.listener.point(in: size)
                let dx = listener.x - source.x, dy = listener.y - source.y
                let reach = hypot(dx, dy)
                let heading = Angle(radians: atan2(dy, dx))
                let isSub = speaker == .subwoofer
                let spread = Angle(degrees: isSub ? 180 : 34)
                let count = isSub ? 4 : 6
                let period = isSub ? 2.2 : 1.5
                let elapsed = still ? 0 : timeline.date.timeIntervalSince(startedAt)

                for index in 0..<count {
                    let progress = (elapsed / period + Double(index) / Double(count))
                        .truncatingRemainder(dividingBy: 1)
                    let radius = 70 + progress * (isSub ? size.height * 0.6 : reach - 90)
                    var arc = Path()
                    arc.addArc(center: source, radius: radius,
                               startAngle: heading - spread, endAngle: heading + spread, clockwise: false)
                    context.stroke(arc, with: .color(speaker.tint.opacity((1 - progress) * 0.85)),
                                   style: StrokeStyle(lineWidth: (isSub ? 14 : 8) * (1 - progress) + 2, lineCap: .round))
                }
            }
        }
        .padding(-bleed)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

private struct SpeakerOrb: View {
    var speaker: Speaker
    var isPlaying: Bool
    var countdown: TimeInterval?
    var startedAt: Date

    var body: some View {
        ZStack {
            Circle()
                .fill(isPlaying ? AnyShapeStyle(speaker.tint.gradient) : AnyShapeStyle(.white.opacity(0.1)))
            Circle()
                .strokeBorder(.white.opacity(0.22), lineWidth: 2)
            Image(systemName: speaker == .subwoofer ? "hifispeaker.fill" : "speaker.wave.3.fill")
                .font(.system(size: 44))
                .foregroundStyle(isPlaying ? .black : .white)
                .symbolEffect(.variableColor.iterative, isActive: isPlaying)
            if let countdown {
                TimelineView(.animation) { timeline in
                    Circle()
                        .trim(from: 0, to: min(1, timeline.date.timeIntervalSince(startedAt) / countdown))
                        .stroke(.white, style: StrokeStyle(lineWidth: 7, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                        .padding(-12)
                }
            }
        }
        .frame(width: 126, height: 126)
        .overlay(alignment: .bottom) {
            Text(speaker.name)
                .font(.system(size: 25, weight: .semibold))
                .foregroundStyle(.white)
                .fixedSize()
                .offset(y: 54)
        }
    }
}

/// Lifts and glows the focused speaker.
private struct OrbButtonStyle: ButtonStyle {
    var tint: Color

    func makeBody(configuration: Configuration) -> some View {
        Orb(configuration: configuration, tint: tint)
    }

    private struct Orb: View {
        let configuration: ButtonStyleConfiguration
        let tint: Color
        @Environment(\.isFocused) private var isFocused

        var body: some View {
            configuration.label
                .background {
                    Circle()
                        .strokeBorder(.white, lineWidth: 5)
                        .padding(-6)
                        .opacity(isFocused ? 1 : 0)
                }
                .shadow(color: isFocused ? tint.opacity(0.9) : .clear, radius: 36)
                .scaleEffect(configuration.isPressed ? 1.05 : isFocused ? 1.22 : 1)
                .animation(.spring(duration: 0.35, bounce: 0.45), value: isFocused)
                .animation(.spring(duration: 0.2), value: configuration.isPressed)
        }
    }
}
