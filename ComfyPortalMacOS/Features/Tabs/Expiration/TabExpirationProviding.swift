//
//  TabExpirationProviding.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 11/11/26.
//

import Foundation

public protocol TabExpirationProviding: AnyObject {
    var expirationTask: Task<Void, Never>? { get set }
    var onGetTabs: (() -> [RegularTab])? { get set }
    var onCloseTab: ((RegularTab) -> Void)? { get set }
    var tabExpirationTime: TabExpirationTime { get set }
    var waitTime: Double { get set }

    init(waitTime: Double)
}

extension TabExpirationProviding {
    public func assignClosures(
        onGetTabs: @escaping () -> [RegularTab],
        onCloseTab: @escaping (RegularTab) -> Void,
    ) {
        self.onGetTabs = onGetTabs
        self.onCloseTab = onCloseTab
    }

    public func start() {
        if expirationTask != nil { return }
        expirationTask = Task.detached(priority: .userInitiated) { [weak self] in
            while !Task.isCancelled {
                do {
                    try await Task.sleep(for: .seconds(self?.waitTime ?? 30))
                } catch {
                    break
                }

                guard let self else { return }

                await MainActor.run {
                    guard !Task.isCancelled else { return }
                    guard self.tabExpirationTime != .never else { return }

                    guard let tabs = self.onGetTabs?() else {
                        return
                    }

                    /// collect seconds
                    let seconds = self.tabExpirationTime.seconds
                    guard seconds > 0 else { return }
                    let now = Date()

                    for tab in tabs {
                        guard !Task.isCancelled else { return }
                        guard let lastActiveAt = tab.webViewModel.lastActiveAt else {
                            continue
                        }

                        let elapsed = now.timeIntervalSince(lastActiveAt)

                        if elapsed > seconds {
                            self.onCloseTab?(tab)
                        }
                    }
                }
            }
        }
    }

    public func stop() {
        expirationTask?.cancel()
        expirationTask = nil
    }
}
