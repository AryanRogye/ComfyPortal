import SwiftUI

struct FindSearchTextField: View {

    @Binding var searchText: String
    @FocusState.Binding var isFocused: Bool
    let secondaryColor: Color
    let currentMatch: Int
    let matchCount: Int
    let onSearchTextChange: (String) -> Void
    let onSubmit: () -> Void
    let onEscape: () -> Void
    let onPreviousMatch: () -> Void
    let onNextMatch: () -> Void

    var body: some View {
        HStack {
            textfield

            if !searchText.isEmpty {
                if matchCount > 0 {
                    matchCounterBadge
                } else {
                    noMatchesBadge
                }
            }
        }
    }

    private var textfield: some View {
        TextField(
            "Find in page",
            text: $searchText,
            prompt: Text("Find in page").foregroundStyle(secondaryColor.opacity(0.5))
        )
        .textFieldStyle(.plain)
        .font(.system(size: 14, weight: .medium))
        .frame(maxHeight: .infinity)
        .padding(.horizontal, 8)
        .foregroundStyle(.primary)
        .focused($isFocused)
        .onChange(of: searchText) { _, newValue in
            onSearchTextChange(newValue)
        }
        .onSubmit(onSubmit)
        .onExitCommand(perform: onEscape)
        .onKeyPress(.upArrow) {
            if !searchText.isEmpty, matchCount > 0 {
                onPreviousMatch()
            }
            return .handled
        }
        .onKeyPress(.downArrow) {
            if !searchText.isEmpty, matchCount > 0 {
                onNextMatch()
            }
            return .handled
        }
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
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }

    private var noMatchesBadge: some View {
        Text("No matches")
            .font(.system(size: 9, weight: .medium))
            .foregroundStyle(secondaryColor)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .clipShape(RoundedRectangle(cornerRadius: 8))
    }
}
