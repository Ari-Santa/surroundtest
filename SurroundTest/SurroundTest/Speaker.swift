import CoreAudioTypes

nonisolated enum Speaker: CaseIterable, Hashable {
    // Declared in the order the sweep walks the room: clockwise, subwoofer last.
    case frontLeft, center, frontRight, surroundRight, rearRight, rearLeft, surroundLeft, subwoofer

    var name: String {
        switch self {
        case .frontLeft: "Front Left"
        case .center: "Center"
        case .frontRight: "Front Right"
        case .surroundLeft: "Surround Left"
        case .surroundRight: "Surround Right"
        case .rearLeft: "Rear Left"
        case .rearRight: "Rear Right"
        case .subwoofer: "Subwoofer"
        }
    }
}

/// Which output channel feeds which speaker.
nonisolated struct ChannelMap: Equatable {
    var channelCount: Int
    var channels: [Speaker: Int]
    /// True when the route did not label its channels and the usual HDMI order is used.
    var isAssumed: Bool

    var layoutName: String {
        let hasSub = channels[.subwoofer] != nil
        let mains = channels.count - (hasSub ? 1 : 0)
        if mains == 2 && !hasSub { return "Stereo" }
        return "\(mains).\(hasSub ? 1 : 0)"
    }

    /// - Parameters:
    ///   - labels: one Core Audio channel label per output channel, as reported by the route.
    ///   - channelCount: number of channels the output is actually running with.
    init(labels: [AudioChannelLabel], channelCount: Int) {
        self.channelCount = channelCount

        // Some 7.1 layouts call the side pair "surround direct" and the back pair "surround".
        let sidesAreDirect = labels.contains(kAudioChannelLabel_LeftSurroundDirect)
            && labels.contains(kAudioChannelLabel_LeftSurround)

        var found: [Speaker: Int] = [:]
        for (index, label) in labels.prefix(channelCount).enumerated() {
            let speaker: Speaker? = switch label {
            case kAudioChannelLabel_Left: .frontLeft
            case kAudioChannelLabel_Right: .frontRight
            case kAudioChannelLabel_Center: .center
            case kAudioChannelLabel_LFEScreen: .subwoofer
            case kAudioChannelLabel_LeftSurround: sidesAreDirect ? .rearLeft : .surroundLeft
            case kAudioChannelLabel_RightSurround: sidesAreDirect ? .rearRight : .surroundRight
            case kAudioChannelLabel_LeftSurroundDirect: .surroundLeft
            case kAudioChannelLabel_RightSurroundDirect: .surroundRight
            case kAudioChannelLabel_RearSurroundLeft: .rearLeft
            case kAudioChannelLabel_RearSurroundRight: .rearRight
            default: nil
            }
            if let speaker, found[speaker] == nil { found[speaker] = index }
        }

        // Trust the labels only if they account for every channel. Routes with more than eight
        // channels also carry height channels, which are not tested, so there the usual 5.1
        // core has to be labelled.
        let core: [Speaker] = [.frontLeft, .frontRight, .center, .subwoofer, .surroundLeft, .surroundRight]
        let isComplete = channelCount > 8 ? core.allSatisfy { found[$0] != nil } : found.count == channelCount
        if isComplete {
            channels = found
            isAssumed = false
            return
        }

        let order: [Speaker] = switch channelCount {
        case 8...: [.frontLeft, .frontRight, .center, .subwoofer, .surroundLeft, .surroundRight, .rearLeft, .rearRight]
        case 6...: [.frontLeft, .frontRight, .center, .subwoofer, .surroundLeft, .surroundRight]
        default: [.frontLeft, .frontRight]
        }
        channels = Dictionary(uniqueKeysWithValues: order.prefix(channelCount).enumerated().map { ($1, $0) })
        isAssumed = channelCount > 2
    }
}
