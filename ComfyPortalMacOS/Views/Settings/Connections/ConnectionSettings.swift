//
//  ConnectionSettings.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 1/1/27.
//

import SwiftUI

private enum Connection: String, CaseIterable {
    case gmail = "Gmail"

    var symbol: Image {
        Image(.gmail)
    }
}

struct ConnectionSettings: View {
    var body: some View {
        ScrollView {
            Form {
                ForEach(Connection.allCases, id: \.self) { connection in
                    ConnectionRow(connection: connection)
                }
            }
            .formStyle(.grouped)
        }
        .onAppear {
            print("Connection Settings In View")
        }
    }
}

private struct ConnectionRow: View {

    let connection: Connection

    var body: some View {
        HStack {
            connection.symbol
                .resizable()
                .scaledToFit()
                .frame(width: 24, height: 24)
            Text("Gmail")
            Spacer()
        }
        .padding(.horizontal)
    }
}
