//
//  AIChatView.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 9/30/26.
//

import SwiftUI

struct AIChatView: View {

    let target: any Tab

    var body: some View {
        VStack(alignment: .leading) {
            header
            Spacer()
            AIChatMessageView()
        }
        .padding()
        .frame(width: 390)
        .frame(maxHeight: .infinity, alignment: .top)
    }

    private var header: some View {
        HStack {
            Spacer()

            Button {} label: {
                HoverBackground(innerColor: .primary.opacity(0.1)) {
                    Image(systemName: "xmark")
                        .font(.system(size: 11))
                        .foregroundStyle(.gray.opacity(0.9))
                        .fontWeight(.semibold)
                        .frame(width: 22, height: 22)
                }
            }
            .buttonStyle(.plain)
        }
    }
}

struct AIChatMessageView: View {

    @State private var text: String = ""

    var body: some View {
        VStack {
            textfield
            HStack {
                Spacer()
                Circle()
                    .fill(.black)
                    .overlay {
                        Image(systemName: "arrow.up")
                            .fontDesign(.rounded)
                            .fontWeight(.black)
                            .font(.system(size: 16))
                            .foregroundStyle(.white)
                    }
            }
            .padding(3)
            .frame(height: 35)
        }
        .padding()
        .frame(maxWidth: .infinity)
        .background {
            RoundedRectangle(cornerRadius: 22)
                .fill(.white)
        }
        .shadow(
            color: .black.opacity(0.1),
            radius: 10
        )
    }

    private var textfield: some View {
        TextField(
            "",
            text: $text,
            prompt: Text("Ask a question about this page...")
                .foregroundStyle(.gray.opacity(0.9)),
            axis: .vertical
        )
        .font(
            .system(
                size: 15,
                weight: .regular,
                design: .default
            )
        )
        .textFieldStyle(.plain)
    }
}

#Preview {

    @Previewable @State var vm = WebViewModel(
        services: WebViewModelServices(
            networkFilteringService: NetworkFilteringService(),
            popupFilteringService: PopupFilteringService(),
            searchCoordinator: SearchCoordinator()
        ),
        profile: .init(id: UUID(), name: "Default", isDefault: true)
    )

    AIChatView(
        target: RegularTab(vm: vm)
    )
    .task {
        vm.loadURL("youtube.com")
    }
}
