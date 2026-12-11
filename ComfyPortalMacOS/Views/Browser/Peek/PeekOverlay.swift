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
    let onClose: () -> Void

    init(
        peekConfig: PeekConfig,
        tabManager: TabManager,
        passwordManager: PasswordManager,
        webDownloadManager: WebDownloadManager,
        blockStatsStore: BlockStatsStore,
        faviconService: FaviconService,
        whatsNewManager: WhatsNewManager,
        onFinishDownload: @escaping (CGPoint, URL) -> Void,
        onClose: @escaping () -> Void
    ) {
        self.shiftClickedUrl = peekConfig.shiftClickedUrl
        self.shiftClickedRect = peekConfig.shiftClickedRect
        self.backgroundColor = peekConfig.backgroundColor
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
            .background(backgroundColor, in: .rect(cornerRadius: 22))
            .clipShape(.rect(cornerRadius: 22))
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
                Rectangle()
                    .fill(.clear)
                    .overlay {
                        VStack(alignment: .center) {
                            /// close peek
                            Image(systemName: "xmark")
                            /// Expand
                            Image(systemName: "arrow.up.left.and.arrow.down.right")
                            /// split with current tab
                            Image(systemName: "square.split.2x1")
                        }
                    }
                    .zIndex(1)
                    .frame(width: rightInset * 0.75, height: 100)
                    .onTapGesture {
                        closePeek()
                    }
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
