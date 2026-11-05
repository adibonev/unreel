import SwiftUI

// Phase 3: how to set up the Instagram → Unreel automation, and a test of it. Onboarding (6b) shows the
// same steps, video and test; this screen stays in the debug menu. The steps name the Shortcuts app's
// own labels (iOS 17–27).
struct RedirectView: View {
    var redirect: Redirect
    @Environment(\.dismiss) private var dismiss

    static let steps: [LocalizedStringKey] = [
        "Open the **Shortcuts** app and tap **Automation** at the bottom.",
        "Tap **+** (or **New Automation**), then choose **App**.",
        "Tap **Choose**, select **Instagram**, then tap **Done**.",
        "Leave only **Is Opened** checked.",
        "Select **Run Immediately** and turn off **Notify When Run**. Tap **Next**.",
        "Tap **New Blank Automation**, then **Add Action**.",
        "Search for **Unreel**. In the Unreel section, choose **Open Unreel** with Unreel's icon, not the one with the arrow icon (that's Shortcuts' **Open App**).",
        "Tap **Done**.",
    ]

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Text("When you open Instagram, Unreel opens instead. Instagram stays on your iPhone, so its notifications keep coming.")
                    RedirectVideo()
                }

                Section("Set up the automation") {
                    ForEach(Self.steps.indices, id: \.self) { index in
                        HStack(alignment: .firstTextBaseline, spacing: 12) {
                            Text((index + 1).formatted())
                                .monospacedDigit()
                                .foregroundStyle(.secondary)
                            Text(Self.steps[index])
                        }
                    }
                }

                Section {
                    Button("Test now") {
                        redirect.startTest()
                    }
                    .disabled(redirect.isTesting)
                    RedirectTestResult(redirect: redirect)
                } header: {
                    Text("Test it")
                } footer: {
                    Text("Unreel opens Instagram. If the automation works, you're back here within 3 seconds.")
                }
            }
            .navigationTitle("Redirect")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
        }
    }
}

// The textless setup video (the owner records it; a placeholder until then).
struct RedirectVideo: View {
    var body: some View {
        RoundedRectangle(cornerRadius: 12)
            .fill(.quaternary)
            .frame(height: 180)
            .overlay {
                Image(systemName: "play.rectangle")
                    .font(.largeTitle)
                    .foregroundStyle(.secondary)
            }
            .accessibilityHidden(true)
    }
}

// The outcome of a Test now (the debug menu's Redirect screen).
struct RedirectTestResult: View {
    var redirect: Redirect

    var body: some View {
        if redirect.isTesting {
            HStack(spacing: 12) {
                ProgressView()
                Text("Testing…")
            }
        } else {
            switch redirect.outcome {
            case .works(let milliseconds):
                VStack(alignment: .leading, spacing: 4) {
                    Label("Works!", systemImage: "checkmark.circle.fill")
                        .font(.headline)
                        .foregroundStyle(.green)
                    Text("Back in \(seconds(milliseconds)) s.")
                    if milliseconds > Redirect.slowMilliseconds {
                        Text("Instagram took long to start. That's normal the first time.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
            case .wrongAction:
                VStack(alignment: .leading, spacing: 4) {
                    Label("Wrong action", systemImage: "exclamationmark.triangle.fill")
                        .font(.headline)
                        .foregroundStyle(.orange)
                    Text("Your automation opens Unreel with **Open App**. Replace it with the **Open Unreel** action under Unreel (Unreel's icon).")
                }
            case .failed:
                AutomationHelp()
            case .instagramMissing:
                VStack(alignment: .leading, spacing: 4) {
                    Label("Instagram isn't installed", systemImage: "exclamationmark.triangle.fill")
                        .font(.headline)
                        .foregroundStyle(.orange)
                    Text("Install Instagram from the App Store, then test again.")
                }
            case nil:
                EmptyView()
            }
        }
    }

    private func seconds(_ milliseconds: Int) -> String {
        (Double(milliseconds) / 1000).formatted(.number.precision(.fractionLength(1)))
    }
}

// Back in Unreel without the automation (a test, or onboarding's proof): what to check.
struct AutomationHelp: View {
    private let checks: [LocalizedStringKey] = [
        "The automation is for **Instagram** with **Is Opened**.",
        "**Run Immediately** is selected and **Notify When Run** is off.",
        "Its action is **Open Unreel** from Unreel.",
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label("Didn't work", systemImage: "xmark.octagon.fill")
                .font(.headline)
                .foregroundStyle(.red)
            Text("The automation didn't open Unreel.")
            Text("Check that:")
                .padding(.top, 4)
            ForEach(checks.indices, id: \.self) { index in
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(verbatim: "•")
                    Text(checks[index])
                }
            }
        }
    }
}
