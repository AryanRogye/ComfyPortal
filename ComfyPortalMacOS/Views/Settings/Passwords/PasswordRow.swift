//
//  PasswordRow.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/10/26.
//

import SwiftUI

struct PasswordRow: View {

    let passInfo: UserWebsitePassword
    let deleteAction: () -> Void

    var hiddenPassword: String {
        String(repeating: "*", count: passInfo.protectedPassword.count)
    }

    @State private var isHoveringOverPassword: Bool = false

    var body: some View {
        VStack(alignment: .leading) {
            HStack(alignment: .center) {
                Text(passInfo.host)
                    .font(
                        .system(
                            size: 14,
                            weight: .bold,
                            design: .rounded
                        )
                    )

                Spacer()

                Button(action: deleteAction) {
                    Image(systemName: "trash")
                        .resizable()
                        .frame(width: 12, height: 12)
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
            }
            Divider()
            HStack(alignment: .center) {
                Text("User Name")
                    .font(
                        .system(
                            size: 12,
                            weight: .medium
                        )
                    )
                    .foregroundStyle(.primary)

                Spacer()
                Text(passInfo.username ?? "No Username")
                    .foregroundStyle(.secondary)
                    .font(
                        .system(
                            size: 12,
                            weight: .semibold
                        )
                    )
            }
            Divider()
            HStack(alignment: .center) {
                Text("Password")
                    .font(
                        .system(
                            size: 12,
                            weight: .medium
                        )
                    )
                Spacer()

                Text(isHoveringOverPassword ? passInfo.protectedPassword : hiddenPassword)
                    .foregroundStyle(.secondary)
                    .font(
                        .system(
                            size: 12,
                            weight: .semibold
                        )
                    )
                    .padding(4)
                    .background {
                        RoundedRectangle(cornerRadius: 6)
                            .fill(.gray.opacity(
                                isHoveringOverPassword ? 0.1 : 0.4
                            ))
                            .overlay {
                                RoundedRectangle(cornerRadius: 6)
                                    .stroke(
                                        .gray.opacity(0.4)
                                    )
                            }
                    }
                    .onHover {
                        isHoveringOverPassword = $0
                    }
            }
        }
        .padding(.horizontal, 8)
        .padding(8)

    }
}
