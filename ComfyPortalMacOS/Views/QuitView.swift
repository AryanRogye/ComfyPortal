//
//  QuitView.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/14/26.
//

import SwiftUI

struct QuitView: View {

    @Bindable var comfyPortalVM: ComfyPortalViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {

            Group {
                Image(nsImage: NSApp.applicationIconImage)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 42, height: 42)
            }
            .padding(2)
            .background(Color.white)
            .cornerRadius(12)
            .padding(.bottom, 16)


            Text("Quit ComfyPortal?")
                .font(
                    .system(
                        size: 22,
                        weight: .semibold,
                    )
                )
                .foregroundStyle(.black)

            Text("Are you sure you want to quit?")
                .font(
                    .system(
                        size: 13
                    )
                )
                .foregroundColor(.gray.opacity(0.7))
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 4)

            Spacer()

            HStack {
                Button {
                    comfyPortalVM.isRequestingQuit = false
                } label: {
                    HStack {
                        Text("Cancel")
                            .font(
                                .system(
                                    size: 12,
                                    weight: .semibold
                                )
                            )
                            .foregroundStyle(.black)
                            .padding(.vertical, 7)
                            .padding(.horizontal)
                            .background {
                                RoundedRectangle(cornerRadius: 8)
                                    .fill(.gray.opacity(0.2))
                            }
                    }
                }
                .buttonStyle(.plain)

                Spacer()

                Button {
                    NSApp.terminate(nil)
                } label: {
                    HStack {
                        Text("Quit")
                            .font(
                                .system(
                                    size: 12,
                                    weight: .semibold
                                )
                            )
                            .foregroundStyle(.white)
                            .padding(.vertical, 7)
                            .padding(.horizontal, 20)
                            .background {
                                RoundedRectangle(cornerRadius: 8)
                                    .fill(.red)
                            }
                    }
                }
                .buttonStyle(.plain)

            }
        }
        .padding()
        .frame(width: 500, height: 300, alignment: .topLeading)
        .background {
            RoundedRectangle(cornerRadius: 18)
                .fill(.white)
        }
    }
}

#Preview {
    QuitView(comfyPortalVM: ComfyPortalViewModel())
}
