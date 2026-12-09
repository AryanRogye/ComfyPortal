//
//  SearchPage.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 12/8/26.
//

import SwiftUI
import Defaults

/// Search engine picker with a pretend address bar that types a query
/// and shows where that engine would take you.
struct SearchPage: View {
    @Environment(OnboardingModel.self) private var model

    var body: some View {
        OnboardingPageLayout(
            step: .search,
            eyebrow: "Search",
            title: "Search your way",
            message: "Type in the address bar or on the New Tab page and ComfyPortal searches with the engine you pick here. Change it later in Settings → General."
        ) {
            DemoPanel {
                VStack(spacing: 20) {
                    EnginePicker()
                    TypingAddressBar()
                }
            }
        }
    }
}

/// Glass chips, one per engine. Neighboring chips melt together on hover.
private struct EnginePicker: View {
    @Environment(OnboardingModel.self) private var model
    @Namespace private var glassNamespace

    @Default(.searchEngine)
    private var searchEngine


    var body: some View {
        VersionedGlassEffectContainer(spacing: 8) {
            HStack(spacing: 8) {
                ForEach(SearchEngine.allCases, id: \.self) { engine in
                    let isSelected = searchEngine == engine
                    Button {
                        withAnimation(.spring(duration: 0.45, bounce: 0.25)) {
                            searchEngine = engine
                            postSearchEngineDidChange()
                        }
                    } label: {
                        Label(engine.rawValue, systemImage: engine.symbolName)
                            .font(.system(size: 12, weight: isSelected ? .semibold : .medium))
                            .foregroundStyle(isSelected ? .white : .primary)
                            .lineLimit(1)
                            .fixedSize()
                            .padding(.horizontal, 11)
                            .padding(.vertical, 8)
                            .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .searchGlassEffect(
                        engine: engine,
                        isSelected: isSelected,
                        glassNamespace: glassNamespace
                    )
                }
            }
        }
    }

    /// - Tag: settingsView_searchEngineDidChange_ns
    private func postSearchEngineDidChange() {
        NotificationCenter.default.post(
            name: WebViewModel.searchEngineDidChange,
            object: self
        )
    }

}

/// Types "comfy browser" into a fake address bar, then reveals the search URL.
/// Restarts whenever the engine changes.
private struct TypingAddressBar: View {

    @Default(.searchEngine)
    private var engine

    @State private var typedText = ""
    @State private var showsResult = false
    @State private var caretVisible = true

    private let query = "comfy browser"

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.secondary)
                HStack(spacing: 1) {
                    Text(typedText.isEmpty ? " " : typedText)
                        .font(.system(size: 16))
                    RoundedRectangle(cornerRadius: 1)
                        .fill(Color.comfyBlue)
                        .frame(width: 2, height: 18)
                        .opacity(caretVisible ? 1 : 0)
                }
                Spacer()
                Text("⏎")
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(.primary.opacity(0.07), in: .rect(cornerRadius: 5))
                    .opacity(typedText == query ? 1 : 0.3)
            }
            .padding(.horizontal, 16)
            .frame(height: 46)
            .glassCapsule()

            HStack(spacing: 10) {
                Image(systemName: engine.symbolName)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 26, height: 26)
                    .background(engine.tint.gradient, in: .rect(cornerRadius: 7))
                VStack(alignment: .leading, spacing: 2) {
                    Text("Searching \(engine.rawValue)")
                        .font(.system(size: 12, weight: .semibold))
                    Text(engine.displaySearchURL(for: query))
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 6)
            .opacity(showsResult ? 1 : 0)
            .blur(radius: showsResult ? 0 : 6)
            .offset(y: showsResult ? 0 : -6)
        }
        .task(id: engine) {
            await typeQuery()
        }
        .task {
            // Caret blink.
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(0.53))
                caretVisible.toggle()
            }
        }
    }

    private func typeQuery() async {
        withAnimation(.easeOut(duration: 0.2)) { showsResult = false }
        typedText = ""
        try? await Task.sleep(for: .seconds(0.35))
        for character in query {
            guard !Task.isCancelled else { return }
            typedText.append(character)
            caretVisible = true
            // Slightly uneven, like a person typing.
            try? await Task.sleep(for: .milliseconds(Int.random(in: 45...110)))
        }
        try? await Task.sleep(for: .seconds(0.3))
        guard !Task.isCancelled else { return }
        withAnimation(.spring(duration: 0.5, bounce: 0.25)) { showsResult = true }
    }
}

private extension SearchEngine {

    var id: String { rawValue }

    var tint: Color {
        switch self {
        case .google: Color(red: 0.26, green: 0.52, blue: 0.96)
        case .duckDuckGo: Color(red: 0.87, green: 0.35, blue: 0.20)
        case .braveSearch: Color(red: 0.98, green: 0.33, blue: 0.13)
        case .yandex: Color(red: 0.99, green: 0.24, blue: 0.20)
        }
    }

    func displaySearchURL(for query: String) -> String {
        let encoded = query.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? query
        switch self {
        case .google: return "google.com/search?q=\(encoded)"
        case .duckDuckGo: return "duckduckgo.com/?q=\(encoded)"
        case .braveSearch: return "search.brave.com/search?q=\(encoded)"
        case .yandex: return "yandex.com/search/text=\(encoded)"
        }
    }
}

private extension View {
    @ViewBuilder
    func searchGlassEffect(engine: SearchEngine, isSelected: Bool, glassNamespace: Namespace.ID) -> some View {
        if #available(macOS 26.0, *) {
            glassEffect(
                isSelected ? .regular.tint(engine.tint).interactive() : .regular.interactive(),
                in: .capsule
            )
            .glassEffectID(engine.id, in: glassNamespace)
        } else {

        }
    }
}
