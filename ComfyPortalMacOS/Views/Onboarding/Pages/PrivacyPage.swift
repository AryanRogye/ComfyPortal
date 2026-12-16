import SwiftUI

struct PrivacyPage: View {
    @Environment(AnalyticsManager.self) private var analyticsManager
    @Environment(SearchCoordinator.self) private var searchCoordinator

    var body: some View {
        @Bindable var analyticsManager = analyticsManager
        @Bindable var searchCoordinator = searchCoordinator

        OnboardingPageLayout(
            step: .privacy,
            eyebrow: "Privacy",
            title: "Make it yours",
            message: "Both choices are optional. You can change them anytime in Settings → Privacy."
        ) {
            DemoPanel {
                VStack(alignment: .leading, spacing: 14) {
                    VStack(alignment: .leading, spacing: 8) {
                        Toggle(isOn: $analyticsManager.analyticsEnabled) {
                            Text("Share weekly usage statistics")
                                .font(.headline)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .accessibilityIdentifier("onboarding.analytics")

                        Text("I build ComfyPortal on my own. A weekly count helps me see how many people use it. I'd appreciate your help, and it's okay to skip.")
                            .foregroundStyle(.secondary)
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        if let exampleJSON = AnalyticsManager.AnalyticsPayload.exampleJSON {
                            Text("Example check-in payload")
                                .font(.caption.weight(.semibold))
                            Text(highlightedPayload(exampleJSON))
                                .font(.caption.monospaced())
                                .lineLimit(nil)
                                .fixedSize(horizontal: false, vertical: true)
                                .textSelection(.enabled)
                                .padding(10)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(.quaternary, in: .rect(cornerRadius: 8))
                        }

                        Link(
                            "Check-in source on GitHub",
                            destination: URL(string: "https://github.com/AryanRogye/ComfyPortal/blob/main/analytics/src/index.ts")!
                        )
                        .font(.caption)
                        .tint(.primary)

                        Text("The token resets weekly. The check-in excludes browsing history and search queries.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    Divider()

                    VStack(alignment: .leading, spacing: 8) {
                        Toggle(isOn: $searchCoordinator.searchSuggestionsUseGoogle) {
                            Text("Get search suggestions from Google")
                                .font(.headline)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .accessibilityIdentifier("onboarding.googleSuggestions")

                        Text("Pick a suggested search before you finish typing. ComfyPortal sends what you type to Google for suggestions, whichever search engine you use. Private browsing skips Google suggestions.")
                            .foregroundStyle(.secondary)
                    }
                }
                .toggleStyle(.switch)
                .tint(Color.comfyBlue)
                .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    /// Highlights quoted keys and values in the check-in example.
    private func highlightedPayload(_ json: String) -> AttributedString {
        var payload = AttributedString(json)
        for line in json.split(separator: "\n") {
            let fields = line.split(separator: ":", maxSplits: 1)
            guard fields.count == 2 else { continue }

            if let key = payload.range(of: fields[0].trimmingCharacters(in: .whitespaces)) {
                payload[key].foregroundColor = Color(red: 0.66, green: 0.87, blue: 1)
            }
            let valueText = fields[1]
                .trimmingCharacters(in: .whitespaces)
                .trimmingCharacters(in: CharacterSet(charactersIn: ","))
            if let value = payload.range(of: valueText) {
                payload[value].foregroundColor = Color(red: 0.76, green: 0.96, blue: 0.66)
            }
        }
        return payload
    }
}
