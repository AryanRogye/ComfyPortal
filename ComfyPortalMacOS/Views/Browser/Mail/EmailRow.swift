import SwiftUI

struct EmailRow: View {
    let email: ResultResponse
    let isExpanded: Bool
    let toggle: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Button(action: toggle) {
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text(email.senderEmail)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    Spacer(minLength: 12)
                    Image(systemName: "chevron.right")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .rotationEffect(.degrees(isExpanded ? 90 : 0))
                        .transaction { if reduceMotion { $0.animation = nil } }
                        .accessibilityHidden(true)
                }

                EmailRevealLayout(progress: isExpanded ? 1 : 0) {
                    Text(email.list)
                        .lineLimit(2)
                        .minimumScaleFactor(1)
                        .opacity(isExpanded ? 0 : 1)
                        .accessibilityHidden(isExpanded)
                        .animation(reduceMotion ? .easeInOut(duration: 0.15) : nil, value: isExpanded)
                    Text(email.list)
                        .lineLimit(nil)
                        .fixedSize(horizontal: false, vertical: true)
                        .opacity(isExpanded ? 1 : 0)
                        .accessibilityHidden(!isExpanded)
                        .animation(reduceMotion ? .easeInOut(duration: 0.15) : nil, value: isExpanded)
                }
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.leading)
                .clipped()
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityValue(isExpanded ? "Expanded" : "Collapsed")
        .accessibilityHint(isExpanded ? "Collapse email" : "Expand email")
    }
}
