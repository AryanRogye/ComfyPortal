//
//  HuluPortalApp.swift
//  HuluPortal
//
//  Created by Aryan Rogye on 3/8/26.
//

import SwiftUI

@main
struct HuluPortalApp: App {
    var body: some Scene {
        WindowGroup {
            NavigationStack {
                Root()
                    .preferredColorScheme(.dark)
            }
        }
    }
}
