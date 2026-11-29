import SwiftUI

/// The privacy policy and support contact, as also given in the App Store listing.
nonisolated enum PrivacyPolicy {
    static let paragraphs = [
        "Surround Test does not collect, store or share any personal data. It has no accounts, "
            + "analytics, advertising or tracking, and it does not use the network.",
        "Because nothing is collected, there is nothing to retain or delete.",
    ]
    static let contact = "Questions or problems? Contact the developer at"
    /// Shown as text: Apple TV has no browser to open it in.
    static let supportAddress = "apps.langnes.cc/support"
}

/// Presented over the room. Menu/Back or Done closes it.
struct PrivacyView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack {
            Backdrop(tint: nil)
            VStack(spacing: 36) {
                Label("Privacy", systemImage: "hand.raised.fill")
                    .font(.system(size: 58, weight: .bold, design: .rounded))
                VStack(spacing: 20) {
                    ForEach(PrivacyPolicy.paragraphs, id: \.self) { Text($0) }
                }
                VStack(spacing: 8) {
                    Text(PrivacyPolicy.contact)
                        .foregroundStyle(.secondary)
                    Text(PrivacyPolicy.supportAddress)
                        .font(.title3.weight(.semibold))
                }
                .accessibilityElement(children: .combine)
                Button("Done") { dismiss() }
                    .padding(.top, 12)
            }
            .multilineTextAlignment(.center)
            .frame(maxWidth: 1200)
        }
    }
}

#Preview {
    PrivacyView()
}
