//
//  AIChatView.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 9/30/26.
//

import SwiftUI

struct AIChatView: View {

    @State private var service = CodexService()

    @State private var error: String?
    @State private var showError: Bool = false

    var body: some View {
        VStack(alignment: .leading) {
            header
            ScrollView {
                if let chat = service.sessions.first {
                    ForEach(chat.chats, id: \.id) { chat in
                        VStack {
                            HStack {
                                Spacer()
                                Text(chat.userMessage)
                            }
                            HStack {
                                Text(chat.codexMessage)
                                Spacer()
                            }
                        }
                    }
                }
            }
            Spacer()
            AIChatMessageView { text in
                do {
                    try service.sessions.first?.send(text)
                } catch {
                    self.error = error.localizedDescription
                    self.showError = true
                }
            }
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .alert(isPresented: $showError) {
            Alert(
                title: Text("Error"),
                message: Text("\(error, default: "Unknown Error")")
            )
        }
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
    var onSubmit: (String) -> Void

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
        .onSubmit {
            onSubmit(text)
        }
    }
}

#Preview {

    @Previewable @State var vm = WebViewModel(
        services: WebViewModelServices(
            networkFilteringService: NetworkFilteringService(),
            popupFilteringService: PopupFilteringService(),
            searchCoordinator: SearchCoordinator()
        )
    )

    AIChatView()
    .task {
        vm.loadURL("youtube.com")
    }
}
