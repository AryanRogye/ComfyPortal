//
//  AppInfo.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/24/26.
//

import SwiftUI

struct AppInfo: View {
    var body: some View {
        VStack {
            HStack {
                Text("Version:")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(.primary)
                Spacer()
                appVersion
            }
            .padding(.horizontal)

            Divider().padding(.vertical, 8)

            HStack {
                Text("Build:")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(.primary)
                Spacer()
                appBuild
            }
            .padding(.horizontal)
        }
    }

    // MARK: - App Version Number
    private var appVersion: some View {
        Text("\(Bundle.main.versionNumber)")
            .font(.system(size: 13, weight: .medium))
            .foregroundColor(.primary)
    }

    // MARK: - App Build Number
    private var appBuild: some View {
        Text("\(Bundle.main.buildNumber)")
            .font(.system(size: 13, weight: .medium))
            .foregroundColor(.primary)
    }

}
