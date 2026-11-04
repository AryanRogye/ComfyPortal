//
//  WebNotificationService.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 11/4/26.
//

import Foundation
import UserNotifications

final class WebNotificationService {
    static let shared = WebNotificationService()
    private var manager = NotificationManager()

    public func isGranted() async -> Bool {
        let center = UNUserNotificationCenter.current()

        let granted = try? await center.requestAuthorization(
            options: [.alert, .sound, .badge]
        )
        return granted ?? false
    }
    public func createNotification(
        title: String,
        body: String
    ) async {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default

        let request = UNNotificationRequest(
            identifier: UUID().uuidString,
            content: content,
            trigger: nil
        )

        try? await UNUserNotificationCenter.current().add(request)
    }
}


final class NotificationManager: NSObject, UNUserNotificationCenterDelegate {

    override init() {
        super.init()

        UNUserNotificationCenter.current().delegate = self
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        return [.banner, .sound, .list]
    }
}
