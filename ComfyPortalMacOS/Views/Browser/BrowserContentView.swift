//
//  BrowserContentView.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 9/29/26.
//

import SwiftUI

struct BrowserContentView: View {
    @Bindable var tabManager: TabManager
    @Bindable var comfyPortalVM: ComfyPortalViewModel
    @Bindable var passwordManager: PasswordManager
    @Bindable var webDownloadManager: WebDownloadManager
    @Bindable var blockStatsStore: BlockStatsStore
    @Bindable var tab: WebViewModel
    let faviconService: FaviconService
    @Bindable var whatsNewManager: WhatsNewManager
    let onFinishDownload: (CGPoint, URL) -> Void
    let didJustShiftClickOver: (PeekConfig) -> Void

    var body: some View {
        ZStack {
            if tab.isShowingNewTabPage {
                newTabView
            } else if tab.isShowingWhatsNewPage {
                WhatsNewView(whatsNewManager: whatsNewManager)
            } else {
                webView
            }

            /// Has to come after the WebView so it sits on top of the page
            if tab.isReaderActive, tab.isReaderAvailable, tab.readerBlocks.isEmpty == false {
                readerView
            }

            VStack(spacing: 0) {
                loadingProgress
                Spacer()
            }

            if tab.showError {
                errorBanner
                    .transition(.move(edge: .top).combined(with: .opacity))
            }

            if let suggestion = passwordManager.fillSuggestion,
               suggestion.webViewID == tab.id,
               let webView = tab.webView
            {
                PasswordFillPicker(suggestion: suggestion) { credential in
                    Task {
                        await passwordManager.fill(credential, from: suggestion, in: webView)
                    }
                } onDismiss: {
                    passwordManager.dismissFillSuggestion(for: tab.id)
                }
            }
        }
        .onDisappear {
            passwordManager.dismissFillSuggestion(for: tab.id)
        }
    }

    // MARK: - New Tab View
    private var newTabView: some View {
        NewTabPageView(
            tabManager: tabManager,
            comfyPortalVM: comfyPortalVM,
            tab: tab,
            faviconService: faviconService
        )
        .id(tab.id)
    }

    // MARK: - Web View
    private var webView: some View {
        WebView(
            tabManager: tabManager,
            passwordManager: passwordManager,
            webDownloadManager: webDownloadManager,
            blockStatsStore: blockStatsStore,
            viewModel: tab,
            onFocus: { [weak tab] value in
                tab?.isWebViewFocused = value
            },
            onFinishDownload: { point, url in
                onFinishDownload(point, url)
            },
            onOpenUrl: { configuration in
                return tabManager.addTab(isPrivate: tab.isPrivate, switchTo: true, withConfiguration: configuration)?.webView
            },
            didJustNavigateTo: { url, title in
                tabManager.services.searchCoordinator.recordHistoryVisit(
                    url: url, title: title, isPrivate: tab.isPrivate
                )
            },
            didJustShiftClickOver: { config in
                didJustShiftClickOver(config)
            },
            returnToOriginalTabFromPictureInPicture: { [weak tab] in
                guard let tab else { return }
                tabManager.switchTo(vm: tab)
            }
        )
        .id(tab.id)
    }

    // MARK: - Reader View
    private var readerView: some View {
        ReaderView(
            title: tab.readerTitle,
            byline: tab.readerByline,
            blocks: tab.readerBlocks,
            onOpenLink: { url in
                tabManager.addTab(isPrivate: tab.isPrivate, switchTo: true, loadingUrl: url)
            }
        )
    }

    @ViewBuilder
    private var loadingProgress: some View {
        if tab.isLoading {
            GeometryReader { geo in
                Capsule()
                    .fill(.green)
                    .frame(
                        width: geo.size.width * tab.estimatedProgress,
                        height: 3
                    )
                    .animation(
                        .easeInOut(duration: 0.25),
                        value: tab.estimatedProgress
                    )
            }
            .frame(height: 3)
        }
    }

    private var errorBanner: some View {
        Button {
            tab.reload(source: .retryButton)
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(.yellow)

                Text(
                    tab.errorMessage.isEmpty
                        ? "Failed to load page"
                        : tab.errorMessage
                )
                .font(.system(size: 13, weight: .medium))
                .lineLimit(2)
                .minimumScaleFactor(0.8)

                Spacer()

                Text("Retry")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(.green)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(
                .ultraThinMaterial,
                in: RoundedRectangle(cornerRadius: 12)
            )
            .padding(.horizontal, 12)
            .padding(.top, 56)
        }
        .buttonStyle(.plain)
    }
}
