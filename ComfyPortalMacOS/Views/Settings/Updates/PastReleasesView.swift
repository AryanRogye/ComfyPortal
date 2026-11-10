//
//  PastReleasesView.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 11/10/26.
//

import SwiftUI
import Sparkle
import ComfyMarkdownUI

struct PastReleasesView: View {
    var urlStr: String {
        "https://api.github.com/repos/AryanRogye/ComfyPortalPublic/releases?per_page=100"
    }

    @State private var error: String?
    @State private var showError: Bool = false
    @State private var releaseNotes: [ReleaseNote] = []

    var body: some View {
        VStack(alignment: .leading) {
            if !releaseNotes.isEmpty {
                ForEach(releaseNotes) { item in
                    VStack(alignment: .leading, spacing: 4) {
                        if item.notes.isEmpty {
                            Text("No Release Notes")
                                .padding(.leading)
                        } else {
                            ComfyMarkdown(text: item.notes)
                        }
                    }
                    .padding(.vertical, 10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(
                        .secondary.opacity(0.1),
                        in: .rect(cornerRadius: 12)
                    )
                }
            }
        }
        .padding()
        .alert(isPresented: $showError) {
            Alert(
                title: Text("Error"),
                message: Text("\(error, default: "Unknown Error")")
            )
        }
        .task {
            do {
                try await makeRequest()
            } catch {
                self.error = error.localizedDescription
                self.showError = true
            }
        }
    }

    private struct ReleaseNote: Codable, Identifiable {
        let id = UUID()
        let tag_name: String
        let notes: String

        enum CodingKeys: String, CodingKey {
            case tag_name
            case notes = "body"
        }
    }

    private func makeRequest() async throws {
        if let url = URL(string: urlStr) {
            var urlRequest = URLRequest(url: url)
            urlRequest.httpMethod = "GET"
            let (data, _) = try await URLSession.shared.data(for: urlRequest)

            releaseNotes = try JSONDecoder().decode([ReleaseNote].self, from: data)
        }
    }
}

#Preview {
    ScrollView {
        PastReleasesView()
    }
    .frame(width: 500, height: 500)
}
