//
//  Root.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 3/8/26.
//

import SwiftUI

struct Root: View {
    var body: some View {
        PortalView()
            .onOpenURL { url in
                handle(url)
            }
    }
    
    func handle(_ url: URL) {
        guard url.scheme == "ComfyPortal" else { return }
    }
}

#Preview {
    NavigationStack {
        Root()
    }
}
