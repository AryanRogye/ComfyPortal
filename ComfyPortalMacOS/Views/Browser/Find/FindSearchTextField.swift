import SwiftUI

struct FindSearchTextField: View {
    @Binding var searchText: String
    @FocusState.Binding var isFocused: Bool

    let secondaryColor: Color
    let matchCount: Int
    let onSearchTextChange: (String) -> Void
    let onSubmit: () -> Void
    let onEscape: () -> Void
    let onPreviousMatch: () -> Void
    let onNextMatch: () -> Void

    var body: some View {
        TextField(
            "Find in page",
            text: $searchText,
            prompt: Text("Find in page").foregroundStyle(secondaryColor.opacity(0.5))
        )
        .textFieldStyle(.plain)
        .font(.system(size: 14, weight: .medium))
        .frame(width: 200)
        .padding(.horizontal, 8)
        .padding(.vertical, 8)
        .background(.black)
        .foregroundStyle(.white)
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .overlay {
            RoundedRectangle(
                cornerRadius: 8,
                style: .continuous
            )
            .stroke(
                secondaryColor.opacity(
                    isFocused ? 0.3 : 0.2
                ),
                lineWidth: 1
            )
        }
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
}
