//
//  WebKitSuspendPage.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/5/26.
//

//- (void)_suspendPage:(void (^)(BOOL))completionHandler
//{
//    if (!_page) {
//        completionHandler(NO);
//        return;
//    }
//    _page->suspend([completionHandler = makeBlockPtr(completionHandler)](bool success) {
//        completionHandler(success);
//    });
//}
//
//- (void)_resumePage:(void (^)(BOOL))completionHandler
//{
//    if (!_page) {
//        completionHandler(NO);
//        return;
//    }
//    _page->resume([completionHandler = makeBlockPtr(completionHandler)](bool success) {
//        completionHandler(success);
//    });
//}

import WebKit
import Darwin
import ObjectiveC.runtime

enum WebKitSuspendPage {
    /// https://github.com/WebKit/WebKit/blob/286a99d1fd350792a2c1b6d18364ca5ce48f589b/Source/WebKit/UIProcess/API/Cocoa/WKWebView.mm#L5480-L5489
    /**
     * - (void)_suspendPage:(void (^)(BOOL))completionHandler
     * {
     *      if (!_page) {
     *          completionHandler(NO);
     *          return;
     *      }
     *      _page->suspend([completionHandler = makeBlockPtr(completionHandler)](bool success) {
     *          completionHandler(success);
     *      });
     * }
     */
    static let sel = NSSelectorFromString("_suspendPage:")

    typealias SuspendPageIMP = @convention(c) (
        AnyObject,
        Selector,
        @convention(block) (ObjCBool) -> Void
    ) -> Void

    static func suspendPage(for webView: WKWebView) {
        guard webView.responds(to: sel) else {
            print("WKWebview does not implement or inherit _suspendPage")
            return
        }

        guard let method = class_getInstanceMethod(WKWebView.self, sel) else {
            print("Cannot get instance method: _suspendPage")
            return
        }

        let imp = method_getImplementation(method)
        let function = unsafeBitCast(imp, to: SuspendPageIMP.self)

        let completion: @convention(block) (ObjCBool) -> Void = { success in
            print(success.boolValue)
        }

//        function(webView, sel)
        function(webView, sel, completion)
    }
}
