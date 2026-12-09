//
//  DefaultKeys.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 9/4/26.
//

import Defaults

extension Defaults.Keys {
    static let searchEngine = Key<SearchEngine>(
        "searchEngine",
        default: .google
    )
    static let desktopMode = Key<Bool>(
        "desktopMode",
        default: true
    )
    static let customUserAgent = Key<String>(
        "customUserAgent",
        default: """
                Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) \
                AppleWebKit/605.1.15 (KHTML, like Gecko) \
                Version/18.6 Safari/605.1.15
                """
    )
    static let autoRetryEnabled = Key<Bool>(
        "autoRetryEnabled",
        default: true
    )
    static let retryDelay = Key<Int>(
        "retryDelay",
        default: 5
    )

    static let enablePasswordManager = Key<Bool>(
        "enablePasswordManager",
        default: true
    )

    static let enablePopupBlocking = Key<Bool>(
        "enablePopupBlocking",
        default: true
    )
    static let enableNetworkBlocking = Key<Bool>(
        "enableNetworkBlocking",
        default: true
    )

    static let enableProxy = Key<Bool>(
        "enableProxy",
        default: false
    )

    static let proxyConfig = Key<ProxyConfig?>(
        "proxyConfig",
        default: nil
    )

    static let enableLLMProvider = Key<Bool>(
        "enableLLMProvider",
        default: false
    )
    static let llmProvider = Key<LLMProviderModel?>(
        "llmProvider",
        default: nil
    )

    #if os(macOS)
    static let seenOnboarding = Key<Bool>(
        "seenOnboarding",
        default: false
    )
    static let analyticsEnabled = Key<Bool>(
        "analyticsEnabled",
        default: false
    )
    static let lastVersionSeen = Key<String>(
        "lastVersionSeen",
        default: ""
    )
    static let darkModeTabBorderOpacity = Key<CGFloat>(
        "darkModeTabBorderOpacity",
        default: 0.2
    )
    static let lightModeTabBorderOpacity = Key<CGFloat>(
        "darkModeTabBorderOpacity",
        default: 0.2
    )
    static let enableAppLogging = Key<Bool>(
        "enableAppLogging",
        default: false
    )
    static let enableFeedbackInApp = Key<Bool>(
        "enableFeedbackInApp",
        default: false
    )
    static let isInactiveTabBackgroundVisible = Key<Bool>(
        "isInactiveTabBackgroundVisible",
        default: false,
    )
    static let enableMCPServer = Key<Bool>(
        "enableMCPServer",
        default: false
    )
    static let mcpIP = Key<String>(
        "mcpIP",
        default: "127.0.0.1"
    )
    static let mcpPort = Key<Int>(
        "mcpPort",
        default: 8080
    )
    static let warnBeforeQuitting = Key<Bool>(
        "warnBeforeQuitting",
        default: true
    )
    static let tabExpirationTime = Key<TabExpirationTime>(
        "tabExpirationTime",
        default: .never
    )
    static let tabHoverTime = Key<TabHoverTime>(
        "tabHoverTime",
        default: .oneSecond
    )
    static let showHoverPreviewProcessDetails = Key<Bool>(
        "showTabPreviewProcessDetails",
        default: false
    )
    #if DEBUG
    static let showLogsOnWindow = Key<Bool>(
        "showLogsOnWindow",
        default: false
    )
    #endif
    #endif

    #if DEBUG
    static let showTopBarBorder = Key<Bool>(
        "showTopBarBorder",
        default: false
    )
    #endif
}
