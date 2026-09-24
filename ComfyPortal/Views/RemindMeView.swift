//
//  RemindMeView.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 9/10/26.
//

import SwiftUI
import WebKit
import EventKit

struct RemindMeView: View {

    @Environment(EventManager.self) var eventManager
    let tab: WebViewModel

    @State private var image: UIImage?

    @State private var error: String?
    @State private var showError: Bool = false
    @State private var reminders: [EKCalendar] = []

    var body: some View {
        ScrollView {
            VStack {
                Text("Remind Me View")
                if let image {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFit()
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                        .overlay {
                            RoundedRectangle(cornerRadius: 16)
                                .stroke(.secondary.opacity(0.2))
                        }
                        .shadow(radius: 8)
                        .padding()
                    if !reminders.isEmpty {
                        ForEach(reminders, id: \.calendarIdentifier) { event in
                            Text(event.title)
                        }
                    }
                } else {
                    VStack(spacing: 12) {
                        ProgressView()

                        Text("Taking snapshot...")
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .padding()
        }
        .task {
            tab.webView.takeSnapshot(
                with: .none,
                completionHandler: handleScreenshot
            )
            if eventManager.isCalendarsPermissionsGranted && eventManager.isRemindersPermissionsGranted {
                eventManager.fetchUserReminders()
                reminders = eventManager.reminders
            } else {
                eventManager.requestPermissions()
            }
        }
        .alert(isPresented: $showError) {
            Alert(
                title: Text("Error"),
                message: Text("\(error, default: "Unknown Error")")
            )
        }
    }

    private func handleScreenshot(_ image: UIImage?, error: (any Error)?) {

        if let error {
            self.error = error.localizedDescription
            self.showError = true
            return
        }
        guard let image else {
            self.error = "Cant Load Image For Event"
            self.showError = true
            return
        }
        self.image = image
    }
}
