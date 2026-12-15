//
//  SearchSuggestionsList.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 9/10/26.
//

import SwiftUI
import SearchAutoComplete

struct SearchSuggestionsList: View {

    let searchSuggestions: [SearchSuggestion]
    let faviconService: FaviconService
    let onSearch: (SearchSuggestion) -> Void

    var body: some View {
        ScrollView {
            VStack {
                ForEach(searchSuggestions) { suggestion in
                    Button(action: { onSearch(suggestion) }) {
                        SearchSuggestionRow(suggestion: suggestion, faviconService: faviconService)
                    }
                    .buttonStyle(.plain)
                }
            }
            .frame(maxHeight: .infinity)
        }
        .scrollDismissesKeyboard(.immediately)
    }
}

struct SearchSuggestionRow: View {

    let suggestion: SearchSuggestion
    let faviconService: FaviconService

    var body: some View {
        HStack(spacing: 12) {
            icon
                .frame(width: 20)

            VStack(alignment: .leading, spacing: 2) {
                Text(suggestion.title)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)

                if let subtitle = suggestion.subtitle {
                    Text(subtitle)
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
            }

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .contentShape(Rectangle())
    }

    @ViewBuilder
    private var icon: some View {
        if let icon = faviconService.favicon(for: suggestion.url, declaredAt: nil) {
            Image(uiImage: icon)
                .resizable()
                .frame(width: 16, height: 16)
                .clipShape(RoundedRectangle(cornerRadius: 6))
        } else {
            Image(systemName: systemImage)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(.secondary)
        }
    }

    private var systemImage: String {
        switch suggestion.kind {
        case .openTab:
            return "macwindow"
        case .history:
            return "clock.arrow.circlepath"
        case .search:
            return "magnifyingglass"
        case .calculator:
            return "calculator"
        case .timeZone:
            return "clock"
        }
    }
}
