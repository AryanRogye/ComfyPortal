//
//  NewTabHeaderView.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 11/29/26.
//


import SwiftUI

struct NewTabHeaderView: View {

    @Bindable var tab: WebViewModel

    var size: CGFloat {
        120
    }

    var body: some View {
        VStack(spacing: 12) {
            icon

            appName

            if tab.isPrivate {
                privateLabel
            }
        }
    }

    private var icon: some View {
        Image("ComfyPortalIcon")
            .resizable()
            .frame(width: size, height: size)
    }

    private var appName: some View {
        Text("ComfyPortal")
            .font(.system(size: 34, weight: .semibold, design: .rounded))
            .foregroundStyle(.primary)
    }

    private var privateLabel: some View {
        Label("Private Tab", systemImage: "eye.slash")
            .font(.system(size: 12, weight: .medium))
            .foregroundStyle(.secondary)
    }
}
