//
//  Tab+removeAndGet.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 9/4/26.
//

/// These helpers handle moving a tab between the regular and pinned collections.
///
/// Pinning and unpinning should preserve the existing `WebViewModel` so the live
/// browsing session is not recreated. Instead, the current tab wrapper is removed
/// and a new wrapper is created around the same `WebViewModel`.
///
/// Creating a `PinnedTab` can fail if the tab does not have a URL, so a regular tab
/// is only removed after its corresponding `PinnedTab` has been created successfully.
extension [RegularTab] {
    mutating func removeAndGetPinned(at index: Int) -> PinnedTab? {

        guard self.indices.contains(index) else {
            return nil
        }
        let vm: WebViewModel = self[index].webViewModel
        let pinned: PinnedTab? = .init(vm: vm)

        /// Only remove if we have a pinned
        if pinned != nil {
            self.remove(at: index)
        }
        return pinned
    }
}

extension [PinnedTab] {
    mutating func removeAndGetRegular(at index: Int) -> RegularTab {
        return .init(vm: self.remove(at: index).webViewModel)
    }
}
