//
//  WebKitHiddenPageThrottling.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/5/26.
//


import WebKit
import ObjectiveC.runtime

@MainActor
enum WebKitHiddenPageThrottling {

    /// https://github.com/WebKit/WebKit/blob/286a99d1fd350792a2c1b6d18364ca5ce48f589b/Source/WebKit/UIProcess/API/Cocoa/WKPreferences.mm#L486-L509
    /**
     * - (void)_setHiddenPageDOMTimerThrottlingEnabled:(BOOL)hiddenPageDOMTimerThrottlingEnabled
     * {
     *     protect(*_preferences)->setHiddenPageDOMTimerThrottlingEnabled(hiddenPageDOMTimerThrottlingEnabled);
     * }
     *
     * - (void)_setHiddenPageDOMTimerThrottlingAutoIncreases:(BOOL)hiddenPageDOMTimerThrottlingAutoIncreases
     * {
     *     protect(*_preferences)->setHiddenPageDOMTimerThrottlingAutoIncreases(hiddenPageDOMTimerThrottlingAutoIncreases);
     * }
     *
     * - (void)_setPageVisibilityBasedProcessSuppressionEnabled:(BOOL)pageVisibilityBasedProcessSuppressionEnabled
     * {
     *     protect(*_preferences)->setPageVisibilityBasedProcessSuppressionEnabled(pageVisibilityBasedProcessSuppressionEnabled);
     * }
     */

    typealias SetterIMP = @convention(c) (
        AnyObject,
        Selector,
        ObjCBool
    ) -> Void

    static func enable(for webView: WKWebView) {
        let preferences = webView.configuration.preferences

        set("_setHiddenPageDOMTimerThrottlingEnabled:",
            on: preferences, enabled: true)
        set("_setHiddenPageDOMTimerThrottlingAutoIncreases:",
            on: preferences, enabled: true)
        set("_setPageVisibilityBasedProcessSuppressionEnabled:",
            on: preferences, enabled: true)
    }

    private static func set(
        _ name: String,
        on preferences: WKPreferences,
        enabled: Bool
    ) {
        let selector = NSSelectorFromString(name)

        guard preferences.responds(to: selector),
              let cls = object_getClass(preferences),
              let method = class_getInstanceMethod(cls, selector) else {
            print("Unavailable: \(name)")
            return
        }

        let function = unsafeBitCast(
            method_getImplementation(method),
            to: SetterIMP.self
        )

        function(preferences, selector, ObjCBool(enabled))
    }
}
