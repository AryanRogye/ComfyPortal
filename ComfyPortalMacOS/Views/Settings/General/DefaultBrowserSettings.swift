//
//  DefaultBrowserSettings.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/8/26.
//

import SwiftUI

struct DefaultBrowserSettings: View {

    @State private var hasDeterminedDefaultBrowser: Bool = false
    @State private var isDefaultBrowser: Bool = false
    @State private var defaultBrowser: String? = nil

    var body: some View {
        HStack {
            if hasDeterminedDefaultBrowser, !isDefaultBrowser, let defaultBrowser {
                Text("ComfyPortal is not your default web browser.")
                Spacer()
                Text("Change From \(defaultBrowser)")
                Button("Set Default...") {
                    makeDefaultBrowser()
                }
            } else {
                Text("ComfyPortal Is Already Your Default Browser!!")
            }
        }
        .onAppear {
            checkDefaultBrowser()
        }
    }

    func makeDefaultBrowser() {
        let bundleID = "com.aryanrogye.ComfyPortalMacOS"

        for scheme in ["http", "https"] {
            let status = LSSetDefaultHandlerForURLScheme(
                scheme as NSString,
                bundleID as NSString
            )

            if status != noErr {
                print("Failed to set \(scheme): \(status)")
            }
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            checkDefaultBrowser()
        }
    }

    func checkDefaultBrowser() {
        let bundleIDs = [
            "com.aryanrogye.ComfyPortalMacOS",
            "com.aryanrogye.ComfyPortalMacOS.Debug"
        ]

        @diagnose(DeprecatedDeclaration, as: ignored)
        let http = LSCopyDefaultHandlerForURLScheme("http" as NSString)?
            .takeRetainedValue() as String?

        @diagnose(DeprecatedDeclaration, as: ignored)
        let https = LSCopyDefaultHandlerForURLScheme("https" as NSString)?
            .takeRetainedValue() as String?

        isDefaultBrowser =
        http.map { bundleIDs.contains($0) } == true &&
        https.map { bundleIDs.contains($0) } == true

        if let https {
            defaultBrowser = NSWorkspace.shared
                .urlForApplication(withBundleIdentifier: https)?
                .deletingPathExtension()
                .lastPathComponent ?? https
        }

        hasDeterminedDefaultBrowser = true
    }
}
