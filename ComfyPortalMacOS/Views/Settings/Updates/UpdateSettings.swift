//
//  UpdateSettings.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/24/26.
//

import SwiftUI

struct UpdateSettings: View {

    var body: some View {
        ScrollView {
            Form {
                VStack(alignment: .leading, spacing: 16) {
                    HeaderImageInfo()
                        .padding(.vertical, 12)

                    AppInfo()
                        .padding(.vertical, 12)

                    AppUpdates()
                        .padding(.vertical, 12)

                    PastReleasesView()
                        .padding(.vertical, 12)

                }
                .padding(.horizontal)
                .padding(.top)
            }
        }
    }
}

#Preview {
    UpdateSettings()
        .environment(UpdateController())
}
