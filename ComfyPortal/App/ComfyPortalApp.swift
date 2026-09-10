//
//  ComfyPortalApp.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 3/8/26.
//

import SwiftUI

@main
struct ComfyPortalApp: App {
    var body: some Scene {
        WindowGroup {
            NavigationStack {
                Root()
                    .preferredColorScheme(.dark)
            }
        }
    }
}
