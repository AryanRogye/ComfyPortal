#import <AppKit/AppKit.h>
#import <WebKit/WebKit.h>
#import <libproc.h>
#import "../../ComfyPortalMacOS/Features/PasskeyAuthorization.h"

// This wrapper exists only in ComfyPortal's custom WebKit build.
@interface WKPreferences (ComfyPortalRuntimeCheck)
- (void)setAllowsPictureInPictureMediaPlayback:(BOOL)allowed;
@end

@interface RuntimeCheck : NSObject <WKNavigationDelegate>
@property (strong) WKWebView *webView;
@property (strong) NSWindow *window;
@end

@implementation RuntimeCheck
- (void)fail:(NSString *)message {
    fprintf(stderr, "WebKit runtime check failed: %s\n", message.UTF8String);
    exit(1);
}
- (void)checkProcess:(pid_t)pid name:(NSString *)name {
    char path[PROC_PIDPATHINFO_MAXSIZE] = {0};
    if (pid <= 0 || proc_pidpath(pid, path, sizeof(path)) <= 0)
        [self fail:[@"Cannot locate process: " stringByAppendingString:name]];
    NSString *processPath = [[NSString stringWithUTF8String:path] stringByResolvingSymlinksInPath];
    NSString *frameworks = [[[NSBundle.mainBundle.bundlePath stringByAppendingPathComponent:@"Contents/Frameworks"] stringByResolvingSymlinksInPath] stringByAppendingString:@"/"];
    if (![processPath hasPrefix:frameworks])
        [self fail:[NSString stringWithFormat:@"%@ loaded outside packaged app: %@", name, processPath]];
    printf("%s (pid %d): %s\n", name.UTF8String, pid, path);
}
- (void)webView:(WKWebView *)webView didFailProvisionalNavigation:(WKNavigation *)navigation withError:(NSError *)error {
    [self fail:error.description];
}
- (void)webViewWebContentProcessDidTerminate:(WKWebView *)webView {
    [self fail:@"WebContent process terminated"];
}
- (void)webView:(WKWebView *)webView didFinishNavigation:(WKNavigation *)navigation {
    [webView evaluateJavaScript:@"JSON.stringify({answer: 6 * 7, title: document.title, canvas: !!document.createElement('canvas').getContext('2d'), webgl: !!document.createElement('canvas').getContext('webgl')})"
             completionHandler:^(id result, NSError *error) {
        if (error || ![result isKindOfClass:NSString.class])
            [self fail:error.description ?: @"No JavaScript result"];
        NSDictionary *value = [NSJSONSerialization JSONObjectWithData:[result dataUsingEncoding:NSUTF8StringEncoding] options:0 error:nil];
        if ([value[@"answer"] intValue] != 42 || ![value[@"canvas"] boolValue] || ![value[@"webgl"] boolValue]
            || ![value[@"title"] isEqual:@"ComfyPortal runtime check"])
            [self fail:@"Unexpected page or JavaScript/canvas result"];
        [self checkProcess:[[webView valueForKey:@"_webProcessIdentifier"] intValue] name:@"WebContent"];
        [self checkProcess:[[webView valueForKey:@"_gpuProcessIdentifier"] intValue] name:@"GPU"];
        [self checkProcess:[[webView.configuration.websiteDataStore valueForKey:@"_networkProcessIdentifier"] intValue] name:@"Networking"];
        printf("PASS: custom PiP selector, local HTTP navigation, JavaScript, canvas, WebGL, bundled WebContent/GPU/Networking.\n");
        fflush(stdout);
        exit(0);
    }];
}
@end

int main(int argc, char **argv) {
    @autoreleasepool {
        [NSApplication sharedApplication];
        [NSApp setActivationPolicy:NSApplicationActivationPolicyProhibited];
        RuntimeCheck *check = [RuntimeCheck new];
        WKWebViewConfiguration *configuration = [WKWebViewConfiguration new];
        configuration.websiteDataStore = WKWebsiteDataStore.nonPersistentDataStore;
        if (![configuration.preferences respondsToSelector:@selector(setAllowsPictureInPictureMediaPlayback:)])
            [check fail:@"Custom PiP selector missing; system WebKit was loaded"];
        [configuration.preferences setAllowsPictureInPictureMediaPlayback:YES];
        printf("WebKit: %s\n", [NSBundle bundleForClass:WKWebView.class].bundlePath.UTF8String);
        fflush(stdout);
        check.webView = [[WKWebView alloc] initWithFrame:NSMakeRect(0, 0, 400, 300) configuration:configuration];
        check.webView.navigationDelegate = check;
        check.window = [[NSWindow alloc] initWithContentRect:NSMakeRect(0, 0, 400, 300) styleMask:NSWindowStyleMaskBorderless backing:NSBackingStoreBuffered defer:NO];
        check.window.contentView = check.webView;
        NSURL *url = [NSURL URLWithString:[NSString stringWithUTF8String:argv[1]]];
        // Exercise opening passkey settings before the first page load.
        WKWebView *bootstrap = [[WKWebView alloc] initWithFrame:NSZeroRect configuration:configuration];
        [bootstrap evaluateJavaScript:@"1" completionHandler:^(id result, NSError *error) {
            if (error)
                [check fail:error.description];
            if (!loadPortalPasskeyManager())
                [check fail:@"Cannot load the passkey manager"];
            [check.webView loadRequest:[NSURLRequest requestWithURL:url]];
            [bootstrap stopLoading];
        }];
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 45 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{
            [check fail:@"Timed out waiting for WebContent navigation"];
        });
        [NSApp run];
    }
    return 1;
}
