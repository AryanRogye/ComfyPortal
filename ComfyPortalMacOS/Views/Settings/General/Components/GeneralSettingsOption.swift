//
//  GeneralSettingsOption.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/8/26.
//

import SwiftUI

struct GeneralSettingsOption<Content: View>: View {

    let header: String
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(header)
                .font(.headline)

            content
        }
    }
}
