#import <Foundation/Foundation.h>

// Mirror the public manager API without linking AuthenticationServices at launch.
// Its system WebKit dependency can register incompatible XPC services first.
typedef NS_ENUM(NSInteger, PortalPasskeyState) {
    PortalPasskeyStateAuthorized,
    PortalPasskeyStateDenied,
    PortalPasskeyStateNotDetermined
};

@protocol PortalPasskeyManager
@property (nonatomic, readonly) PortalPasskeyState authorizationStateForPlatformCredentials;
- (void)requestAuthorizationForPublicKeyCredentials:(void (^ _Nonnull)(PortalPasskeyState))completion;
@end

static inline id<PortalPasskeyManager> _Nullable loadPortalPasskeyManager(void) {
    NSBundle *bundle = [NSBundle bundleWithPath:@"/System/Library/Frameworks/AuthenticationServices.framework"];
    Class manager = [bundle classNamed:@"ASAuthorizationWebBrowserPublicKeyCredentialManager"];
    return [[manager alloc] init];
}
