//
//  PasskeyService.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 9/4/26.
//

import AuthenticationServices

@MainActor
@Observable
final class PasskeyService {
    private let manager = ASAuthorizationWebBrowserPublicKeyCredentialManager()

    private(set) var authorizationState:
        ASAuthorizationWebBrowserPublicKeyCredentialManager.AuthorizationState

    private(set) var isRequestingAuthorization = false

    var hasConfiguredPasskeys: Bool {
        ASAuthorizationWebBrowserPublicKeyCredentialManager.isDeviceConfiguredForPasskeys
    }

    var isAuthorized: Bool {
        authorizationState == .authorized
    }

    init() {
        authorizationState = manager.authorizationStateForPlatformCredentials
    }

    func requestAuthorization() async {
        guard authorizationState == .notDetermined,
              !isRequestingAuthorization else {
            refreshAuthorizationState()
            return
        }

        isRequestingAuthorization = true
        defer { isRequestingAuthorization = false }

        authorizationState = await manager.requestAuthorizationForPublicKeyCredentials()
    }

    func refreshAuthorizationState() {
        authorizationState = manager.authorizationStateForPlatformCredentials
    }
}
