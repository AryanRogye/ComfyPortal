//
//  WebViewViews.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/29/26.
//

import SwiftUI
import WebKit

struct WebViewViews: View {
    let faviconService: FaviconService
    let tabs: [any Tab]
    let activeTab: any Tab
    @Binding var isShowingAllTabs: Bool
    let onCloseTab: (WebViewModel) -> Void
    let onSelectTab: (WebViewModel) -> Void

    @State private var shouldShowContent: Bool = true

    var body: some View {
        ZStack {
            GeometryReader { geometry in
                let browserSize = CGSize(
                    width: geometry.size.width,
                    height: max(1, geometry.size.height - 70)
                )

                AllTabViewContainer(tabs: tabs, selectedTab: activeTab, isShowingAllTabs: $isShowingAllTabs) {
                    BrowserContentView(
                        tab: activeTab.webViewModel,
                        showAdvancedVideo: false
                    )
                } onTap: { tab in
                    self.onSelectTab(tab)
                }
                .frame(width: browserSize.width, height: browserSize.height)
            }
        }
    }
}

struct AllTabViewContainer<Content: View>: UIViewRepresentable {

    let tabs: [any Tab]
    let selectedTab: any Tab
    @Binding var isShowingAllTabs: Bool
    @ViewBuilder var content: () -> Content
    let onTap: (WebViewModel) -> Void

    func makeUIView(context: Context) -> AllTabView<Content> {
        let v = AllTabView(
            tabs: tabs,
            selectedTab: selectedTab,
            isShowingAllTabs: isShowingAllTabs,
            content: content,
            onTap: onTap
        )
        return v
    }

    func updateUIView(_ uiView: AllTabView<Content>, context: Context) {
        uiView.updateContent(content())
        uiView.update(tabs, selectedTab: selectedTab)
        uiView.setNeedsLayout()
        if isShowingAllTabs {
            uiView.animateSmaller()
        }
    }
}

final class AllTabView<Content: View>: UIView {
    var tabs: [any Tab]
    var selectedTab: any Tab
    var isShowingAllTabs: Bool
    private let host: UIHostingController<Content>

    let onTap: (WebViewModel) -> Void

    // MARK: - Update Properties
    private var cardsDidGetChanged: Bool = false
    private var boundsSetTo: CGRect? = nil
    private var lastSelected: UUID? = nil

    var didChange: Bool {
        cardsDidGetChanged || boundsSetTo != bounds || lastSelected != selectedTab.id
    }

    // MARK: - View Properties
    private var cardViews: [UUID: TabView] = [:]

    init(
        tabs: [any Tab],
        selectedTab: any Tab,
        isShowingAllTabs: Bool,
        @ViewBuilder content: () -> Content,
        onTap: @escaping (WebViewModel) -> Void
    ) {
        self.tabs = tabs
        self.selectedTab = selectedTab
        self.isShowingAllTabs = isShowingAllTabs
        self.onTap = onTap

        host = UIHostingController(rootView: content())
        super.init(frame: .zero)

        host.view.frame = bounds
        host.view.layer.zPosition = 2
        host.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        addSubview(host.view)
    }
    
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    let leftInset: CGFloat = 10
    let rightInset: CGFloat = 10
    let topInset: CGFloat = 10
    let bottomInset: CGFloat = 10
    let rowSpacing: CGFloat = 20

    var cardWidth: CGFloat {
        (bounds.width / 2) - (leftInset + rightInset)
    }

    var leftCardX: CGFloat {
        leftInset
    }

    var rightCardX: CGFloat {
        (bounds.width / 2) + leftInset
    }

    public func animateSmaller() {
        /// first we'll ask all the views to draw
        drawCards()
        layoutIfNeeded()
        for view in cardViews.values {
            view.layoutIfNeeded()
            view.updateImageView()
        }

        /// now we'll hide the host
        host.view.isHidden = true

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            for (index, tab) in self.tabs.enumerated() {
                guard let view = self.cardViews[tab.id] else { continue }
                view.isHidden = false
                if tab.id == self.selectedTab.id {
                    UIView.animate(withDuration: 0.3) {
                        view.frame = self.frame(for: index)
                    }
                }
            }
        }
    }

    public func animateBigger(_ tab: any Tab) {
        /// we'll get the view of the card view
        guard let view = self.cardViews[tab.id] else { return }

        /// set the frame of the selected to the bounds so it expands up
        UIView.animate(withDuration: 0.3) {
            view.frame = self.bounds
        }
        /// Once is done animating
        completion: { isFinished in
            guard isFinished else { return }

            /// mark it as tapped so that the SwiftUI View can set the new view
            self.onTap(tab.webViewModel)

            /// set the content to non hidden anymore, the SwiftUI View should already have
            /// set its content
            self.host.view.isHidden = false

            for (index, tab) in self.tabs.enumerated() {
                guard let view = self.cardViews[tab.id] else { continue }
                if tab.id != self.selectedTab.id {
                    view.isHidden = true
                    view.frame = self.frame(for: index)
                } else {
                    view.frame = self.bounds
                }
            }
        }
    }

    // MARK: - Drawing
    private func drawCards() {

        guard didChange else { return }

        for view in cardViews.values {
            view.removeFromSuperview()
        }

        cardViews.removeAll()

        for (index, tab) in tabs.enumerated() {

            let view = TabView(tab: tab) {
                self.animateBigger(tab)
            }
            view.layer.zPosition = 1

            if tab.id != selectedTab.id {
                view.isHidden = true
                view.frame = frame(for: index)
            } else {
                view.frame = bounds
            }

            insertSubview(view, belowSubview: host.view)
            cardViews[tab.id] = view
        }

        self.cardsDidGetChanged = false
        self.boundsSetTo = bounds
        self.lastSelected = selectedTab.id
        bringSubviewToFront(host.view)
    }

    // MARK: - Update
    override func layoutSubviews() {
        super.layoutSubviews()
        drawCards()
    }
    func updateContent(_ content: Content) {
        self.host.rootView = content
    }

    func update(_ tabs: [any Tab], selectedTab: any Tab) {
        if !self.tabs.elementsEqual(tabs, by: { $0.id == $1.id }) {
            cardsDidGetChanged = true
        }

        self.tabs = tabs
        self.selectedTab = selectedTab

        for view in cardViews.values {
            view.updateImageView()
        }
    }

    // MARK: - Helpers
    private func frame(for index: Int) -> CGRect {
        let x = index % 2 == 0 ? leftCardX : rightCardX
        let y = topInset + CGFloat(index / 2) * (cardWidth + rowSpacing)

        return .init(
            x: x,
            y: y,
            width: cardWidth,
            height: cardWidth,
        )
    }
}

final class TabView: UIView {
    let tab: any Tab
    let onTap: () -> Void
    var imageView: UIImageView?

    init(tab: any Tab, onTap: @escaping () -> Void) {
        self.tab = tab
        self.onTap = onTap
        super.init(frame: .zero)
        clipsToBounds = true

        backgroundColor = .yellow
        layer.cornerRadius = 10
        layer.borderWidth = 1
        layer.borderColor = UIColor.black.cgColor

        let touchDown = UITapGestureRecognizer(
            target: self,
            action: #selector(handleTap)
        )
        touchDown.cancelsTouchesInView = false
        addGestureRecognizer(touchDown)

        let iv = UIImageView(frame: bounds)
        iv.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        iv.contentMode = .scaleAspectFill
        addSubview(iv)
        imageView = iv

        updateImageView()
    }

    public func updateImageView() {
        Task {
            var image: UIImage? = nil
            if let i = self.tab.webViewModel.lastImage {
                image = i
            } else if let i = await self.tab.webViewModel.getScreenshot() {
                image = i
            }
            guard let image else { return }
            layer.backgroundColor = UIColor.clear.cgColor
            imageView?.image = image
        }
    }

    @MainActor
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    @objc private func handleTap() {
        onTap()
    }
}

//struct AllTabViewContainer<Content: View>: View {
//
//    let tabs: [any Tab]
//    let selectedTab: any Tab
//    @Binding var isShowingAllTabs: Bool
//    @ViewBuilder var content: Content
//    let onTap: (WebViewModel) -> Void
//
//    let columns = [
//        GridItem(.flexible()),
//        GridItem(.flexible())
//    ]
//
//    @Namespace private var nm
//
//    @State private var tabImages: [UUID: UIImage] = [:]
//    /// Every cell's frame, so the content can grow out of whichever cell is selected right now.
//    /// `onGeometryChange` only fires when a frame changes, so storing only the
//    /// selected cell's frame would go stale when you tap a different cell.
//    @State private var cellFrames: [UUID: CGRect] = [:]
//
//    /// The tab whose cell image is growing to full screen after a tap
//    @State private var expandingTab: WebViewModel? = nil
//    @State private var isExpandingCardFullSize = false
//
//    var body: some View {
//        GeometryReader { geo in
//            let cellWidth = (geo.size.width - 48) / 2
//            let cellHeight = geo.size.width / 2
//            let scale = cellWidth / geo.size.width
//            let selectedCellFrame = cellFrames[selectedTab.id] ?? .zero
//
//            ZStack {
//                ScrollView {
//                    LazyVGrid(columns: columns, spacing: 16) {
//                        ForEach(tabs.map(\.webViewModel), id: \.id) { tab in
//                            Group {
//                                if let image = tabImages[tab.id] {
//                                    Image(uiImage: image)
//                                        .resizable()
//                                        .scaledToFill()
//                                } else {
//                                    Rectangle().fill(.white)
//                                }
//                            }
//                            .frame(width: cellWidth, height: cellHeight)
//                            .clipped()
//                            .contentShape(Rectangle())
//                            .onGeometryChange(for: CGRect.self) { proxy in
//                                proxy.frame(in: .named("tab-container"))
//                            } action: { frame in
//                                cellFrames[tab.id] = frame
//                            }
//                            .onTapGesture {
//                                expandCard(tab)
//                            }
//                        }
//                    }
//                    .padding()
//                }
//                .opacity(isShowingAllTabs ? 1 : 0)
//                .allowsHitTesting(isShowingAllTabs)
//
//                content
//                    .frame(width: geo.size.width, height: geo.size.height)
//                    .scaleEffect(isShowingAllTabs ? scale : 1)
//                    .frame(
//                        width: isShowingAllTabs ? cellWidth : geo.size.width,
//                        height: isShowingAllTabs ? cellHeight : geo.size.height
//                    )
//                    .clipped()
//                    .position(
//                        x: isShowingAllTabs && selectedCellFrame != .zero ? selectedCellFrame.midX : geo.size.width / 2,
//                        y: isShowingAllTabs && selectedCellFrame != .zero ? selectedCellFrame.midY : geo.size.height / 2
//                    )
//                    .opacity(isShowingAllTabs ? 0 : 1)
//                    .allowsHitTesting(!isShowingAllTabs)
//
//                /// The tapped cell's image, growing from the cell to full screen.
//                /// The real web view can't do this itself, it's rebuilt on tab switch and starts blank.
//                if let expandingTab {
//                    let cellFrame = cellFrames[expandingTab.id] ?? .zero
//
//                    Group {
//                        if let image = tabImages[expandingTab.id] {
//                            Image(uiImage: image)
//                                .resizable()
//                                .scaledToFill()
//                        } else {
//                            Rectangle().fill(.white)
//                        }
//                    }
//                    .frame(
//                        width: isExpandingCardFullSize ? geo.size.width : cellWidth,
//                        height: isExpandingCardFullSize ? geo.size.height : cellHeight
//                    )
//                    .clipped()
//                    .position(
//                        x: isExpandingCardFullSize ? geo.size.width / 2 : cellFrame.midX,
//                        y: isExpandingCardFullSize ? geo.size.height / 2 : cellFrame.midY
//                    )
//                    .allowsHitTesting(false)
//                }
//            }
//            .coordinateSpace(name: "tab-container")
//        }
//        .task(id: isShowingAllTabs) {
//            if isShowingAllTabs {
//                for tab in tabs {
//                    tabImages[tab.id] = await tab.webViewModel.getScreenshot()
//                }
//            }
//        }
//    }
//}

// MARK: - Tapping A Cell
//extension AllTabViewContainer {
//
//    /// 1. Put the tapped cell's image on top, exactly where the cell is
//    /// 2. Grow it to full screen
//    /// 3. Switch to the real tab underneath it (no animation)
//    /// 4. Remove the image once the real web view has drawn
//    private func expandCard(_ tab: WebViewModel) {
//        guard expandingTab == nil else { return }
//        expandingTab = tab
//
//        /// Wait one run loop so the image is drawn at the cell's size first,
//        /// otherwise SwiftUI would insert it already at full size and skip the animation
//        DispatchQueue.main.async {
//            withAnimation(.spring(duration: 0.35)) {
//                isExpandingCardFullSize = true
//            } completion: {
//                var noAnimation = Transaction()
//                noAnimation.disablesAnimations = true
//
//                withTransaction(noAnimation) {
//                    onTap(tab)
//                    isShowingAllTabs = false
//                }
//
//                Task {
//                    await tab.waitUntilWebViewHasDrawn()
//                    withTransaction(noAnimation) {
//                        expandingTab = nil
//                        isExpandingCardFullSize = false
//                    }
//                }
//            }
//        }
//    }
//}
