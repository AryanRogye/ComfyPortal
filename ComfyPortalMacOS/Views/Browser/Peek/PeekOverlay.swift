//
//  PeekOverlay.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 12/11/26.
//

import SwiftUI

struct PeekOverlay: View {

    @Bindable var tabManager: TabManager
    @Bindable var passwordManager: PasswordManager
    @Bindable var webDownloadManager: WebDownloadManager
    @Bindable var blockStatsStore: BlockStatsStore
    let faviconService: FaviconService
    @Bindable var whatsNewManager: WhatsNewManager
    let onFinishDownload: (CGPoint, URL) -> Void
    @State private var tab: WebViewModel


    let shiftClickedUrl: URL
    let shiftClickedRect: CGRect
    let backgroundColor: Color
    /// Area under the tab bar, in the same coordinate space as this overlay.
    /// Pressing expand grows the peek into this rect so it reads as the real content.
    let browserContentRect: CGRect
    let onExpand: () -> Void
    let onClose: () -> Void

    init(
        peekConfig: PeekConfig,
        browserContentRect: CGRect,
        tabManager: TabManager,
        passwordManager: PasswordManager,
        webDownloadManager: WebDownloadManager,
        blockStatsStore: BlockStatsStore,
        faviconService: FaviconService,
        whatsNewManager: WhatsNewManager,
        onFinishDownload: @escaping (CGPoint, URL) -> Void,
        onExpand: @escaping () -> Void,
        onClose: @escaping () -> Void
    ) {
        self.shiftClickedUrl = peekConfig.shiftClickedUrl
        self.shiftClickedRect = peekConfig.shiftClickedRect
        self.backgroundColor = peekConfig.backgroundColor
        self.browserContentRect = browserContentRect
        self.onExpand = onExpand
        self.onClose = onClose
        self.onFinishDownload = onFinishDownload
        self._tab = .init(initialValue: .init(services: tabManager.services))
        self._tabManager = .init(tabManager)
        self._passwordManager = .init(passwordManager)
        self._webDownloadManager = .init(webDownloadManager)
        self._blockStatsStore = .init(blockStatsStore)
        self.faviconService = faviconService
        self._whatsNewManager = .init(whatsNewManager)

        _xOffset = .init(initialValue: shiftClickedRect.minX)
        _yOffset = .init(initialValue: shiftClickedRect.minY)
        _width   = .init(initialValue: shiftClickedRect.width)
        _height  = .init(initialValue: shiftClickedRect.height)
    }

    @State private var xOffset: CGFloat
    @State private var yOffset: CGFloat
    @State private var width: CGFloat
    @State private var height: CGFloat
    @State private var showControls: Bool = false
    @State private var cornerRadius: CGFloat = 22

    /// Start Offset X and Y
    private var startXOffset: CGFloat {
        shiftClickedRect.minX
    }
    private var startYOffset: CGFloat {
        shiftClickedRect.minY
    }

    /// Start Width and Height
    private var startWidth: CGFloat {
        shiftClickedRect.width
    }
    private var startHeight: CGFloat {
        shiftClickedRect.height
    }

    /// End Controls Offset Y
    private var controlsYOffset: CGFloat {
        topInset
    }

    /// End Offset X and Y
    private var endXOffset: CGFloat {
        leftInset
    }
    private var endYOffset: CGFloat {
        topInset
    }

    private let leftInset: CGFloat   = 50
    private let rightInset: CGFloat  = 50
    private let topInset: CGFloat    = 30
    private let bottomInset: CGFloat = 30

    var body: some View {
        GeometryReader { geo in

            let endWidth = geo.size.width - (leftInset + rightInset)
            let endHeight = geo.size.height - (topInset + bottomInset)

            let startControlsXOffset: CGFloat = endWidth - leftInset
            let endControlsXOffset: CGFloat = leftInset + endWidth

            BrowserContentView(
                tabManager: tabManager,
                passwordManager: passwordManager,
                webDownloadManager: webDownloadManager,
                blockStatsStore: blockStatsStore,
                tab: tab,
                faviconService: faviconService,
                whatsNewManager: whatsNewManager,
                onFinishDownload: onFinishDownload,
                didJustShiftClickOver: { _ in }
            )
            .zIndex(2)
            .background(backgroundColor, in: .rect(cornerRadius: cornerRadius))
            .clipShape(.rect(cornerRadius: cornerRadius))
            .frame(width: width, height: height)
            .offset(x: xOffset, y: yOffset)
            /// ZStack centers children by default; pin to top-left so the
            /// offset is measured from the same (0, 0) as the rect.
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .task {
                tab.loadURL(shiftClickedUrl)
                try? await Task.sleep(for: .seconds(0.1))
                withAnimation(.snappy(duration: 0.3), completionCriteria: .removed) {
                    xOffset = endXOffset
                    yOffset = endYOffset
                    width = endWidth
                    height = endHeight
                } completion: {
                    withAnimation(.snappy(duration: 0.25)) {
                        showControls = true
                    }
                }
            }

            if showControls {
                PeekControls(
                    dominantColorInPage: tab.dominantColorInPage,
                    iconColor: tab.iconColor,
                    rightInset: rightInset,
                    startControlsXOffset: startControlsXOffset,
                    endControlsXOffset: endControlsXOffset,
                    controlsYOffset: controlsYOffset,
                    onClosePeek: closePeek,
                    expandPeekIntoBrowserContent: expandPeekIntoBrowserContent
                )
            }
        }
    }

    /// Hides the controls, then grows the peek to fill `browserContentRect`
    /// with square corners so it looks like the page is now the tab's content.
    /// The peek stays there afterwards.
    private func expandPeekIntoBrowserContent() {
        withAnimation(.snappy(duration: 0.05), completionCriteria: .removed) {
            showControls = false
        } completion: {
            onExpand()
            withAnimation(.snappy(duration: 0.3)) {
                xOffset = browserContentRect.minX
                yOffset = browserContentRect.minY
                width = browserContentRect.width
                height = browserContentRect.height
                cornerRadius = 0
            }
        }
    }

    private func closePeek() {
        withAnimation(.snappy(duration: 0.05), completionCriteria: .removed) {
            showControls = false
        } completion: {
            withAnimation(.snappy(duration: 0.2), completionCriteria: .removed) {
                xOffset = startXOffset
                yOffset = startYOffset
                width = startWidth
                height = startHeight
            } completion: {
                onClose()
            }
        }
    }
}

private struct PeekControls: View {

    let dominantColorInPage: NSColor?
    let iconColor: Color?
    let rightInset: CGFloat
    let startControlsXOffset: CGFloat
    let endControlsXOffset: CGFloat
    let controlsYOffset: CGFloat

    let onClosePeek: () -> Void
    let expandPeekIntoBrowserContent: () -> Void

    private var backgroundColor: Color {
        if let dominantColorInPage {
            return Color(nsColor: dominantColorInPage)
        }
        return .white
    }

    private var accentColor: Color {
        iconColor ?? .black
    }

    private var size: CGFloat {
        (rightInset * 0.75) * 0.75
    }

    var body: some View {
        Rectangle()
            .fill(.clear)
            .overlay {
                VStack(alignment: .center) {


                    /// close peek
                    circleLabel(systemName: "xmark") {
                        onClosePeek()
                    }

                    /// Expand
                    circleLabel(systemName: "arrow.up.left.and.arrow.down.right") {
                        expandPeekIntoBrowserContent()
                    }
                    /// split with current tab
                    circleLabel(systemName: "square.split.2x1") {
                        expandPeekIntoBrowserContent()
                    }
                }
            }
            .zIndex(1)
            .frame(width: rightInset * 0.75, height: 100)
            .offset(x: endControlsXOffset, y: controlsYOffset)
            .transition(
                .offset(
                    x: startControlsXOffset - endControlsXOffset
                )
                .combined(with: .opacity)
            )
            .frame(
                maxWidth: .infinity,
                maxHeight: .infinity,
                alignment: .topLeading
            )
    }

    private func circleLabel(systemName: String, action: @escaping () -> Void) -> some View {
        Button {
            action()
        } label: {
            Circle()
                .fill(backgroundColor)
                .frame(width: size, height: size)
                .overlay {
                    Image(systemName: systemName)
                        .font(.system(size: 14))
                        .fontWeight(.bold)
                        .foregroundStyle(accentColor)
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

#Preview {
    PeekControls(
        dominantColorInPage: .white,
        iconColor: .black,
        rightInset: 50,
        startControlsXOffset: 120,
        endControlsXOffset: 120,
        controlsYOffset: 100,
        onClosePeek: {},
        expandPeekIntoBrowserContent: {}
    )
}
