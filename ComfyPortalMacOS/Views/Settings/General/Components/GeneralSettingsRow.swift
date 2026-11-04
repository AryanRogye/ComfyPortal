//
//  GeneralSettingsRow.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/8/26.
//

import SwiftUI

struct GeneralSettingsRow<Content: View>: View {

    let header: String
    @ViewBuilder var content: Content

    var body: some View {
        HStack(alignment: .center) {
            Text(header)
                .font(.headline)

            Spacer()

            content
        }
    }
}
