import SwiftUI

struct FindMatchCounter: View {

    let secondaryColor: Color
    let backgroundColor: AnyShapeStyle
    let searchText: String
    let matchCount: Int
    let currentMatch: Int

    var body: some View {
        HStack {
            if !searchText.isEmpty {
                if matchCount > 0 {
                    matchCounterBadge
                } else {
                    noMatchesBadge
                }
            }
        }
        .frame(minWidth: 80)
    }

    private var matchCounterBadge: some View {
        HStack(spacing: 3) {
            Text("\(currentMatch)")
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(secondaryColor)
                .monospacedDigit()
            Text("/")
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(secondaryColor.opacity(0.8))
            Text("\(matchCount)")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(secondaryColor.opacity(0.9))
                .monospacedDigit()
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(backgroundColor)
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }

    private var noMatchesBadge: some View {
        Text("No matches")
            .font(.system(size: 11, weight: .medium))
            .foregroundStyle(secondaryColor)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(backgroundColor)
            .clipShape(RoundedRectangle(cornerRadius: 8))
    }
}
