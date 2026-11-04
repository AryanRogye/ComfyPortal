//
//  notificationInterceptor.js
//  ComfyPortal
//
//  Created by Aryan Rogye on 11/4/26.
//

const originalRequestPermission = Notification.requestPermission.bind(Notification);

Notification.requestPermission = function (...args) {
    window.webkit.messageHandlers.notificationPermission.postMessage({
        type: "requestPermission",
        origin: location.origin
    });

    return originalRequestPermission(...args);
};
