//
//  NetworkSettings.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/13/26.
//

import SwiftUI

struct NetworkSettings: View {
    var body: some View {
        ScrollView {
            Form {
                VStack(alignment: .leading, spacing: 8) {
                    EnableProxyNetworkSettings()
                    ProxyConfigNetworkSettings()
                }
                .padding(.horizontal)
                .padding(.top)
            }
        }
    }
}
