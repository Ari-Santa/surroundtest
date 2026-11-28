import SwiftUI

@main
struct SurroundTestApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView(model: SpeakerTestModel())
                .preferredColorScheme(.dark)
        }
    }
}
