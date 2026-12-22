//
//  ExtraBrowserFeaturesPopover.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 12/22/26.
//

import SwiftUI
import Defaults

struct ExtraBrowserFeaturesPopover: View {

    let onClickOption: (PanelOptions) async -> Void
    @State private var isSelecting: Bool = false

    @Default(.enableLLMProvider)
    private var enableLLMProvider

    @Default(.llmProvider)
    private var llmProvider

    var body: some View {
        ScrollView {
            LazyVGrid(columns: Array(repeating: GridItem(.fixed(110)), count: 3), spacing: 24) {
                IconTile(title: "Notes") {
                    NotesIcon(isHovered: $0)
                } action: {
                    select(.notes)
                }

                if enableLLMProvider, llmProvider != nil {
                    IconTile(title: "AI Chat") {
                        AIChatIcon(isHovered: $0)
                    } action: {
                        select(.llm)
                    }
                }

                IconTile(title: "JS Runner") {
                    JavaScriptRunnerIcon(isHovered: $0)
                } action: {
                    select(.javascriptRunner)
                }
                IconTile(title: "Profiler") {
                    ProfilerIcon(isHovered: $0)
                } action: {
                    select(.taskManager)
                }
                IconTile(title: "Downloads") {
                    DownloadsIcon(isHovered: $0)
                } action: {
                    select(.downloads)
                }
            }
            .padding(16)
        }
        .frame(width: 430, height: 360)
    }

    private func select(_ option: PanelOptions) {
        if isSelecting { return }
        Task {
            isSelecting = true
            defer { isSelecting = false }
            await onClickOption(option)
        }
    }
}
