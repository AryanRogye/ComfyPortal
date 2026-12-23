//
//  BrowserPanel.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/16/26.
//

import SwiftUI
import Defaults

struct DownloadPanelPositionPreferenceKey: PreferenceKey {
    static var defaultValue: CGRect = .zero

    static func reduce(
        value: inout CGRect,
        nextValue: () -> CGRect
    ) {
        value = nextValue()
    }
}

struct BrowserPanel: View {

    @Environment(\.colorScheme) private var colorScheme
    @Bindable var webDownloadManager: WebDownloadManager
    @Binding var downloadsPanelButton: CGPoint
    let target: WebViewModel
    let width: CGFloat
    let onClickOption: (PanelOptions) async -> Void

    @State private var isSelecting: Bool = false

    @Default(.enableLLMProvider)
    private var enableLLMProvider

    @Default(.llmProvider)
    private var llmProvider

    var iconColor: Color {
        return target.iconColor ?? .primary
    }

    private var newTabBackground: Color {
        target.isPrivate
        ? Constants.Theme(colorScheme).newTabPrivateBackground
        : Constants.Theme(colorScheme).newTabBackground
    }

    var backgroundColor: Color? {
        if target.isShowingNewTabPage {
            return newTabBackground
        }
        if let nsColor = target.dominantColorInPage {
            return Color(nsColor: nsColor)
        }
        return nil
    }

    var body: some View {
        VStack(spacing: 6) {
            BrowserPanelButton(iconColor: iconColor, background: backgroundColor, image: PanelOptions.notes.symbol, size: width) {
                select(.notes)
            }
            if enableLLMProvider, llmProvider != nil {
                BrowserPanelButton(iconColor: iconColor, background: backgroundColor, image: PanelOptions.llm.symbol, size: width) {
                    select(.llm)
                }
            }
            BrowserPanelButton(iconColor: iconColor, background: backgroundColor, image: PanelOptions.javascriptRunner.symbol, size: width) {
                select(.javascriptRunner)
            }
            BrowserPanelButton(iconColor: iconColor, background: backgroundColor, image: PanelOptions.taskManager.symbol, size: width) {
                select(.taskManager)
            }
            BrowserPanelButton(iconColor: iconColor, background: backgroundColor, image: PanelOptions.downloads.symbol, size: width) {
                select(.downloads)
            }
            .background {
                GeometryReader { geometry in
                    Color.clear
                        .preference(
                            key: DownloadPanelPositionPreferenceKey.self,
                            value: geometry.frame(in: .global)
                        )
                }
            }
            .onPreferenceChange(DownloadPanelPositionPreferenceKey.self) { frame in
                downloadsPanelButton = frame.origin
            }
        }
        .padding(.vertical, 8)
        .frame(width: width)
        .frame(maxHeight: .infinity, alignment: .top)
        .background {
            if let backgroundColor {
                backgroundColor
            } else {
                Color(nsColor: .windowBackgroundColor)
            }
        }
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

#Preview {
    BrowserPanel(
        webDownloadManager: WebDownloadManager(),
        downloadsPanelButton: .constant(.zero),
        target: .init(
            services: WebViewModelServices(
                networkFilteringService: NetworkFilteringService(),
                popupFilteringService: PopupFilteringService(),
                searchCoordinator: SearchCoordinator()
            ),
            profile: .init(id: UUID(), name: "Default", isDefault: true)
        ),
        width: 50
    ) { option in
    }
}
