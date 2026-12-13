import SwiftUI

struct WebViewViews: View {
    let faviconService: FaviconService
    let tabs: [any Tab]
    let activeTab: any Tab
    @Binding var isShowingAllTabs: Bool
    let onCloseTab: (WebViewModel) -> Void
    let onSelectTab: (WebViewModel) -> Void

    var body: some View {
        AllTabViewContainer(
            faviconService: faviconService,
            tabs: tabs.map(\.webViewModel),
            selectedTab: activeTab.webViewModel,
            isShowingAllTabs: isShowingAllTabs,
            onClose: onCloseTab,
            onSelect: onSelectTab
        )
        .padding(.bottom, 70)
    }
}

private struct AllTabViewContainer: View {
    let faviconService: FaviconService
    let tabs: [WebViewModel]
    let selectedTab: WebViewModel
    let isShowingAllTabs: Bool
    let onClose: (WebViewModel) -> Void
    let onSelect: (WebViewModel) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var destination: CGRect?
    @State private var overviewReady = false
    @State private var expansion: Expansion?

    private struct Expansion: Identifiable {
        let id = UUID()
        let tab: WebViewModel
        let frame: CGRect
        let image: UIImage?
    }

    var body: some View {
        GeometryReader { geometry in
            let size = geometry.size
            ZStack(alignment: .topLeading) {
                if isShowingAllTabs || expansion != nil {
                    grid(width: size.width)
                        .allowsHitTesting(isShowingAllTabs)
                        .accessibilityHidden(!isShowingAllTabs)
                        .transition(.opacity)
                }

                BrowserContentView(tab: selectedTab, showAdvancedVideo: false)
                    .transaction { $0.animation = nil }
                    .modifier(PageFrame(size: size, card: destination))
                    .opacity(overviewReady ? 0 : 1)
                    .allowsHitTesting(!isShowingAllTabs && expansion == nil)
                    .accessibilityHidden(isShowingAllTabs)

                if let expansion {
                    TabExpansion(
                        tab: expansion.tab,
                        image: expansion.image,
                        start: expansion.frame,
                        size: size,
                        reduceMotion: reduceMotion,
                        didExpand: {
                            guard self.expansion?.id == expansion.id else { return }
                            overviewReady = false
                        },
                        didFinish: {
                            guard self.expansion?.id == expansion.id else { return }
                            self.expansion = nil
                        }
                    )
                    .id(expansion.id)
                    .transition(.identity)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
                }
            }
            .frame(width: size.width, height: size.height, alignment: .topLeading)
            .clipped()
            .onChange(of: isShowingAllTabs) { _, showing in
                if showing {
                    overviewReady = reduceMotion || expansion != nil
                    expansion = nil
                } else {
                    destination = nil
                    if expansion == nil {
                        overviewReady = false
                    }
                }
            }
        }
    }

    /// Shrink the live page once the scroll view has laid out its selected card.
    private func grid(width: CGFloat) -> some View {
        let count = typeSize.isAccessibilitySize ? 1 : max(2, Int(width / 210))
        let columns = Array(repeating: GridItem(.flexible(), spacing: 16), count: count)

        return ScrollViewReader { reader in
            ScrollView {
                LazyVGrid(columns: columns, spacing: 20) {
                    ForEach(tabs) { tab in
                        TabPreview(
                            tab: tab,
                            faviconService: faviconService,
                            selected: tab.id == selectedTab.id,
                            select: { frame in
                                guard expansion == nil else { return }
                                expansion = Expansion(tab: tab, frame: frame, image: tab.lastImage)
                                overviewReady = true
                                destination = nil
                                onSelect(tab)
                            },
                            close: {
                                withAnimation(reduceMotion ? nil : .snappy) {
                                    onClose(tab)
                                }
                            }
                        )
                        .id(tab.id)
                    }
                }
                .padding(16)
            }
            .coordinateSpace(name: "tabOverview")
            .onAppear {
                withTransaction(Transaction(animation: nil)) {
                    reader.scrollTo(selectedTab.id, anchor: .center)
                }
            }
            .onPreferenceChange(SelectedCardFrame.self) { frame in
                guard isShowingAllTabs, !overviewReady, destination == nil,
                      let frame, !frame.isEmpty else { return }
                withAnimation(reduceMotion ? nil : .smooth(duration: 0.36)) {
                    destination = frame
                } completion: {
                    guard destination == frame else { return }
                    overviewReady = true
                }
            }
        }
    }
}

private struct SelectedCardFrame: PreferenceKey {
    static let defaultValue: CGRect? = nil

    static func reduce(value: inout CGRect?, nextValue: () -> CGRect?) {
        value = nextValue() ?? value
    }
}

/// Scale the page without changing WebKit's viewport or the document's scroll position.
private struct PageFrame: ViewModifier {
    let size: CGSize
    let card: CGRect?

    func body(content: Content) -> some View {
        let rect = card ?? CGRect(origin: .zero, size: size)
        content
            .frame(width: size.width, height: size.height)
            .scaleEffect(max(rect.width / max(size.width, 1), rect.height / max(size.height, 1)), anchor: .top)
            .frame(width: rect.width, height: rect.height, alignment: .top)
            .clipShape(.rect(cornerRadius: card == nil ? 0 : 18))
            .offset(x: rect.minX, y: rect.minY)
    }
}

private struct TabExpansion: View {
    let tab: WebViewModel
    let image: UIImage?
    let start: CGRect
    let size: CGSize
    let reduceMotion: Bool
    let didExpand: () -> Void
    let didFinish: () -> Void

    @State private var expanded = false
    @State private var animationFinished = false

    var body: some View {
        TabImage(tab: tab, image: image)
            .modifier(PageFrame(size: size, card: expanded || reduceMotion ? nil : start))
            .onAppear {
                withAnimation(reduceMotion ? nil : .smooth(duration: 0.34)) {
                    expanded = true
                } completion: {
                    didExpand()
                    animationFinished = true
                }
            }
            .task(id: animationFinished) {
                guard animationFinished else { return }
                if image != nil {
                    await tab.waitUntilWebViewHasDrawn()
                }
                guard !Task.isCancelled else { return }
                didFinish()
            }
    }
}

private struct TabPreview: View {
    let tab: WebViewModel
    let faviconService: FaviconService
    let selected: Bool
    let select: (CGRect) -> Void
    let close: () -> Void

    var body: some View {
        let title = tab.pageTitle.isEmpty ? tab.currentURL?.host ?? "New Tab" : tab.pageTitle
        VStack(spacing: 8) {
            GeometryReader { proxy in
                let frame = proxy.frame(in: .named("tabOverview"))
                Button {
                    select(frame)
                } label: {
                    TabImage(tab: tab, image: tab.lastImage)
                        .clipShape(.rect(cornerRadius: 18))
                        .overlay {
                            RoundedRectangle(cornerRadius: 18)
                                .strokeBorder(selected ? Color.accentColor : .primary.opacity(0.12),
                                              lineWidth: selected ? 3 : 1)
                        }
                        .shadow(color: .black.opacity(0.14), radius: 6, y: 3)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(title)
                .accessibilityAddTraits(selected ? .isSelected : [])
                .preference(key: SelectedCardFrame.self, value: selected ? frame : nil)
                .overlay(alignment: .topLeading) {
                    Button(action: close) {
                        Image(systemName: "xmark")
                            .font(.caption.bold())
                            .frame(width: 26, height: 26)
                            .background(.regularMaterial, in: .circle)
                            .frame(width: 44, height: 44)
                            .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Close \(title)")
                }
            }
            .aspectRatio(0.8, contentMode: .fit)

            HStack(spacing: 6) {
                if let icon = faviconService.favicon(for: tab.currentURL, declaredAt: tab.faviconURL) {
                    Image(uiImage: icon)
                        .resizable()
                        .frame(width: 16, height: 16)
                        .clipShape(.rect(cornerRadius: 4))
                } else {
                    Image(systemName: tab.isPrivate ? "lock.fill" : "globe")
                }
                Text(title)
                    .lineLimit(1)
            }
            .font(.subheadline.weight(selected ? .semibold : .regular))
            .accessibilityHidden(true)
        }
        .task {
            guard !selected, tab.lastImage == nil, !tab.webView.bounds.isEmpty,
                  let image = await tab.getScreenshot(), !Task.isCancelled,
                  tab.lastImage == nil else { return }
            tab.lastImage = image
        }
    }
}

private struct TabImage: View {
    let tab: WebViewModel
    let image: UIImage?

    var body: some View {
        Color(uiColor: .secondarySystemGroupedBackground)
            .overlay(alignment: .top) {
                if let image {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                } else {
                    Image(systemName: tab.isPrivate ? "lock.fill" : "globe")
                        .font(.largeTitle)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .clipped()
            .contentShape(.rect)
    }
}
