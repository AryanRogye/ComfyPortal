//
//  SearchSuggestionRow.swift
//  ComfyBrowser
//
//  Created by Aryan Rogye on 5/16/26.
//

import SwiftUI
import SearchAutoComplete

/// Renders one omnibar suggestion row.
///
/// This view is intentionally dumb: it does not decide what selecting a row
/// means. It only renders the `SearchSuggestion` value.
///
/// Example:
///     `.openTab` rows show a window icon, `.history` rows show a clock icon.
struct SearchSuggestionRow: View {
    
    @Bindable var vm: SearchSuggestionRowViewModel

    private var foregroundStlye: Color {
        vm.foregroundStlye
    }
    private var secondaryStyle: Color {
        vm.secondaryStyle
    }

    var body: some View {
        HStack(spacing: 12) {
            icon
                .frame(width: 20)
            
            VStack(alignment: .leading, spacing: 2) {
                Text(vm.suggestion.title)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(foregroundStlye)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                
                if let subtitle = vm.suggestion.subtitle {
                    Text(subtitle)
                        .font(.system(size: 12))
                        .foregroundStyle(secondaryStyle)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
            }
            
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background {
            if vm.isHighlighted || vm.isHovering {
                RoundedRectangle(cornerRadius: 8)
                    .fill(vm.isHighlighted ? Color.accentColor.opacity(0.16) : Color.black.opacity(0.08))
            }
        }
        .contentShape(Rectangle())
    }
    
    @ViewBuilder
    private var icon: some View {
        if let icon = vm.faviconService.favicon(for: vm.suggestion.url, declaredAt: nil) {
            Image(nsImage: icon)
                .resizable()
                .frame(width: 16, height: 16)
                .clipShape(RoundedRectangle(cornerRadius: 6))
        } else {
            Image(systemName: systemImage)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(secondaryStyle)
        }
    }
    
    private var systemImage: String {
        switch vm.suggestion.kind {
        case .openTab:
            return "macwindow"
        case .history:
            return "clock.arrow.circlepath"
        case .search:
            return "magnifyingglass"
        case .calculator:
            return "plus.forwardslash.minus"
        case .timeZone:
            return "clock"
        }
    }
}

#Preview {
    VStack {
        SearchSuggestionRow(
            vm: SearchSuggestionRowViewModel(
                faviconService: FaviconService(),
                suggestion: SearchSuggestion(
                    id: "preview",
                    title: "ComfyBrowser",
                    kind: .history,
                    subtitle: "github.com/AryanRogye/ComfyBrowser",
                    url: URL(string: "https://github.com/AryanRogye/ComfyBrowser"),
                    score: 1
                ),
                foregroundStlye: .black,
                secondaryStyle: .gray
            ),
        )
    }
    .padding()
    .frame(width: 420)
}
