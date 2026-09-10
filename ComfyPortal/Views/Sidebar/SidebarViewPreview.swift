#if DEBUG

import SwiftUI

@MainActor
private struct SidebarViewPreview: View {
    @State private var showIntelligence = false
    @State private var showSidebar = false
    @State private var tabManager = SidebarPreviewData.makeTabManager()
    @State private var faviconService = FaviconService()
    @State private var passkeyService = PasskeyService()

    var body: some View {
        SidebarView(
            showSidebar: $showSidebar,
            showIntelligence: $showIntelligence,
            tabManager: tabManager,
            faviconService: faviconService,
            isReorderingEnabled: false
        )
        .environment(passkeyService)
        .frame(height: 844)
        .preferredColorScheme(.dark)
    }
}

@MainActor
private enum SidebarPreviewData {
    static func makeTabManager() -> TabManager {

        let services: WebViewModelServices = .init(
            networkFilteringService: NetworkFilteringService(),
            popupFilteringService: PopupFilteringService(),
            searchCoordinator: SearchCoordinator()
        )

        let hulu = makePinnedTab(
            title: "Hulu — Continue Watching",
            url: "https://www.hulu.com",
            services: services
        )
        let youtube = makePinnedTab(
            title: "YouTube",
            url: "https://www.youtube.com",
            services: services
        )
        let appleDeveloper = makePinnedTab(
            title: "Apple Developer Documentation",
            url: "https://developer.apple.com/documentation",
            services: services
        )
        let swiftForums = makePinnedTab(
            title: "Swift Forums",
            url: "https://forums.swift.org",
            services: services
        )
        let github = makePinnedTab(
            title: "GitHub",
            url: "https://github.com",
            services: services
        )
        let privateTab = makeRegularTab(
            title: "Private Browsing",
            isPrivate: true,
            services: services
        )
        let searchTab = makeRegularTab(
            title: "Search the web",
            services: services
        )

        return TabManager(
            previewPinnedTabs: [github],
            previewTabs: [privateTab, searchTab],
            previewTabGroups: [
                TabGroup(name: "Entertainment", tabs: [hulu, youtube]),
                TabGroup(name: "Developer", tabs: [appleDeveloper, swiftForums])
            ],
            activeTabID: hulu.id
        )
    }

    private static func makePinnedTab(
        title: String,
        url urlString: String,
        services: WebViewModelServices
    ) -> PinnedTab {
        guard let url = URL(string: urlString) else {
            preconditionFailure("Invalid preview URL: \(urlString)")
        }

        let viewModel = WebViewModel(
            pageTitle: title,
            services: services
        )
        return PinnedTab(
            previewURL: url,
            webViewModel: viewModel
        )
    }

    private static func makeRegularTab(
        title: String,
        isPrivate: Bool = false,
        services: WebViewModelServices
    ) -> RegularTab {
        RegularTab(
            vm: WebViewModel(
                pageTitle: title,
                isPrivate: isPrivate,
                services: services
            )
        )
    }
}

private extension PinnedTab {
    init(previewURL: URL, webViewModel: WebViewModel) {
        initialUrl = previewURL
        initialPageTitle = webViewModel.pageTitle
        self.webViewModel = webViewModel
    }
}

#Preview("Populated Sidebar", traits: .sizeThatFitsLayout) {
    SidebarViewPreview()
}

#endif
