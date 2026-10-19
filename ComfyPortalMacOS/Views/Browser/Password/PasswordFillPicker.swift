import SwiftUI

struct PasswordFillPicker: View {
    let suggestion: PasswordFillSuggestion
    let onSelect: (UserWebsitePassword) -> Void
    let onDismiss: () -> Void

    var body: some View {
        GeometryReader { geometry in
            content
                .frame(width: min(280, geometry.size.width - 24))
                .offset(position(in: geometry.size))
        }
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                Image(systemName: "key.fill")
                    .foregroundStyle(.secondary)
                Text("Passwords for \(suggestion.host)")
                    .font(.system(size: 12, weight: .semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Spacer(minLength: 4)
                Button("Dismiss", systemImage: "xmark", action: onDismiss)
                    .labelStyle(.iconOnly)
                    .buttonStyle(.plain)
                    .help("Dismiss password suggestions")
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)

            Divider()

            ScrollView {
                VStack(spacing: 0) {
                    ForEach(suggestion.credentials, id: \.self) { credential in
                        Button {
                            onSelect(credential)
                        } label: {
                            HStack(spacing: 10) {
                                Image(systemName: "person.crop.circle")
                                    .foregroundStyle(.secondary)
                                Text(accountName(for: credential))
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.8)
                                Spacer(minLength: 0)
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 9)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .frame(maxHeight: 176)
        }
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))
        .overlay {
            RoundedRectangle(cornerRadius: 12)
                .strokeBorder(.primary.opacity(0.1))
        }
        .shadow(color: .black.opacity(0.18), radius: 14, y: 5)
        .accessibilityLabel("Saved passwords for \(suggestion.host)")
    }

    private func accountName(for credential: UserWebsitePassword) -> String {
        guard let username = credential.username, !username.isEmpty else { return "No username" }
        return username
    }

    private func position(in size: CGSize) -> CGSize {
        let width = min(280, size.width - 24)
        let height = min(44 + CGFloat(suggestion.credentials.count) * 38, 220)
        let below = suggestion.rect.maxY + 6
        let preferredY = below + height <= size.height
            ? below : suggestion.rect.minY - height - 6

        return CGSize(
            width: max(12, min(suggestion.rect.minX, size.width - width - 12)),
            height: max(8, min(preferredY, size.height - height - 8))
        )
    }
}
